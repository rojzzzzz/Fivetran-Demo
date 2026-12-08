with source as (

    select * from {{ source('github', 'issue') }}

)

select
    id as issue_id,
    repository_id,
    number as issue_number,
    title,
    state,
    state_reason,
    pull_request as is_pull_request,
    user_id,
    created_at,
    updated_at,
    closed_at
from source
