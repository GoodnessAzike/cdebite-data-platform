-- One row per payment attempt: a declined card and its retry are two payments for one order.
select
    payment_id,
    order_id,
    payment_method,
    payment_status,
    amount::number(12, 2) as amount,
    currency,
    provider_txn_ref,
    attempt_number,
    {{ to_utc('created_at') }} as created_at,
    {{ to_utc('updated_at') }} as updated_at
from {{ source('raw', 'supabase_payments') }}
qualify row_number() over (partition by payment_id order by updated_at desc, _loaded_at desc) = 1
