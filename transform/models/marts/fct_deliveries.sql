-- Blind spot 2: why are deliveries slow? One row per delivered order, split into kitchen and
-- ride time. CDEBite has no delivery promise defined; is_late uses 60 minutes from placement, an
-- assumption the source owner allowed, set in dbt_project.yml so the business can change it.
-- typical_prep_minutes is the restaurant's own average from the app, not a proven promise.
-- "Slower than usual" means above the 90th percentile: per restaurant for the kitchen, because
-- the restaurant is what changes kitchen time; across all orders for the ride, because nothing
-- in the data changes ride time.
with orders as (
    select * from {{ ref('stg_supabase__orders') }}
    where order_status = 'delivered'
),

-- Carried while the same courier was carrying another order.
batched as (
    select distinct a.order_id
    from orders as a
    inner join orders as b
        on b.courier_id = a.courier_id
        and b.order_id <> a.order_id
        and a.picked_up_at < b.delivered_at
        and b.picked_up_at < a.delivered_at
),

timed as (
    select
        o.order_id,
        o.restaurant_id,
        r.restaurant_name,
        r.city,
        o.courier_id,
        k.vehicle_type,
        o.placed_at,
        o.picked_up_at,
        o.delivered_at,
        round(datediff(second, o.placed_at, o.picked_up_at) / 60, 1) as kitchen_minutes,
        round(datediff(second, o.picked_up_at, o.delivered_at) / 60, 1) as ride_minutes,
        round(datediff(second, o.placed_at, o.delivered_at) / 60, 1) as total_minutes,
        r.avg_prep_time_mins as typical_prep_minutes,
        kitchen_minutes - typical_prep_minutes as prep_minutes_over_typical,
        round(haversine(r.latitude, r.longitude, o.delivery_latitude, o.delivery_longitude), 2)
            as distance_km,
        b.order_id is not null as is_batched
    from orders as o
    inner join {{ ref('stg_supabase__restaurants') }} as r
        on r.restaurant_id = o.restaurant_id
    inner join {{ ref('stg_supabase__couriers') }} as k
        on k.courier_id = o.courier_id
    left join batched as b
        on b.order_id = o.order_id
)

select
    *,
    percentile_cont(0.9) within group (order by kitchen_minutes)
        over (partition by restaurant_id) as restaurant_kitchen_p90,
    percentile_cont(0.9) within group (order by ride_minutes) over () as ride_p90,
    kitchen_minutes > restaurant_kitchen_p90 as kitchen_slower_than_usual,
    ride_minutes > ride_p90 as ride_slower_than_usual,
    total_minutes > {{ var('late_after_minutes') }} as is_late
from timed
