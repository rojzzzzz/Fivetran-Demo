-- Marts built by dbt in the silver schema (dbt/models/marts).
-- Types are read from the warehouse; primary keys follow each table's grain.
-- Key columns are narrowed (CHAR(40), NVARCHAR(64), NVARCHAR(16)) so composite keys stay under SQL Server's 900-byte index limit.

-- One row per calendar day, 2026-01-01 to 2027-12-31.
CREATE TABLE silver.dim_date (
    date_day        DATE             NOT NULL,
    year_number     INT              NULL,
    quarter_number  INT              NULL,
    fiscal_quarter  VARCHAR(26)      NULL,
    month_number    INT              NULL,
    month_name      NVARCHAR(30)     NULL,
    iso_week        INT              NULL,
    day_name        NVARCHAR(30)     NULL,
    is_weekend      INT              NULL,
    CONSTRAINT pk_dim_date PRIMARY KEY (date_day)
);

-- One row per Kanvas task: current state, cycle time and PR lead time.
CREATE TABLE silver.dim_task (
    task_id              NVARCHAR(256)    NOT NULL,
    group_id             NVARCHAR(256)    NULL,
    title                NVARCHAR(256)    NULL,
    current_state        NVARCHAR(256)    NULL,
    created_at           DATETIMEOFFSET   NULL,
    created_by           NVARCHAR(256)    NULL,
    actor_type           VARCHAR(11)      NULL,
    started_at           DATETIMEOFFSET   NULL,
    started_by           NVARCHAR(256)    NULL,
    done_at              DATETIMEOFFSET   NULL,
    cycle_time_hours     DECIMAL(17, 6)   NULL,
    pr_count             INT              NULL,
    first_pr_created_at  DATETIMEOFFSET   NULL,
    first_pr_merged_at   DATETIMEOFFSET   NULL,
    lead_time_hours      DECIMAL(17, 6)   NULL,
    CONSTRAINT pk_dim_task PRIMARY KEY (task_id)
);

-- Links a task to a pull request when the task id appears in the branch or PR title.
CREATE TABLE silver.bridge_task_pr (
    task_id          NVARCHAR(256)    NOT NULL,
    pull_request_id  BIGINT           NOT NULL,
    CONSTRAINT pk_bridge_task_pr PRIMARY KEY (task_id, pull_request_id)
);

-- One row per task per board version; valid_from/valid_to bound each state.
CREATE TABLE silver.fct_task_state_history (
    task_id         NVARCHAR(256)    NOT NULL,
    file_sha        CHAR(40)         NOT NULL,
    state           NVARCHAR(256)    NULL,
    title           NVARCHAR(256)    NULL,
    started_at      DATETIMEOFFSET   NULL,
    started_by      NVARCHAR(256)    NULL,
    is_deleted      BIT              NULL,
    valid_from      DATETIMEOFFSET   NULL,
    valid_to        DATETIMEOFFSET   NULL,
    is_current      INT              NULL,
    hours_in_state  DECIMAL(17, 6)   NULL,
    CONSTRAINT pk_fct_task_state_history PRIMARY KEY (task_id, file_sha)
);

-- One row per project x cost category x fiscal quarter.
CREATE TABLE silver.fct_budget_vs_actual (
    project_id          NVARCHAR(64)     NOT NULL,
    project_name        NVARCHAR(256)    NULL,
    cost_category       NVARCHAR(64)     NOT NULL,
    fiscal_quarter      NVARCHAR(16)     NOT NULL,
    budget_id           NVARCHAR(256)    NULL,
    budget_status       NVARCHAR(256)    NULL,
    planned_amount_usd  DECIMAL(18, 2)   NULL,
    actual_amount_usd   DECIMAL(38, 2)   NULL,
    pending_amount_usd  DECIMAL(38, 2)   NULL,
    variance_usd        DECIMAL(38, 2)   NULL,
    pct_consumed        DECIMAL(9, 4)    NULL,
    CONSTRAINT pk_fct_budget_vs_actual PRIMARY KEY (project_id, cost_category, fiscal_quarter)
);

-- One row per pull request.
CREATE TABLE silver.fct_pull_requests (
    pull_request_id        BIGINT           NOT NULL,
    pull_request_number    BIGINT           NULL,
    title                  NVARCHAR(256)    NULL,
    repository_id          BIGINT           NULL,
    author_user_id         BIGINT           NULL,
    head_ref               NVARCHAR(256)    NULL,
    base_ref               NVARCHAR(256)    NULL,
    created_at             DATETIMEOFFSET   NULL,
    closed_at              DATETIMEOFFSET   NULL,
    merged_at              DATETIMEOFFSET   NULL,
    is_merged              INT              NULL,
    hours_to_first_review  DECIMAL(17, 6)   NULL,
    review_count           INT              NULL,
    is_approved            INT              NULL,
    CONSTRAINT pk_fct_pull_requests PRIMARY KEY (pull_request_id)
);

-- One row per GitHub Actions run.
CREATE TABLE silver.fct_workflow_runs (
    workflow_run_id  BIGINT           NOT NULL,
    workflow_id      BIGINT           NULL,
    workflow_name    NVARCHAR(256)    NULL,
    repository_id    BIGINT           NULL,
    run_number       BIGINT           NULL,
    run_attempt      BIGINT           NULL,
    event            NVARCHAR(256)    NULL,
    head_branch      NVARCHAR(256)    NULL,
    status           NVARCHAR(256)    NULL,
    conclusion       NVARCHAR(256)    NULL,
    run_started_at   DATETIMEOFFSET   NULL,
    run_finished_at  DATETIMEOFFSET   NULL,
    duration_min     DECIMAL(17, 6)   NULL,
    is_success       INT              NULL,
    is_retry         INT              NULL,
    CONSTRAINT pk_fct_workflow_runs PRIMARY KEY (workflow_run_id)
);
