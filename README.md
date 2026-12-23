# CDEBite Data Platform

CDEBite is a food delivery marketplace in four Portuguese cities: customers order from restaurants in its app, and its couriers deliver. It earns a commission from the restaurant and a delivery fee from the customer, and pays the courier and any promo discount.

**4 in 5 deliveries happened while no courier was on shift.**

12,402 orders were delivered in October. Only 2,327 of them fall inside a courier shift on CDEBite's shift sheet. Shifts start between 08:00 and 19:00; orders arrive around the clock. Either couriers deliver outside paid hours, or the sheet that pays them is incomplete. Until that is settled, the cost of a delivery can't be worked out.

This platform brings CDEBite's three disconnected sources into one warehouse, tests them every day at 06:15 UTC, and answers four business questions from numbers that can be traced back to the source.

## What the data says

| Question | Answer | Built in |
|---|---|---|
| **Is each order making money?** | €15.61 per order on average, before courier pay. 283 orders lose money before courier pay. The cost per order after courier pay is not shown: 81% of deliveries have no shift to charge it to. | [`fct_order_profit`](transform/models/marts/fct_order_profit.sql) |
| **Why are deliveries late?** | 15.5% take over 60 minutes. The kitchen is the cause that varies: median kitchen time ranges from 12 to 45 minutes by restaurant. Ride time is about 25 minutes whatever the distance, vehicle or city, which points at the trip timestamps, not the couriers. | [`fct_deliveries`](transform/models/marts/fct_deliveries.sql) |
| **Are promos working, and where do people drop off?** | 15,500 sessions, 14,402 paid, 12,402 delivered. The 1,098 cancelled orders were never charged. 87% to 92% of promo customers order again. | [`fct_checkout_funnel`](transform/models/marts/fct_checkout_funnel.sql), [`fct_promo_performance`](transform/models/marts/fct_promo_performance.sql) |
| **Can the numbers be trusted?** | Money adds up: 0 payments differ from the order total, 0 orders whose items differ from the subtotal. Courier pay does not: 81% of deliveries fall outside a recorded shift, and 506 bicycle trips imply speeds over 25 km/h. | [`fct_data_checks`](transform/models/marts/fct_data_checks.sql) |

"Late" means over 60 minutes from order to door. CDEBite has no delivery promise; 60 minutes is an assumption the source owner allowed, set once in [`dbt_project.yml`](transform/dbt_project.yml). "Slower than usual" uses each restaurant's own 90th percentile: the first shows what the customer felt, the second shows the cause.

The answers are on a dashboard in Snowflake, one tab per question: [`dashboard/app.py`](dashboard/app.py).

## How it runs

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="design/images/data-flow-dark.svg">
  <img alt="The daily run, sources to dashboard: Google Sheets, Supabase and S3 events are extracted by Airflow at 06:15 into a versioned raw bucket, copied into Snowflake, built by dbt with 76 tests gating the marts, and shown on a Streamlit dashboard. A failed task retries once then emails; the server always stops itself. Built by Terraform, shipped by GitHub Actions." src="design/images/data-flow-light.svg">
</picture>

The AWS side, with every role and network rule: [design/01](design/01-aws-infrastructure.md).

Every day, times in UTC:

1. **06:00** A scheduler starts the Airflow server. At boot it pulls the image CD last published.
2. **06:15** The DAG extracts the last 24 hours from Google Sheets, Supabase and S3 into the raw bucket, as Parquet, one folder per day.
3. Snowflake loads that day's files. A rerun replaces the day, so it never duplicates rows.
4. `dbt build` runs 76 tests and builds the marts. A failed test stops the marts, which keep the last good numbers.
5. The server stops itself. This runs even after a failure, and does not hide it: a failed run stays red.

A failed task retries once, then emails the task, the run and the error.

| Layer | Tool | Why this one |
|---|---|---|
| Infrastructure | Terraform, 3 stacks | Every resource is in code. CI plans every pull request; main is protected |
| Orchestration | Airflow 3 on EC2 | One server, on for about 10 minutes a day. 0 inbound ports; reached through Session Manager |
| Raw storage | S3, versioned | Every file can be recovered. That recovered real data on 22 Dec |
| Warehouse | Snowflake | Reads the raw bucket through its own AWS role: no AWS keys in Snowflake |
| Transformation | dbt Core | Staging cleans each source once; each mart answers one question |
| Dashboard | Streamlit in Snowflake | Deployed from this repository by Terraform; runs as a role that can only read the marts |
| Secrets | SSM Parameter Store | No secret in code, state, CI or logs |
| Delivery | GitHub Actions | CI plans and tests; CD builds the Airflow image and publishes it by commit ID |

## Incident: 22 Dec

The 22 Dec backfill (a full load run by hand at 03:45 UTC) and the first scheduled run used the same load date, so the daily file replaced the backfill in the raw bucket. The daily window held 0 orders, and loading it removed every order from Snowflake. dbt's relationship tests then found 662 refunds and every order item pointing at orders that no longer existed, and stopped the run before the marts were rebuilt. The alert email went out, the server stopped, and the marts kept the previous day's numbers.

The backfill was recovered from the raw bucket's previous file versions into its own load date, so no daily run can overwrite it again. All tests passed on the next build. One data check was also counting reloaded rows as device errors; it now counts copies inside each file.

## Data findings

Found by profiling each source before modelling. Each one is now tested or handled in staging.

- **Payments has more rows than orders** (17,327 vs 15,500). Payments are one row per attempt: a declined card gets a second try. No order was charged twice. Revenue counts successful payments only.
- **GPS pings: 845 resends**, the same ping sent twice by the device. Staging keeps the first copy: it is the true arrival time.
- **No late data in S3**: 0 events in the wrong day folder across all 31 days.
- **The Google Sheets store times with no time zone.** Read as Lisbon time, 23 refund complaints come before the order was delivered, which is impossible. Read as UTC, none do. The source owner later confirmed UTC.
- **Refund order IDs are typed by hand** (`#1234`, capitals): 220 of 662. Cleaned in staging, so all 662 match an order.
- **Real names differ from the documentation**: lowercase folders, an extra folder in the S3 path, an extra database schema. The code uses the real names.

## Design

Every decision and why, what was verified, and what each choice becomes at scale: [design/](design/README.md).

## Repository

| Path | What |
|---|---|
| `extract/` | One module per source: Sheets, Supabase, S3 events. Plain Python, tested with pytest |
| `load/` | Copies one day's files into Snowflake, replacing that day |
| `transform/` | dbt: staging, intermediate, marts, tests |
| `airflow/` | The DAG, the image, and the Compose file the server runs |
| `dashboard/` | The Streamlit app |
| `infra/aws`, `infra/aws-secrets`, `infra/snowflake` | Terraform stacks |
| `.github/` | CI, image CD, pull request template, main branch ruleset |
| `design/` | Decisions and diagrams |

Every pull request runs `ruff check`, `ruff format --check`, `pytest`, `terraform plan`, and an image build that checks the DAG loads.
