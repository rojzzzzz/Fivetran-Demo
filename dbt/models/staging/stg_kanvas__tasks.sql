with source as (

    select * from {{ source('kanvas', 'kanvas_task') }}
    where _fivetran_deleted = 0

)

select
    task_id,
    group_id,
    created_at,
    created_by,
    case
        when created_by = 'claude-code' then 'claude-code'
        when created_by like 'codex%' then 'codex'
        else 'other'
    end as actor_type,
    _fivetran_synced as synced_at
from source
