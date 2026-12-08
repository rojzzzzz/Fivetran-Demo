-- budget lines whose planned amount is not quantity x unit rate
select
    budget_id,
    planned_quantity,
    unit_rate_usd,
    planned_amount_usd
from {{ ref('stg_sheets__budget') }}
where planned_amount_usd <> planned_quantity * unit_rate_usd
