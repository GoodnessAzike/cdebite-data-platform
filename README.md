# CDEBite Data Platform

A data pipeline that helps a business solve a data problem. CDEBite's data is scattered across three sources. This project brings it together in one place, so the business can answer its questions when it needs to.

**Status:** in progress, due 23 December 2026.

## The problem

CDEBite is a food delivery company. Its data lives in three places that don't talk to each other, so simple questions are hard to answer. The project brief names four questions the business can't answer today:

1. Is each order making money?
2. Why are deliveries late?
3. Are promos and campaigns working, and where do people drop off before ordering?
4. Can the numbers be trusted?

## Sources

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="design/images/sources-dark.svg">
  <img alt="CDEBite data sources and how their tables link" src="design/images/sources-light.svg">
</picture>

| Source | What's in it | Tables |
|---|---|---|
| Supabase (Postgres) | The app's database | users, restaurants, couriers, orders, order_items, payments |
| AWS S3 (Parquet) | App events and courier GPS pings, one folder per day | app_events, driver_gps_pings |
| Google Sheets | Four trackers kept by hand | promos, commission contracts, courier shifts, refunds |

Three sources and twelve tables, so three ways to extract.

## AWS infrastructure (designed, building next)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="design/images/aws-infra-dark.svg">
  <img alt="AWS infrastructure: Airflow on EC2 with zero inbound rules, reached through Session Manager, reading secrets from SSM, writing to a raw S3 bucket that Snowflake reads through its own role" src="design/images/aws-infra-light.svg">
</picture>

Every part of this was a decision with a reason, for example a Session Manager tunnel instead of an open port, because it checks who I am, not where I am.

**How and why it's built:** every decision, the option I didn't choose, and the assumptions I tested are in [design/](design/README.md).

## What the data showed so far

Before building anything, I read each source and checked it against the brief. The interesting part was the dates. Once the data sits side by side, questions start forming, and answers start forming too.

- **Payments has more rows than orders** (17,327 vs 15,500). Payments are one row per attempt, not per order: a declined card gets a second try. No order was charged twice. Revenue has to count successful payments only.
- **GPS pings have 845 retries**: the same ping sent twice with a new ID, so checking the ID alone misses them. I keep the first copy, because it is the true arrival time.
- **No late data in S3**: 0 events in the wrong day folder across all 31 days, for both datasets.
- **The Google Sheets store times with no time zone.** The cities are in Portugal, so I tested both readings against delivery times. Read as Lisbon time, 23 complaints come before the order was delivered, which is impossible. Read as UTC, none do. So the Sheets are UTC.
- **The real names differ from the brief**: lowercase folders, an extra folder in the S3 path, and a database schema the brief never mentions. The code uses the real names.

## Done so far

- Source diagram, and a plan for how each source is pulled (full load or incremental)
- Access to all three sources with no passwords in code: the Supabase login was taken from AWS SSM and kept in a private file locally, loaded by a script (in the pipeline it will come from my own SSM SecureString), the Google Sheets are read with my own service account, and S3 is read with the AWS CLI
- Profiling with DuckDB and SQL

## Next

- Design the rest: network, CI/CD and the full architecture
- Build it: raw layer in my own AWS account with Terraform, Snowflake, dbt models with tests, Airflow and alerts
