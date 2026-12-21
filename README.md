# CDEBite Data Platform

Brings CDEBite's data from three disconnected sources into one warehouse, so the business can answer its questions from trusted numbers.

## Business questions

CDEBite is a food delivery company. Its data lives in three places that don't talk to each other, so these questions can't be answered today:

1. Is each order making money?
2. Why are deliveries late?
3. Are promos and campaigns working, and where do people drop off before ordering?
4. Can the numbers be trusted?

## Status

| Part | Status |
|---|---|
| Source profiling | Done |
| AWS: raw bucket, secrets, ECR, alerts, IAM roles, network | Built with Terraform |
| CI: plan on every pull request, protected main | Built |
| Airflow server on EC2 | Next |
| Extract, Snowflake, dbt, Airflow DAGs | Planned |

## Architecture

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="design/images/aws-infra-dark.svg">
  <img alt="AWS infrastructure: Airflow on EC2 with zero inbound rules, reached through Session Manager, reading secrets from SSM, writing to a raw S3 bucket that Snowflake reads through its own role" src="design/images/aws-infra-light.svg">
</picture>

Every decision, the alternative and what was verified: [design/](design/README.md).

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

Three sources, twelve tables, three extract methods.

## Data findings

Found by profiling each source before modelling.

- **Payments has more rows than orders** (17,327 vs 15,500). Payments are one row per attempt, not per order: a declined card gets a second try. No order was charged twice. Revenue has to count successful payments only.
- **GPS pings have 845 retries**: the same ping sent twice with a new ID, so checking the ID alone misses them. The first copy is kept: it's the true arrival time.
- **No late data in S3**: 0 events in the wrong day folder across all 31 days, for both datasets.
- **The Google Sheets store times with no time zone.** The cities are in Portugal, so both readings were tested against delivery times. Read as Lisbon time, 23 complaints come before the order was delivered, which is impossible. Read as UTC, none do. So the Sheets are UTC.
- **Real names differ from the documentation**: lowercase folders, an extra folder in the S3 path, and an extra database schema. The code uses the real names.

## Repository layout

| Path | What |
|---|---|
| `infra/aws` | Terraform: main stack (planned by CI) |
| `infra/aws-secrets` | Terraform: secrets stack (applied locally only) |
| `.github/` | CI workflow, pull request template, main branch ruleset |
| `scripts/` | Local helpers (loading secrets for Terraform and profiling) |
| `design/` | Design decisions and diagrams |
