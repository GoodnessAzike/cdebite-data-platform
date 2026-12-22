-- Blind spot 3: which promo codes bring customers back? One row per promo code.
-- A customer came back if they placed any later order after first using the code.
with orders as (
    select * from {{ ref('stg_supabase__orders') }}
),

first_use as (
    select promo_code, user_id, min(placed_at) as first_used_at
    from orders
    where promo_code is not null
    group by promo_code, user_id
),

came_back as (
    select f.promo_code, count(distinct f.user_id) as customers_came_back
    from first_use as f
    inner join orders as o
        on o.user_id = f.user_id
        and o.placed_at > f.first_used_at
    group by f.promo_code
),

usage as (
    select
        o.promo_code,
        count(*) as orders_placed,
        count_if(o.order_status = 'delivered') as orders_delivered,
        count(distinct o.user_id) as customers,
        sum(iff(o.order_status = 'delivered', o.discount_amount, 0)) as discount_given,
        count_if(o.subtotal_amount < p.min_order_subtotal) as orders_below_min_spend
    from orders as o
    inner join {{ ref('stg_sheets__promos') }} as p
        on p.promo_code = o.promo_code
    group by o.promo_code
)

select
    p.promo_code,
    p.campaign_name,
    p.discount_type,
    p.discount_value,
    p.min_order_subtotal,
    p.target_city,
    coalesce(u.orders_placed, 0) as orders_placed,
    coalesce(u.orders_delivered, 0) as orders_delivered,
    coalesce(u.customers, 0) as customers,
    coalesce(b.customers_came_back, 0) as customers_came_back,
    round(div0(b.customers_came_back, u.customers) * 100, 1) as came_back_pct,
    coalesce(u.discount_given, 0) as discount_given,
    coalesce(u.orders_below_min_spend, 0) as orders_below_min_spend
from {{ ref('stg_sheets__promos') }} as p
left join usage as u
    on u.promo_code = p.promo_code
left join came_back as b
    on b.promo_code = p.promo_code
