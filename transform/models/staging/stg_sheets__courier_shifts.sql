-- Times are UTC with no zone, sometimes without a leading zero (9:00:00). Shifts can cross midnight.
select
    shift_id,
    {{ clean_id('courier_id') }} as courier_id,
    city,
    vehicle_type,
    to_timestamp_ntz(shift_start_ts, 'YYYY-MM-DD HH24:MI:SS') as shift_start_at,
    to_timestamp_ntz(shift_end_ts, 'YYYY-MM-DD HH24:MI:SS') as shift_end_at,
    base_hourly_rate::number(12, 2) as base_hourly_rate,
    peak_bonus_per_order::number(12, 2) as peak_bonus_per_order
from {{ source('raw', 'google_sheets_courier_shifts_incentives') }}
qualify _file_name = max(_file_name) over ()
