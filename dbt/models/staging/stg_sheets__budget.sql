with source as (

    select * from {{ source('sheets', 'budget') }}
    where budget_id is not null

)

select
    budget_id,
    project_id,
    project_name,
    cost_category,
    fiscal_quarter,
    period_start,
    period_end,
    planned_quantity,
    unit,
    cast(unit_rate_usd as decimal(18, 2)) as unit_rate_usd,
    cast(planned_amount_usd as decimal(18, 2)) as planned_amount_usd,
    currency,
    status,
    budget_owner,
    approved_date
from source
