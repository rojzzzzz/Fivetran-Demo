with source as (

    select * from {{ source('kanvas', 'kanvas_task_snapshot') }}
    where _fivetran_deleted = 0

)

select
    task_id,
    file_sha,
    state,
    title,
    description,
    started_at,
    started_by,
    is_deleted,
    _fivetran_synced as valid_from
from source
