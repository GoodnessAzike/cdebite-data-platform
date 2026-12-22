-- Blind spot 1: is each order making money? One row per delivered order.
-- Commission uses the contract valid on the order date. Only approved refunds count.
-- Courier cost is blank when no shift covers the delivery: unknown, not zero.
with orders as (
    select * from {{ ref('stg_supabase__orders') }}
    where order_status = 'delivered'
),

approved_refunds as (
    select order_id, sum(refund_amount) as approved_amount
    from {{ ref('stg_sheets__refunds') }}
    where status = 'approved'
    group by order_id
)

select
    o.order_id,
    o.restaurant_id,
    r.restaurant_name,
    r.city,
    o.courier_id,
    o.placed_at,
    o.subtotal_amount,
    o.total_amount,
    c.commission_pct,
    round(o.subtotal_amount * c.commission_pct / 100, 2) as commission_amount,
    o.delivery_fee,
    o.discount_amount,
    coalesce(f.approved_amount, 0) as refund_amount,
    commission_amount + o.delivery_fee - o.discount_amount - refund_amount as net_before_courier,
    k.courier_cost,
    net_before_courier - k.courier_cost as net_after_courier,
    k.order_id is not null as has_shift
from orders as o
inner join {{ ref('stg_supabase__restaurants') }} as r
    on r.restaurant_id = o.restaurant_id
inner join {{ ref('stg_sheets__commission_contracts') }} as c
    on c.restaurant_id = o.restaurant_id
    and o.placed_at::date between c.effective_from and c.effective_to
left join approved_refunds as f
    on f.order_id = o.order_id
left join {{ ref('int_orders__courier_cost') }} as k
    on k.order_id = o.order_id
