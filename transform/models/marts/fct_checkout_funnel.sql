-- Blind spot 3: where do users drop off? One row per app session, with the furthest step reached.
-- Payment and delivery come from the order the session placed.
with steps as (
    select
        session_id,
        any_value(user_id) as user_id,
        min(event_at) as session_started_at,
        boolor_agg(event_name = 'app_opened') as opened_app,
        boolor_agg(event_name = 'restaurant_viewed') as viewed_restaurant,
        boolor_agg(event_name = 'item_added') as added_item,
        boolor_agg(event_name = 'checkout_started') as started_checkout,
        boolor_agg(event_name = 'order_placed') as placed_order,
        max(order_id) as order_id
    from {{ ref('stg_events__app_events') }}
    group by session_id
)

select
    s.*,
    coalesce(o.order_status <> 'cancelled', false) as paid,
    coalesce(o.order_status = 'delivered', false) as delivered
from steps as s
left join {{ ref('stg_supabase__orders') }} as o
    on o.order_id = s.order_id
