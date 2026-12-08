# Fivetran Demo: delivery analytics for FRAMES

An ELT pipeline, built entirely on free plans, that measures how work gets done on [FRAMES](https://github.com/rojzzzzz/FRAMES), a project built largely by AI coding agents (Claude Code and Codex).

FRAMES plans its work on a [Kanvas](https://github.com/XMihura/Kanvas) board: a kanban board stored as a JSON file (`kanvas.json`) in the repository. This project joins that board with the repository's GitHub activity and a project budget kept in Google Sheets. The result answers questions like:

- How many tasks are done, and how many have a merged pull request?
- How long does a task take from creation to merged PR, and does it depend on which agent did it?
- How much of the budget has been spent, per project, cost category and quarter?


![Pipeline](docs/pipeline_structure.png)

| Layer | Tool | What it does |
|---|---|---|
| Ingestion | Fivetran GitHub and Google Sheets connectors | Sync commits, PRs, reviews, issues, workflow runs, budget and expenses |
| Ingestion | Custom connector ([`connector.py`](connector.py)), Fivetran Connector SDK | Reads `kanvas.json` through the GitHub REST API and records every task change |
| Warehouse | Azure SQL Database (free offer), provisioned with [Terraform](terraform/main.tf) | Holds the raw tables and the marts |
| Transformation | [dbt](dbt/) | Staging views and mart tables in the `silver` schema, with tests |
| Dashboard | Grafana | Reads the marts in Azure SQL |

## Dashboard

![Grafana dashboard](docs/dashboard/dashboard.png)

## The custom Kanvas connector

The GitHub connector syncs code activity but knows nothing about the board, so [`connector.py`](connector.py) adds it. On each sync it:

1. Asks the GitHub contents API for `kanvas.json` and compares the file's blob SHA with the one saved in the connector state. If it hasn't changed, the sync ends there with no API cost beyond one request.
2. Otherwise it downloads the file (falling back to the raw endpoint for files over 1 MB) and hashes every task.
3. Writes only tasks whose hash changed since the last sync, then checkpoints the new SHA and hashes. A failed sync leaves the state untouched, so the next one retries.

Tasks are split into two tables (3NF):

- **`kanvas_task`**: attributes fixed at creation (`group_id`, `created_at`, `created_by`), one row per task. A task removed from the board is soft-deleted (`_fivetran_deleted`).
- **`kanvas_task_snapshot`**: attributes that change (`state`, `title`, `description`, `started_at`, `started_by`), one row per change, keyed by `task_id` + `file_sha`. This is a change history of the board that `kanvas.json` itself doesn't keep, and it is what makes cycle time and time-in-state possible.

Rate limits (429) and GitHub server errors are retried with backoff; 401, 403 and 404 responses raise errors that say what to fix.

## Data model

**Raw tables**, as loaded by Fivetran ([`sql_tables/schema.sql`](sql_tables/schema.sql)):

[Click to see](docs/tables/raw.png)

**Marts**, built by dbt in the `silver` schema ([`sql_tables/marts.sql`](sql_tables/marts.sql)):

[Click to see](docs/tables/marts.png)

| Model | Grain | Notes |
|---|---|---|
| `dim_task` | One row per task | Current state, actor type, cycle time (started → first `done`), lead time (created → first merged linked PR) |
| `fct_task_state_history` | One row per task per snapshot | `valid_from` / `valid_to` and hours spent in each state |
| `bridge_task_pr` | Task × pull request | A task is linked to a PR when its id (e.g. `WB-07`) appears in the branch name or PR title, ignoring case and dashes |
| `fct_pull_requests` | One row per PR | Merge flag, hours to first review, review count, approval |
| `fct_workflow_runs` | One row per workflow run | Duration, success and retry flags |
| `fct_budget_vs_actual` | Project × cost category × fiscal quarter | Planned vs paid spend; pending expenses shown separately; unbudgeted spend still appears |
| `dim_date` | One row per day, 2026–2027 | Calendar attributes |

dbt tests cover uniqueness, not-null keys, the task ↔ PR relationships, and two custom tests ([`dbt/tests/`](dbt/tests/)): the budget amount matches quantity × rate, and the budget-vs-actual grain is unique.

## Running on free plans

Every service runs at USD 0. The limits that matter:

| Service | Plan | Limits |
|---|---|---|
| **Fivetran** | [Free plan](https://www.fivetran.com/pricing/free-plan) | 500,000 monthly active rows (MAR) per month, standard connectors, 15-minute syncs, REST API, no credit card. You're warned at 350K and 500K MAR; exceeding the limit a second time freezes the connections and the account. |
| **Azure SQL Database** | [Free offer](https://learn.microsoft.com/en-us/azure/azure-sql/database/free-offer) | Per database per month: 100,000 vCore-seconds, 32 GB data, 32 GB backup. Up to 10 free databases per subscription. Serverless, with "auto-pause until next month" chosen when the allowance runs out, so it never bills. |
| **dbt** | dbt Core (open source) | Runs locally. |
| **Grafana** | Free | Reads Azure SQL directly. |

**Watch the Azure allowance.** A serverless database is billed for its minimum vCores (0.5 here) for as long as it's awake, and it only pauses after a period with no connections. That's about 1,800 vCore-seconds per awake hour, so the 100,000 allowance lasts roughly 55 awake hours a month. Fivetran syncing every 15 minutes would keep the database awake permanently and use up the month in 2–3 days. Keep syncs infrequent (or manual) while developing, pause connectors you aren't using, and close SSMS / VS Code / Grafana connections when you're done.

**MAR used by this project** (one month):

| Source | Table | Rows |
|---|---|---|
| Kanvas (custom connector) | `kanvas_task` | 185 |
| | `kanvas_task_snapshot` | 186 |
| GitHub | `commit` | 147 |
| | `commit_file` | 1,134 |
| | `issue` | 144 |
| | `pull_request` | 144 |
| | `pull_request_review` | 144 |
| | `repository` | 1 |
| | `workflow_run` | 2 |
| | `workflow_run_pull_request` | 2 |
| **Total** | | **1,574 MAR** (0.3% of the free 500,000) |

## Setup

### Prerequisites

- Python 3.10+ and the [Fivetran Connector SDK](https://fivetran.com/docs/connector-sdk) (`pip install fivetran-connector-sdk`)
- [Terraform](https://developer.hashicorp.com/terraform/install) and the Azure CLI (`az login`)
- dbt Core with the SQL Server adapter (`pip install dbt-sqlserver`) and Microsoft ODBC Driver 18
- A GitHub fine-grained token with **Contents: read** on the repository that holds `kanvas.json`

### 1. Provision Azure SQL

```powershell
cd terraform
$env:TF_VAR_sql_admin_password = "<strong password>"
terraform init
terraform apply -var="location=canadacentral" -var="sql_admin_login=<admin>" `
  -var='firewall_ips={ my_laptop = "<your IP>" }'
```

Add [Fivetran's IPs for your region](https://fivetran.com/docs/security-and-privacy/ips) to `firewall_ips`. The database goes through the `azapi` provider because `azurerm` has no argument for the free offer (`useFreeLimit`).

### 2. Add the Fivetran connectors

In Fivetran, create an **Azure SQL Database** destination pointing at the Terraform output `sql_server_fqdn`, then add:

- a **GitHub** connector (schema `raw_github`) for the FRAMES repository
- a **Google Sheets** connector (schema `raw_sheets`) for the budget and expenses sheets

### 3. Deploy the Kanvas connector

Copy the example configuration and fill it in (`configurations.json` is gitignored):

```powershell
Copy-Item configuration-example.json configurations.json
```

| Key | Value |
|---|---|
| `github_token` | Fine-grained token with Contents: read |
| `owner` / `repo` | Repository that holds the board |
| `file_path` | Path to `kanvas.json` |
| `branch` | Optional; the default branch if empty |

Test it locally (writes to a local DuckDB in `files/`):

```powershell
fivetran debug --configuration configurations.json
```

Then deploy it, using the values from `.env` (copy `.env-example` to `.env`):

```powershell
fivetran deploy --api-key <FIVETRAN_API_B64> --destination <FIVETRAN_DESTINATION_NAME> --connection kanvas --configuration configurations.json
```

### 4. Build the marts with dbt

Add a `frames_analytics` profile to `~/.dbt/profiles.yml`:

```yaml
frames_analytics:
  target: dev
  outputs:
    dev:
      type: sqlserver
      driver: ODBC Driver 18 for SQL Server
      server: <sql_server_fqdn>
      port: 1433
      database: frames_progress
      schema: silver
      user: <user>
      password: <password>
      encrypt: true
```

```powershell
cd dbt
dbt build
```

`dbt build` runs the models and their tests in dependency order.

## Repository layout

```
connector.py                 Custom Fivetran connector for kanvas.json
configuration-example.json   Template for the connector configuration
requirements.txt             Extra packages for the connector (the SDK provides requests)
.env-example                 Fivetran deploy settings
terraform/                   Azure SQL server, free-offer database and firewall rules
dbt/                         Staging and mart models, tests
sql_tables/                  Reference DDL for the raw tables and the marts
docs/                        Pipeline diagram, table diagrams, dashboard screenshot
```
