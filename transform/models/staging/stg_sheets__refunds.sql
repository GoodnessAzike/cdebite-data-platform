-- order_id is typed by hand: some have a leading # and capitals. Times are UTC, no seconds.
select
    ticket_id,
    {{ clean_id('order_id') }} as order_id,
    reason,
    refund_amount::number(12, 2) as refund_amount,
    status,
    to_timestamp_ntz(created_at, 'YYYY-MM-DD HH24:MI') as created_at
from {{ source('raw', 'google_sheets_support_refunds_disputes') }}
qualify _file_name = max(_file_name) over ()
