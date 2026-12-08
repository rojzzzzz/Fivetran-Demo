with pull_requests as (

    select * from {{ source('github', 'pull_request') }}

),

issues as (

    select * from {{ source('github', 'issue') }}

)

select
    pr.id as pull_request_id,
    pr.issue_id,
    i.number as pull_request_number,
    i.title,
    i.user_id as author_user_id,
    pr.base_repo_id as repository_id,
    pr.head_ref,
    pr.base_ref,
    pr.head_sha,
    pr.merge_commit_sha,
    pr.draft as is_draft,
    pr.created_at,
    pr.updated_at,
    pr.closed_at
from pull_requests as pr
left join issues as i
    on i.id = pr.issue_id
