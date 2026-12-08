with budget as (

    select * from {{ ref('stg_sheets__budget') }}

),

-- tag each expense with the quarter of the budget line it falls in;
-- expenses with no matching budget line fall back to the calendar quarter
expenses as (

    select
        e.project_id,
        e.project_name,
        e.cost_category,
        coalesce(
            b.fiscal_quarter,
            concat(year(e.expense_date), '-Q', datepart(quarter, e.expense_date))
        ) as fiscal_quarter,
        e.amount_usd,
        e.is_paid
    from {{ ref('stg_sheets__expenses') }} as e
    left join budget as b
        on b.project_id = e.project_id
        and b.cost_category = e.cost_category
        and e.expense_date between b.period_start and b.period_end

),

actuals as (

    select
        project_id,
        max(project_name) as project_name,
        cost_category,
        fiscal_quarter,
        sum(case when is_paid = 1 then amount_usd else 0 end) as actual_amount_usd,
        sum(case when is_paid = 0 then amount_usd else 0 end) as pending_amount_usd
    from expenses
    group by project_id, cost_category, fiscal_quarter

),

joined as (

    select
        coalesce(b.project_id, a.project_id) as project_id,
        coalesce(b.project_name, a.project_name) as project_name,
        coalesce(b.cost_category, a.cost_category) as cost_category,
        coalesce(b.fiscal_quarter, a.fiscal_quarter) as fiscal_quarter,
        b.budget_id,
        b.status as budget_status,
        coalesce(b.planned_amount_usd, 0) as planned_amount_usd,
        coalesce(a.actual_amount_usd, 0) as actual_amount_usd,
        coalesce(a.pending_amount_usd, 0) as pending_amount_usd
    from budget as b
    full outer join actuals as a
        on a.project_id = b.project_id
        and a.cost_category = b.cost_category
        and a.fiscal_quarter = b.fiscal_quarter

)

select
    project_id,
    project_name,
    cost_category,
    fiscal_quarter,
    budget_id,
    budget_status,
    planned_amount_usd,
    actual_amount_usd,
    pending_amount_usd,
    planned_amount_usd - actual_amount_usd as variance_usd,
    cast(actual_amount_usd / nullif(planned_amount_usd, 0) as decimal(9, 4)) as pct_consumed
from joined
