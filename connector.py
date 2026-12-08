from fivetran_connector_sdk import Connector, Logging as log, Operations as op
from datetime import datetime, timezone
import base64
import requests
import json

def schema(configuration: dict):
    return [
        {
            "table": "boards",
            "primary_key": ["repository"],
            "columns": {
                "repository": "STRING",
                "file_sha": "STRING",
                "payload": "STRING"
            }

        }
    ]

def update(configuration, state):

    headers = {
        "Authorization":
            f"Bearer {configuration['github_token']}",
        "Accept": "application/vnd.github+json"
    }

    owner = configuration["owner"]
    repo = configuration["repo"].strip()
    new_state = dict(state)

    repository = f"{owner}/{repo}"
    url = f"https://api.github.com/repos/{repository}/contents/{configuration['file_path']}"

    try:
        response = requests.get(url, headers=headers, timeout=30)
        response.raise_for_status()

        data = response.json()
        sha = data["sha"]

        if state == sha:
            return

        content = base64.b64decode(data["content"]).decode("utf-8")
        board = json.loads(content)

        op.upsert(
            table="boards",
            data = {
                "file_sha": sha,
                "payload": json.dumps(board)
            }
        )

        new_state = sha
        op.checkpoint(state=new_state)


    except requests.exceptions.RequestException as e:
        log.error(f"Error fetching file from GitHub: {e}")
        return new_state

    except Exception as e:
        log.error(f"Unexpected error: {e}")
        return new_state


