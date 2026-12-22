-- An order's steps happen in order: placed, picked up, delivered. A step out of order would make
-- kitchen or ride time negative.
select order_id, placed_at, picked_up_at, delivered_at
from {{ ref('stg_supabase__orders') }}
where order_status = 'delivered'
    and not (placed_at <= picked_up_at and picked_up_at <= delivered_at)
