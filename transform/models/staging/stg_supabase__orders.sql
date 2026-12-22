-- An order is loaded again each time it changes. Keep its latest version.
select
    order_id,
    user_id,
    restaurant_id,
    courier_id,
    nullif(upper(trim(promo_code)), '') as promo_code,
    order_status,
    subtotal_amount::number(12, 2) as subtotal_amount,
    delivery_fee::number(12, 2) as delivery_fee,
    discount_amount::number(12, 2) as discount_amount,
    total_amount::number(12, 2) as total_amount,
    delivery_latitude::number(9, 6) as delivery_latitude,
    delivery_longitude::number(9, 6) as delivery_longitude,
    {{ to_utc('placed_at') }} as placed_at,
    {{ to_utc('preparing_at') }} as preparing_at,
    {{ to_utc('picked_up_at') }} as picked_up_at,
    {{ to_utc('delivered_at') }} as delivered_at,
    {{ to_utc('cancelled_at') }} as cancelled_at,
    {{ to_utc('updated_at') }} as updated_at
from {{ source('raw', 'supabase_orders') }}
qualify row_number() over (partition by order_id order by updated_at desc, _loaded_at desc) = 1
