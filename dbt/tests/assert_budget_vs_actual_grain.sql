-- one row per project x cost category x fiscal quarter
select
    project_id,
    cost_category,
    fiscal_quarter,
    count(*) as row_count
from {{ ref('fct_budget_vs_actual') }}
group by project_id, cost_category, fiscal_quarter
having count(*) > 1
