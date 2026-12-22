-- Net before courier must equal what came in minus what went out, to the cent.
select order_id
from {{ ref('fct_order_profit') }}
where net_before_courier
    <> commission_amount + delivery_fee - discount_amount - refund_amount
    or (has_shift and net_after_courier <> net_before_courier - courier_cost)
    or (not has_shift and courier_cost is not null)
