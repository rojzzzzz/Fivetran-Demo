with source as (

    select * from {{ source('github', 'workflow_run') }}

)

select
    id as workflow_run_id,
    workflow_id,
    repository_id,
    name as workflow_name,
    run_number,
    run_attempt,
    event,
    head_branch,
    head_sha,
    status,
    conclusion,
    actor_id,
    created_at,
    run_started_at,
    updated_at
from source
