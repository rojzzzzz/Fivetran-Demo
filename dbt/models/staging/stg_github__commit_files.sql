with source as (

    select * from {{ source('github', 'commit_file') }}

)

select
    commit_sha,
    filename,
    status as change_type,
    additions,
    deletions,
    changes
from source
