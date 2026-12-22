-- Two rows per restaurant: the rate changed on 2026-10-17. effective_to 2099-12-31 = still active.
select
    contract_id,
    {{ clean_id('restaurant_id') }} as restaurant_id,
    restaurant_name,
    commission_pct::number(5, 2) as commission_pct,
    onboarding_fee::number(12, 2) as onboarding_fee,
    effective_from::date as effective_from,
    effective_to::date as effective_to
from {{ source('raw', 'google_sheets_restaurant_commission_contracts') }}
qualify _file_name = max(_file_name) over ()
