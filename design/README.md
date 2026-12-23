# Design

How CDEBite is built and why: each decision, the alternative, and what was verified.

| Page | Covers |
|---|---|
| [01 AWS infrastructure](01-aws-infrastructure.md) | All AWS pieces, raw bucket, images, alerts |
| [02 Terraform state](02-terraform-state.md) | State file, the hand-made bucket |
| [03 Secrets](03-secrets.md) | Logins without code or state |
| [04 CI and branch rules](04-ci-and-branch-rules.md) | Plan on every PR, protected main |
| [05 Network](05-network.md) | Public subnet, no inbound, outbound ports |
| [06 Airflow server](06-airflow-server.md) | Size, OS, disk, logs, schedule |
| [07 Data model](07-data-model.md) | Sources, dbt layers, lineage |
| [08 Data quality](08-data-quality.md) | Every test and check, and how each came about |
