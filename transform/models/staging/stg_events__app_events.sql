select
    event_id,
    session_id,
    user_id,
    nullif(order_id, '') as order_id,
    restaurant_id,
    event_name,
    upper(trim(nullif(promo_code, ''))) as promo_code,
    device_platform,
    app_version,
    city,
    try_parse_json(event_properties) as event_properties,
    {{ to_utc('event_timestamp') }} as event_at,
    {{ to_utc('ingested_at') }} as ingested_at
from {{ source('raw', 's3_events_app_events') }}
qualify row_number() over (partition by event_id order by _loaded_at) = 1
