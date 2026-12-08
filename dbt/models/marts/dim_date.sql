-- one row per day, 2026-01-01 .. 2027-12-31 (730 days)
with digits as (

    select n from (values (0), (1), (2), (3), (4), (5), (6), (7), (8), (9)) as d (n)

),

numbers as (

    select ones.n + tens.n * 10 + hundreds.n * 100 as n
    from digits as ones
    cross join digits as tens
    cross join digits as hundreds

),

days as (

    select dateadd(day, n, cast('2026-01-01' as date)) as date_day
    from numbers
    where n < 730

)

select
    date_day,
    year(date_day) as year_number,
    datepart(quarter, date_day) as quarter_number,
    concat(year(date_day), '-Q', datepart(quarter, date_day)) as fiscal_quarter,
    month(date_day) as month_number,
    datename(month, date_day) as month_name,
    datepart(iso_week, date_day) as iso_week,
    datename(weekday, date_day) as day_name,
    case when datename(weekday, date_day) in ('Saturday', 'Sunday') then 1 else 0 end as is_weekend
from days
