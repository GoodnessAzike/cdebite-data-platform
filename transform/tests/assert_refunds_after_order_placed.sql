-- A refund dated before its order was placed belongs to another order: a hand-typed ID that
-- still matches a real order passes the relationships test, but not this one.
select r.ticket_id, r.order_id, r.created_at, o.placed_at
from {{ ref('stg_sheets__refunds') }} as r
inner join {{ ref('stg_supabase__orders') }} as o on o.order_id = r.order_id
where r.created_at < o.placed_at
