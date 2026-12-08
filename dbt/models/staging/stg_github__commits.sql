with source as (

    select * from {{ source('github', 'commit') }}

)

select
    sha as commit_sha,
    repository_id,
    author_name,
    author_email,
    author_date,
    committer_name,
    committer_email,
    committer_date,
    message
from source
