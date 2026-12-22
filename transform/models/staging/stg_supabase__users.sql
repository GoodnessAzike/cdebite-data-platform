select
    user_id,
    full_name,
    email,
    phone_number,
    city,
    account_status,
    {{ to_utc('signup_at') }} as signup_at,
    {{ to_utc('updated_at') }} as updated_at
from {{ source('raw', 'supabase_users') }}
qualify row_number() over (partition by user_id order by updated_at desc, _loaded_at desc) = 1
