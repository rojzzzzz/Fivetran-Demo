with source as (

    select * from {{ source('github', 'repository') }}

)

select
    id as repository_id,
    name as repository_name,
    full_name,
    description,
    language,
    default_branch,
    fork as is_fork,
    archived as is_archived,
    private as is_private,
    watchers_count,
    forks_count,
    created_at
from source
