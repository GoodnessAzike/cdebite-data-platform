-- Full load: each file is a complete snapshot. Keep the newest.
select
    order_item_id,
    order_id,
    item_name,
    item_category,
    quantity,
    unit_price::number(12, 2) as unit_price,
    line_total::number(12, 2) as line_total,
    {{ to_utc('created_at') }} as created_at
from {{ source('raw', 'supabase_order_items') }}
qualify _file_name = max(_file_name) over ()
