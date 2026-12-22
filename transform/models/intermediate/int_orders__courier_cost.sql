-- Courier pay per delivered order: the shift's hourly pay split evenly across the orders
-- delivered in it. Orders outside every recorded shift get no row, so their cost stays unknown.
-- The peak bonus is left out: no peak rule is defined and orders are flat across the day.
with delivered as (
    select order_id, courier_id, delivered_at
    from {{ ref('stg_supabase__orders') }}
    where order_status = 'delivered'
),

in_shift as (
    select
        d.order_id,
        s.shift_id,
        datediff(minute, s.shift_start_at, s.shift_end_at) / 60 * s.base_hourly_rate as shift_pay
    from delivered as d
    inner join {{ ref('stg_sheets__courier_shifts') }} as s
        on s.courier_id = d.courier_id
        and d.delivered_at >= s.shift_start_at
        and d.delivered_at < s.shift_end_at
)

select
    order_id,
    shift_id,
    count(*) over (partition by shift_id) as orders_in_shift,
    round(shift_pay / orders_in_shift, 2) as courier_cost
from in_shift
