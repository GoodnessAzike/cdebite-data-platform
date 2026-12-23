# Data model

Three sources, 12 tables. Each lands in RAW as it came, then dbt builds it up in layers:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/lineage-dark.svg">
  <img alt="dbt lineage: 12 raw tables each flow into one staging model; a grid shows which intermediate model and marts read each staging model. Orders feed all six. Users and GPS pings are staged and tested but read by no mart; data checks reads the raw refunds and GPS tables directly" src="images/lineage-light.svg">
</picture>

How the staging tables connect. Every line is a relationships test, so a row pointing at nothing fails the build:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/erd-dark.svg">
  <img alt="Entity relationship diagram of the 12 staging models: orders sits in the middle, linked to users, restaurants, couriers and promos; order items, payments and refunds point at orders; commission contracts point at restaurants; courier shifts and GPS pings point at couriers; app events point at users" src="images/erd-light.svg">
</picture>

| Layer | Models | Built as | Tests |
|---|---|---|---|
| Staging | 12, one per raw table | views | 55 |
| Intermediate | 1, `int_orders__courier_cost` | view | 4 |
| Marts | 5, one per business question | tables | 17 |

## Decisions

| Decision | Why | Not chosen |
|---|---|---|
| Courier cost in intermediate | Two marts need the same join, written once | The join inside each mart |
| Keep `stg_supabase__users` with no mart reading it | Repeat customers and VIP use are the next questions | Drop it until a mart needs it |
| Keep `stg_events__gps_pings` with no mart reading it | Route distance is the next delay question | Drop it; the speed check reads raw |
| `not_null` on the 9 foreign keys | An empty link passes the relationships test, then drops out of every join | Relationships tests alone |
| Relationships tests on the 4 event links | Without them, a broken link makes the funnel wrong and nobody notices | Trust the app to log real IDs |
| Data checks read raw refunds and GPS | Staging removes the bad rows, so only raw can count them | Count after staging (always 0) |

## Verified

- `dbt build`: PASS=95 (76 tests, 18 models, 1 grant hook), 0 warnings.
- Model and test counts are from dbt's `manifest.json` after the 23 Dec build.
- Before the 13 new tests on 23 Dec were added, each was run as a query: 0 empty foreign keys, 0 event rows pointing at a missing order, restaurant or promo.
