with source as (

    select * from {{ source('sheets', 'expenses') }}

)

select
    expense_id,
    project_id,
    project_name,
    cost_category,
    expense_date,
    description,
    vendor,
    invoice_number,
    payment_method,
    quantity,
    unit,
    cast(unit_cost_usd as decimal(18, 2)) as unit_cost_usd,
    cast(amount_usd as decimal(18, 2)) as amount_usd,
    currency,
    status,
    -- only 'Paid' counts as real spend; 'Pending' is committed but not yet paid
    case when status = 'Paid' then 1 else 0 end as is_paid
from source
