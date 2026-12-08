with source as (

    select * from {{ source('github', 'pull_request_review') }}

)

select
    id as review_id,
    pull_request_id,
    user_id as reviewer_user_id,
    state,
    commit_sha,
    submitted_at
from source
