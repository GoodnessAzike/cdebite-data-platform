"""CDEBite: the four business questions, answered from the marts. Runs in Snowflake."""

import streamlit as st
from snowflake.snowpark.context import get_active_session

MARTS = "CDEBITE.MARTS"


@st.cache_data(ttl=3600)  # the marts change once a day
def query(sql: str):
    return get_active_session().sql(sql).to_pandas()


st.set_page_config(page_title="CDEBite", layout="wide")
st.title("CDEBite")
built = query(
    "select convert_timezone('UTC', max(last_altered))::timestamp_ntz as built "
    "from CDEBITE.INFORMATION_SCHEMA.TABLES where table_schema = 'MARTS'"
)
st.caption(f"Marts last rebuilt {built['BUILT'][0]:%d %b %Y %H:%M} UTC")

profit, delays, promos, trust = st.tabs(["Profit", "Delays", "Promos & funnel", "Trust"])

with profit:
    st.subheader("Is each order making money?")
    p = query(f"""
        select
            count(*) as orders,
            avg(net_before_courier) as avg_before,
            count_if(net_before_courier < 0) as negative,
            avg((not has_shift)::int) * 100 as outside_shift_pct
        from {MARTS}.FCT_ORDER_PROFIT
    """).iloc[0]
    a, b, c = st.columns(3)
    a.metric("Delivered orders", f"{int(p.ORDERS):,}")
    b.metric("Avg net before courier", f"€{p.AVG_BEFORE:.2f}")
    c.metric("Orders losing money before courier", f"{int(p.NEGATIVE):,}")
    # Courier cost is left out on purpose: spread over a few matched orders, it misleads.
    st.info(
        f"Courier cost not shown: {p.OUTSIDE_SHIFT_PCT:.0f}% of deliveries fall outside a "
        "recorded courier shift, so the shift sheet can't support a cost per order. See Trust."
    )
    st.markdown("**Lowest average net per order, by restaurant**")
    st.dataframe(
        query(f"""
            select restaurant_name, city, count(*) as orders,
                   round(avg(net_before_courier), 2) as avg_net_before_courier,
                   count_if(net_before_courier < 0) as orders_negative
            from {MARTS}.FCT_ORDER_PROFIT
            group by 1, 2
            order by avg_net_before_courier
            limit 10
        """),
        hide_index=True,
    )

with delays:
    st.subheader("Why are deliveries late?")
    d = query(f"""
        select
            median(kitchen_minutes) as kitchen,
            median(ride_minutes) as ride,
            median(total_minutes) as total,
            avg(is_late::int) * 100 as late_pct
        from {MARTS}.FCT_DELIVERIES
    """).iloc[0]
    a, b, c, e = st.columns(4)
    a.metric("Median kitchen", f"{d.KITCHEN:.0f} min")
    b.metric("Median ride", f"{d.RIDE:.0f} min")
    c.metric("Median total", f"{d.TOTAL:.0f} min")
    e.metric(
        "Late (over 60 min)",
        f"{d.LATE_PCT:.1f}%",
        help="60 minutes is an assumption: CDEBite has no delivery promise",
    )
    st.markdown("**Slower than usual (above the 90th percentile), by cause**")
    st.bar_chart(
        query(f"""
            select
                case
                    when kitchen_slower_than_usual and ride_slower_than_usual then 'Both'
                    when kitchen_slower_than_usual then 'Kitchen only'
                    when ride_slower_than_usual then 'Ride only'
                end as cause,
                count(*) as orders
            from {MARTS}.FCT_DELIVERIES
            where kitchen_slower_than_usual or ride_slower_than_usual
            group by 1
        """),
        x="CAUSE",
        y="ORDERS",
    )
    st.markdown("**Slowest kitchens**")
    st.dataframe(
        query(f"""
            select restaurant_name, city, count(*) as orders,
                   median(kitchen_minutes) as median_kitchen_minutes,
                   any_value(typical_prep_minutes) as typical_prep_minutes,
                   round(avg(is_late::int) * 100, 1) as late_pct
            from {MARTS}.FCT_DELIVERIES
            group by 1, 2
            order by median_kitchen_minutes desc
            limit 10
        """),
        hide_index=True,
    )

with promos:
    st.subheader("Where do people drop off before ordering?")
    f = query(f"""
        select
            count(*) as "1 Session",
            count_if(viewed_restaurant) as "2 Viewed restaurant",
            count_if(added_item) as "3 Added item",
            count_if(started_checkout) as "4 Started checkout",
            count_if(placed_order) as "5 Placed order",
            count_if(paid) as "6 Paid",
            count_if(delivered) as "7 Delivered"
        from {MARTS}.FCT_CHECKOUT_FUNNEL
    """)
    st.bar_chart(f.T.rename(columns={0: "sessions"}))
    st.subheader("Are promos bringing customers back?")
    st.dataframe(
        query(f"""
            select promo_code, campaign_name, target_city, orders_placed, customers,
                   came_back_pct, discount_given, orders_below_min_spend
            from {MARTS}.FCT_PROMO_PERFORMANCE
            order by came_back_pct desc
        """),
        hide_index=True,
    )

with trust:
    st.subheader("Can the numbers be trusted?")
    st.markdown(
        "Checks between sources, rebuilt every run. A failing row is a finding to fix at the "
        "source, not a pipeline failure. The pipeline itself stops on 79 dbt tests before "
        "these numbers are built."
    )
    st.dataframe(
        query(f"""
            select check_name, affects, rows_checked, rows_failing, failing_pct
            from {MARTS}.FCT_DATA_CHECKS
            order by failing_pct desc
        """),
        hide_index=True,
    )
