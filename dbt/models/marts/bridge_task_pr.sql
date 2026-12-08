-- links a task to a pull request when the task id (e.g. WB-07) appears in the
-- branch name or PR title; dashes and case are ignored so wb07, wb-07, WB-07 all match
with tasks as (

    select
        task_id,
        lower(replace(task_id, '-', '')) as task_key
    from {{ ref('stg_kanvas__tasks') }}

),

pull_requests as (

    select
        pull_request_id,
        lower(replace(concat(head_ref, ' ', title), '-', '')) as search_text
    from {{ ref('stg_github__pull_requests') }}

)

select
    t.task_id,
    pr.pull_request_id
from tasks as t
inner join pull_requests as pr
    on charindex(t.task_key, pr.search_text) > 0
