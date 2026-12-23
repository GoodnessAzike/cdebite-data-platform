-- Blind spot 4: can the numbers be trusted? One row per check between sources, rebuilt every run.
-- A check with failing rows is a finding to report, not a pipeline failure.
with orders as (
    select * from {{ ref('stg_supabase__orders') }}
),

delivered as (
    select * from orders where order_status = 'delivered'
),

latest_refunds as (
    select * from {{ source('raw', 'google_sheets_support_refunds_disputes') }}
    qualify _file_name = max(_file_name) over ()
),

-- Copies of each ping (courier + moment), counted inside one file: overlapping daily files
-- and reloads repeat the same rows, but only a resend repeats a ping inside a file.
gps_copies as (
    select courier_id, ping_timestamp, max(copies) as copies
    from (
        select _file_name, courier_id, ping_timestamp, count(*) as copies
        from {{ source('raw', 's3_events_driver_gps_pings') }}
        group by 1, 2, 3
    )
    group by 1, 2
),

checks as (
    select
        'Delivered order outside every recorded courier shift' as check_name,
        'courier pay' as affects,
        (select count(*) from delivered) as rows_checked,
        (select count(*) from delivered)
            - (select count(*) from {{ ref('int_orders__courier_cost') }}) as rows_failing

    union all
    select
        'Order never reached delivered or cancelled',
        'delivered rate',
        (select count(*) from orders),
        (select count(*) from orders where order_status not in ('delivered', 'cancelled'))

    union all
    select
        'Promo used below its minimum spend',
        'promo cost',
        (select count(*) from orders where promo_code is not null),
        (select count(*) from orders as o
            inner join {{ ref('stg_sheets__promos') }} as p on p.promo_code = o.promo_code
            where o.subtotal_amount < p.min_order_subtotal)

    union all
    select
        'Refund still pending, so profit is not final',
        'order profit',
        (select count(*) from {{ ref('stg_sheets__refunds') }}),
        (select count(*) from {{ ref('stg_sheets__refunds') }} where status = 'pending')

    union all
    select
        'Successful payment differs from the order total',
        'revenue',
        (select count(*) from {{ ref('stg_supabase__payments') }} where payment_status = 'succeeded'),
        (select count(*) from {{ ref('stg_supabase__payments') }} as p
            inner join orders as o on o.order_id = p.order_id
            where p.payment_status = 'succeeded' and p.amount <> o.total_amount)

    union all
    select
        'Order items do not add up to the order subtotal',
        'revenue',
        (select count(*) from orders),
        (select count(*) from orders as o
            inner join (
                select order_id, sum(line_total) as items_total
                from {{ ref('stg_supabase__order_items') }}
                group by order_id
            ) as i on i.order_id = o.order_id
            where i.items_total <> o.subtotal_amount)

    union all
    select
        'Refund larger than the order total',
        'order profit',
        (select count(*) from {{ ref('stg_sheets__refunds') }}),
        (select count(*) from {{ ref('stg_sheets__refunds') }} as f
            inner join orders as o on o.order_id = f.order_id
            where f.refund_amount > o.total_amount)

    union all
    select
        'GPS ping resent by the device (removed in staging)',
        'delivery times',
        (select sum(copies) from gps_copies),
        (select sum(copies - 1) from gps_copies)

    union all
    select
        'Bicycle delivery faster than 25 km/h',
        'delivery times',
        (select count(*) from {{ ref('fct_deliveries') }} where vehicle_type = 'bicycle'),
        (select count(*) from {{ ref('fct_deliveries') }}
            where vehicle_type = 'bicycle' and distance_km / (ride_minutes / 60) > 25)

    union all
    select
        'Refund order ID typed by hand (# or capitals, cleaned in staging)',
        'refund matching',
        (select count(*) from latest_refunds),
        (select count(*) from latest_refunds
            where order_id <> lower(trim(replace(order_id, '#', ''))))
)

select
    check_name,
    affects,
    rows_checked,
    rows_failing,
    round(div0(rows_failing, rows_checked) * 100, 1) as failing_pct
from checks
