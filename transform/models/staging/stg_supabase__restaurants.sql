select
    restaurant_id,
    restaurant_name,
    cuisine_type,
    city,
    street_address,
    latitude::number(9, 6) as latitude,
    longitude::number(9, 6) as longitude,
    avg_prep_time_mins,
    is_active,
    {{ to_utc('created_at') }} as created_at,
    {{ to_utc('updated_at') }} as updated_at
from {{ source('raw', 'supabase_restaurants') }}
qualify row_number() over (partition by restaurant_id order by updated_at desc, _loaded_at desc) = 1
