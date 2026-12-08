from fivetran_connector_sdk import Connector, Logging as log, Operations as op
from requests.adapters import HTTPAdapter
from datetime import datetime, timezone
from urllib3.util.retry import Retry
from urllib.parse import quote
import requests
import base64
import hashlib
import json

GITHUB_API = "https://api.github.com"
REQUIRED_KEYS = ("github_token", "owner", "repo", "file_path")
TIMEOUT_SECONDS = 30


def validate_configuration(configuration: dict) -> dict:
    """Check required keys and return a cleaned copy of the configuration."""
    missing = [k for k in REQUIRED_KEYS if not str(configuration.get(k, "")).strip()]
    if missing:
        raise ValueError(f"Missing required configuration value(s): {', '.join(missing)}")

    cleaned = {k: str(v).strip() for k, v in configuration.items()}
    cleaned["file_path"] = cleaned["file_path"].lstrip("/")
    cleaned.setdefault("branch", "")
    return cleaned


def schema(configuration: dict):
    # 3NF split: attributes fixed at creation live in kanvas_task; attributes
    # that change over a task's life live in kanvas_task_snapshot, one row per
    # change. Nothing is stored in both. Fivetran adds _fivetran_synced to each
    # row; snapshot rows are written once, so it is when the change was seen.
    return [
        {
            "table": "kanvas_task",
            "primary_key": ["task_id"],
            "columns": {
                "task_id": "STRING",
                "group_id": "STRING",
                "created_at": "UTC_DATETIME",
                "created_by": "STRING",
            },
        },
        {
            "table": "kanvas_task_snapshot",
            "primary_key": ["task_id", "file_sha"],
            "columns": {
                "task_id": "STRING",
                "file_sha": "STRING",
                "state": "STRING",
                "title": "STRING",
                "description": "STRING",
                "started_at": "UTC_DATETIME",
                "started_by": "STRING",
                "is_deleted": "BOOLEAN",
            },
        },
    ]


def task_rows(task: dict) -> tuple:
    """Split one kanvas task into its kanvas_task and snapshot attributes."""
    started = task.get("started") or {}
    fixed = {
        "task_id": task["id"],
        "group_id": task.get("group"),
        "created_at": task.get("at"),
        "created_by": task.get("by"),
    }
    changing = {
        "state": task.get("state"),
        "title": task.get("title"),
        "description": task.get("desc"),
        "started_at": started.get("at"),
        "started_by": started.get("by"),
    }
    return fixed, changing


def row_hash(fixed: dict, changing: dict) -> str:
    """Stable hash of everything the connector syncs for one task."""
    blob = json.dumps({**fixed, **changing}, sort_keys=True, ensure_ascii=False)
    return hashlib.sha256(blob.encode("utf-8")).hexdigest()


def diff_tasks(board: dict, previous_hashes: dict):
    """Compare the board with the hashes from the last sync.

    Returns (changed, deleted_ids, new_hashes): changed is a list of
    (fixed, changing) for tasks that are new or differ; notes and
    dependencies are not synced, so a change to only those is ignored.
    """
    changed, new_hashes = [], {}
    for task in board.get("tasks", []):
        fixed, changing = task_rows(task)
        h = row_hash(fixed, changing)
        new_hashes[fixed["task_id"]] = h
        if previous_hashes.get(fixed["task_id"]) != h:
            changed.append((fixed, changing))
    deleted_ids = sorted(set(previous_hashes) - set(new_hashes))
    return changed, deleted_ids, new_hashes


def build_session(token: str) -> requests.Session:
    """A session that retries rate limits (429) and GitHub server errors."""
    session = requests.Session()
    session.headers.update(
        {
            "Authorization": f"Bearer {token}",
            "Accept": "application/vnd.github+json",
            "X-GitHub-Api-Version": "2022-11-28",
        }
    )
    retry = Retry(
        total=5,
        backoff_factor=2,
        status_forcelist=(429, 500, 502, 503, 504),
        allowed_methods=("GET",),
        respect_retry_after_header=True,
    )
    session.mount("https://", HTTPAdapter(max_retries=retry))
    return session


def raise_for_github_status(response: requests.Response, repository: str, file_path: str):
    """Turn common GitHub errors into messages that say what to fix."""
    if response.ok:
        return
    status = response.status_code
    if status == 401:
        raise RuntimeError("GitHub rejected the token (401). Check github_token.")
    if status == 403:
        if response.headers.get("X-RateLimit-Remaining") == "0":
            reset = response.headers.get("X-RateLimit-Reset", "unknown")
            raise RuntimeError(f"GitHub rate limit exhausted; resets at epoch {reset}.")
        raise RuntimeError(
            f"GitHub denied access to {repository} (403). "
            "The token needs Contents: read permission on this repository."
        )
    if status == 404:
        raise RuntimeError(
            f"{file_path} not found in {repository} (404). "
            "Check owner, repo, file_path and branch, and that the token can see the repo."
        )
    response.raise_for_status()


def fetch_file_content(session, url, params, metadata, repository, file_path) -> str:
    """Decode the file from the metadata response, or download it raw.

    The contents API inlines base64 only for files up to 1 MB; for larger
    files `content` is empty and `encoding` is "none", so fetch the raw body.
    """
    if metadata.get("encoding") == "base64" and metadata.get("content"):
        return base64.b64decode(metadata["content"]).decode("utf-8")

    log.info(f"{file_path} is too large to inline; downloading raw content")
    response = session.get(
        url,
        params=params,
        headers={"Accept": "application/vnd.github.raw+json"},
        timeout=TIMEOUT_SECONDS,
    )
    raise_for_github_status(response, repository, file_path)
    return response.content.decode("utf-8")


def update(configuration: dict, state: dict):
    config = validate_configuration(configuration)
    repository = f"{config['owner']}/{config['repo']}"
    file_path = config["file_path"]
    branch = config["branch"]

    url = f"{GITHUB_API}/repos/{repository}/contents/{quote(file_path)}"
    params = {"ref": branch} if branch else {}

    session = build_session(config["github_token"])

    log.info(f"Checking {repository}/{file_path}" + (f" on {branch}" if branch else ""))
    response = session.get(url, params=params, timeout=TIMEOUT_SECONDS)
    raise_for_github_status(response, repository, file_path)
    metadata = response.json()

    if isinstance(metadata, list) or metadata.get("type") != "file":
        raise RuntimeError(f"{file_path} in {repository} is not a file.")

    sha = metadata["sha"]
    # Older state (from the single-row version) has no task hashes: start over.
    previous_hashes = state.get("task_hashes")
    if previous_hashes is not None and state.get("file_sha") == sha:
        log.info(f"No change since last sync (sha {sha[:7]}); skipping")
        return

    content = fetch_file_content(session, url, params, metadata, repository, file_path)
    try:
        board = json.loads(content)
    except json.JSONDecodeError as e:
        raise RuntimeError(f"{file_path} is not valid JSON: {e}") from e

    changed, deleted_ids, new_hashes = diff_tasks(board, previous_hashes or {})

    for fixed, changing in changed:
        op.upsert(table="kanvas_task", data=fixed)
        op.upsert(
            table="kanvas_task_snapshot",
            data={"task_id": fixed["task_id"], "file_sha": sha, **changing, "is_deleted": False},
        )

    for task_id in deleted_ids:
        # Soft delete: Fivetran sets _fivetran_deleted on the task row.
        op.delete(table="kanvas_task", keys={"task_id": task_id})
        op.upsert(
            table="kanvas_task_snapshot",
            data={"task_id": task_id, "file_sha": sha, "is_deleted": True},
        )

    # Save only after the rows are written, so a failed sync retries.
    op.checkpoint(state={"file_sha": sha, "task_hashes": new_hashes})
    log.info(
        f"Synced {file_path} (sha {sha[:7]}): {len(changed)} changed, "
        f"{len(deleted_ids)} deleted, {len(new_hashes) - len(changed)} unchanged"
    )


connector = Connector(update=update, schema=schema)

if __name__ == "__main__":
    with open("configurations.json", "r") as f:
        configuration = json.load(f)
    connector.debug(configuration=configuration)
