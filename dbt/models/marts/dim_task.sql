with tasks as (

    select * from {{ ref('stg_kanvas__tasks') }}

),

history as (

    select * from {{ ref('fct_task_state_history') }}

),

latest as (

    select * from history where is_current = 1

),

first_done as (

    select task_id, min(valid_from) as done_at
    from history
    where state = 'done'
    group by task_id

),

linked_prs as (

    select
        b.task_id,
        count(*) as pr_count,
        min(pr.created_at) as first_pr_created_at,
        min(pr.merged_at) as first_pr_merged_at
    from {{ ref('bridge_task_pr') }} as b
    inner join {{ ref('fct_pull_requests') }} as pr
        on pr.pull_request_id = b.pull_request_id
    group by b.task_id

)

select
    t.task_id,
    t.group_id,
    l.title,
    l.state as current_state,
    t.created_at,
    t.created_by,
    t.actor_type,
    l.started_at,
    l.started_by,
    d.done_at,
    datediff(second, l.started_at, d.done_at) / 3600.0 as cycle_time_hours,
    coalesce(p.pr_count, 0) as pr_count,
    p.first_pr_created_at,
    p.first_pr_merged_at,
    datediff(second, t.created_at, p.first_pr_merged_at) / 3600.0 as lead_time_hours
from tasks as t
left join latest as l
    on l.task_id = t.task_id
left join first_done as d
    on d.task_id = t.task_id
left join linked_prs as p
    on p.task_id = t.task_id
