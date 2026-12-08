with snapshots as (

    select * from {{ ref('stg_kanvas__task_snapshots') }}

),

windowed as (

    select
        task_id,
        file_sha,
        state,
        title,
        started_at,
        started_by,
        is_deleted,
        valid_from,
        lead(valid_from) over (partition by task_id order by valid_from) as valid_to
    from snapshots

)

select
    task_id,
    file_sha,
    state,
    title,
    started_at,
    started_by,
    is_deleted,
    valid_from,
    valid_to,
    case when valid_to is null then 1 else 0 end as is_current,
    -- open (current) states are measured up to now
    datediff(second, valid_from, coalesce(valid_to, sysdatetimeoffset())) / 3600.0 as hours_in_state
from windowed
