CREATE TABLE raw_kanvas_task (
    task_id            NVARCHAR(64)   NOT NULL,
    group_id           NVARCHAR(64)   NULL,
    created_at         DATETIMEOFFSET NULL,
    created_by         NVARCHAR(128)  NULL,   -- raw actor, e.g. claude-code, codex-cr06, agent
    _fivetran_deleted  BIT            NOT NULL,  -- 1 when the task is gone from kanvas.json
    _fivetran_synced   DATETIMEOFFSET NOT NULL,
    CONSTRAINT pk_kanvas_task PRIMARY KEY (task_id)
);

-- One row per change (CDC):
-- written only when a task's hash differs from the previous sync.
CREATE TABLE raw_kanvas_task_snapshot (
    task_id            NVARCHAR(64)   NOT NULL,
    file_sha           CHAR(40)       NOT NULL,  -- git blob SHA of kanvas.json at that version
    state              NVARCHAR(32)   NULL,      -- proposed, todo, review, done
    title              NVARCHAR(512)  NULL,
    description        NVARCHAR(MAX)  NULL,
    started_at         DATETIMEOFFSET NULL,
    started_by         NVARCHAR(128)  NULL,
    is_deleted         BIT            NOT NULL,  -- 1 on the row recording a removal
    _fivetran_deleted  BIT            NOT NULL,
    _fivetran_synced   DATETIMEOFFSET NOT NULL,  -- when the change was seen
    CONSTRAINT pk_kanvas_task_snapshot PRIMARY KEY (task_id, file_sha),
    CONSTRAINT fk_kanvas_task_snapshot_task
        FOREIGN KEY (task_id) REFERENCES raw_kanvas_task (task_id)
);

CREATE TABLE [raw_sheets].[budget]
(
    [_row]               BIGINT          NOT NULL,
    [_fivetran_synced]   DATETIMEOFFSET  NULL,
    [budget_owner]       NVARCHAR(256)   NULL,
    [planned_quantity]   INT             NULL,
    [unit_rate_usd]      INT             NULL,
    [budget_id]          NVARCHAR(256)   NULL,
    [project_name]       NVARCHAR(256)   NULL,
    [approved_date]      DATE            NULL,
    [cost_category]      NVARCHAR(256)   NULL,
    [period_end]         DATE            NULL,
    [unit]               NVARCHAR(256)   NULL,
    [project_id]         NVARCHAR(256)   NULL,
    [period_start]       DATE            NULL,
    [currency]           NVARCHAR(256)   NULL,
    [fiscal_quarter]     NVARCHAR(256)   NULL,
    [planned_amount_usd] INT             NULL,
    [status]             NVARCHAR(256)   NULL
);

CREATE TABLE [raw_sheets].[expenses]
(
    [_row]             BIGINT         NOT NULL,
    [_fivetran_synced] DATETIMEOFFSET NULL,
    [quantity]         INT            NULL,
    [amount_usd]       FLOAT          NULL,
    [expense_date]     DATE           NULL,
    [description]      NVARCHAR(256)  NULL,
    [unit_cost_usd]    FLOAT          NULL,
    [project_name]     NVARCHAR(256)  NULL,
    [cost_category]    NVARCHAR(256)  NULL,
    [unit]             NVARCHAR(256)  NULL,
    [project_id]       NVARCHAR(256)  NULL,
    [vendor]           NVARCHAR(256)  NULL,
    [currency]         NVARCHAR(256)  NULL,
    [expense_id]       NVARCHAR(256)  NULL,
    [invoice_number]   NVARCHAR(256)  NULL,
    [payment_method]   NVARCHAR(256)  NULL,
    [status]           NVARCHAR(256)  NULL
);

CREATE TABLE [raw_github].[commit]
(
    [sha]              NVARCHAR(256)  NOT NULL,
    [repository_id]    BIGINT         NULL,
    [author_email]     NVARCHAR(256)  NULL,
    [author_name]      NVARCHAR(256)  NULL,
    [author_date]      DATETIMEOFFSET NULL,
    [committer_email]  NVARCHAR(256)  NULL,
    [committer_name]   NVARCHAR(256)  NULL,
    [committer_date]   DATETIMEOFFSET NULL,
    [message]          NVARCHAR(1024) NULL,
    [_fivetran_synced] DATETIMEOFFSET NULL
);

CREATE TABLE [raw_github].[commit_file]
(
    [commit_sha]       NVARCHAR(256)  NULL,
    [filename]         NVARCHAR(256)  NULL,
    [additions]        BIGINT         NULL,
    [deletions]        BIGINT         NULL,
    [changes]          BIGINT         NULL,
    [status]           NVARCHAR(256)  NULL,
    [_fivetran_synced] DATETIMEOFFSET NULL
);

CREATE TABLE [raw_github].[issue]
(
    [id]               BIGINT         NOT NULL,
    [created_at]       DATETIMEOFFSET NULL,
    [updated_at]       DATETIMEOFFSET NULL,
    [number]           BIGINT         NULL,
    [state]            NVARCHAR(256)  NULL,
    [state_reason]     NVARCHAR(256)  NULL,
    [title]            NVARCHAR(256)  NULL,
    [body]             NVARCHAR(MAX)  NULL,
    [locked]           BIT            NULL,
    [closed_at]        DATETIMEOFFSET NULL,
    [repository_id]    BIGINT         NULL,
    [milestone_id]     BIGINT         NULL,
    [issue_type_id]    BIGINT         NULL,
    [pull_request]     BIT            NULL,
    [user_id]          BIGINT         NULL,
    [_fivetran_synced] DATETIMEOFFSET NULL
);

CREATE TABLE [raw_github].[pull_request]
(
    [id]                 BIGINT         NOT NULL,
    [issue_id]           BIGINT         NULL,
    [active_lock_reason] NVARCHAR(256)  NULL,
    [created_at]         DATETIMEOFFSET NULL,
    [closed_at]          DATETIMEOFFSET NULL,
    [draft]              BIT            NULL,
    [merge_commit_sha]   NVARCHAR(256)  NULL,
    [updated_at]         DATETIMEOFFSET NULL,
    [head_label]         NVARCHAR(256)  NULL,
    [head_ref]           NVARCHAR(256)  NULL,
    [head_sha]           NVARCHAR(256)  NULL,
    [head_repo_id]       BIGINT         NULL,
    [head_user_id]       BIGINT         NULL,
    [base_label]         NVARCHAR(256)  NULL,
    [base_ref]           NVARCHAR(256)  NULL,
    [base_sha]           NVARCHAR(256)  NULL,
    [base_repo_id]       BIGINT         NULL,
    [base_user_id]       BIGINT         NULL,
    [_fivetran_synced]   DATETIMEOFFSET NULL
);

CREATE TABLE [raw_github].[pull_request_review]
(
    [id]               BIGINT         NOT NULL,
    [pull_request_id]  BIGINT         NULL,
    [body]             NVARCHAR(256)  NULL,
    [submitted_at]     DATETIMEOFFSET NULL,
    [state]            NVARCHAR(256)  NULL,
    [user_id]          BIGINT         NULL,
    [commit_sha]       NVARCHAR(256)  NULL,
    [_fivetran_synced] DATETIMEOFFSET NULL
);

CREATE TABLE [raw_github].[repository]
(
    [id]               BIGINT         NOT NULL,
    [name]             NVARCHAR(256)  NULL,
    [full_name]        NVARCHAR(256)  NULL,
    [description]      NVARCHAR(256)  NULL,
    [fork]             BIT            NULL,
    [archived]         BIT            NULL,
    [homepage]         NVARCHAR(256)  NULL,
    [language]         NVARCHAR(256)  NULL,
    [default_branch]   NVARCHAR(256)  NULL,
    [created_at]       DATETIMEOFFSET NULL,
    [watchers_count]   INT            NULL,
    [forks_count]      INT            NULL,
    [owner_id]         BIGINT         NULL,
    [private]          BIT            NULL,
    [_fivetran_synced] DATETIMEOFFSET NULL
);

CREATE TABLE [raw_github].[workflow_run]
(
    [id]                  BIGINT         NOT NULL,
    [created_at]          DATETIMEOFFSET NULL,
    [updated_at]          DATETIMEOFFSET NULL,
    [name]                NVARCHAR(256)  NULL,
    [head_branch]         NVARCHAR(256)  NULL,
    [head_sha]            NVARCHAR(256)  NULL,
    [repository_id]       BIGINT         NULL,
    [run_number]          BIGINT         NULL,
    [event]               NVARCHAR(256)  NULL,
    [status]              NVARCHAR(256)  NULL,
    [conclusion]          NVARCHAR(256)  NULL,
    [workflow_id]         BIGINT         NULL,
    [run_attempt]         BIGINT         NULL,
    [run_started_at]      DATETIMEOFFSET NULL,
    [actor_id]            BIGINT         NULL,
    [triggering_actor_id] BIGINT         NULL,
    [_fivetran_synced]    DATETIMEOFFSET NULL
);