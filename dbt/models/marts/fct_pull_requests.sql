with pull_requests as (

    select * from {{ ref('stg_github__pull_requests') }}

),

reviews as (

    select
        pull_request_id,
        min(submitted_at) as first_review_at,
        count(*) as review_count,
        max(case when state = 'APPROVED' then 1 else 0 end) as is_approved
    from {{ ref('stg_github__pull_request_reviews') }}
    group by pull_request_id

)

select
    pr.pull_request_id,
    pr.pull_request_number,
    pr.title,
    pr.repository_id,
    pr.author_user_id,
    pr.head_ref,
    pr.base_ref,
    pr.created_at,
    pr.closed_at,
    case when pr.closed_at is not null and pr.merge_commit_sha is not null then pr.closed_at end as merged_at,
    case when pr.closed_at is not null and pr.merge_commit_sha is not null then 1 else 0 end as is_merged,
    datediff(second, pr.created_at, r.first_review_at) / 3600.0 as hours_to_first_review,
    coalesce(r.review_count, 0) as review_count,
    coalesce(r.is_approved, 0) as is_approved
from pull_requests as pr
left join reviews as r
    on r.pull_request_id = pr.pull_request_id
