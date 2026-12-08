with runs as (

    select * from {{ ref('stg_github__workflow_runs') }}

)

select
    workflow_run_id,
    workflow_id,
    workflow_name,
    repository_id,
    run_number,
    run_attempt,
    event,
    head_branch,
    status,
    conclusion,
    run_started_at,
    updated_at as run_finished_at,
    datediff(second, run_started_at, updated_at) / 60.0 as duration_min,
    case when conclusion = 'success' then 1 else 0 end as is_success,
    case when run_attempt > 1 then 1 else 0 end as is_retry
from runs
