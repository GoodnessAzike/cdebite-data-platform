-- Codes are typed in mixed case (WELCOME15, save20). Orders and events are matched on upper case.
select
    campaign_promo_id,
    campaign_name,
    upper(trim(promo_code)) as promo_code,
    discount_type,
    discount_value::number(12, 2) as discount_value,
    min_order_subtotal::number(12, 2) as min_order_subtotal,
    start_date::date as start_date,
    end_date::date as end_date,
    target_city
from {{ source('raw', 'google_sheets_marketing_campaigns_promos') }}
qualify _file_name = max(_file_name) over ()
