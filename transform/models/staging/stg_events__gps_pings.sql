-- A retry resends the same ping with a new ping_id. Keep the first copy: its received_at is
-- the true arrival time.
select
    ping_id,
    courier_id,
    nullif(order_id, '') as order_id,
    courier_status,
    latitude,
    longitude,
    speed_kmh,
    heading_deg,
    accuracy_m,
    battery_pct,
    {{ to_utc('ping_timestamp') }} as pinged_at,
    {{ to_utc('received_at') }} as received_at
from {{ source('raw', 's3_events_driver_gps_pings') }}
qualify row_number() over (partition by courier_id, ping_timestamp order by received_at, ping_id) = 1
