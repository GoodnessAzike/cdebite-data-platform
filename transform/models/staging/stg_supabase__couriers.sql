-- Full load: each file is a complete snapshot. Keep the newest.
select
    courier_id,
    full_name,
    phone_number,
    city,
    vehicle_type,
    {{ to_utc('created_at') }} as created_at
from {{ source('raw', 'supabase_couriers') }}
qualify _file_name = max(_file_name) over ()
