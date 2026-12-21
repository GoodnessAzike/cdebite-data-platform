# AWS infrastructure

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/aws-infra-dark.svg">
  <img alt="AWS infrastructure: Airflow on EC2 with zero inbound rules, reached through Session Manager, reading secrets from SSM, writing to a raw S3 bucket that Snowflake reads through its own role" src="images/aws-infra-light.svg">
</picture>

## Decisions

| Decision | Why | Not chosen |
|---|---|---|
| Airflow on EC2 | Runs in the cloud like production | Docker locally; MWAA (expensive) |
| Session Manager, 0 inbound | Access by IAM identity, not network location | Inbound rule for an admin IP |
| Raw bucket `cdebite-raw-prod-<random>` | Reveals nothing about the account | Account ID or region in the name |
| Versioning, old versions deleted after 30 days | Undo a bad overwrite; catch slow problems | No versioning |
| Public access blocked, SSE-S3 | Raw data never public; free and simple | SSE-KMS |
| `prevent_destroy` on raw | Protects the raw data | |
| Snowflake reads raw through an IAM role + external ID | Credentials expire | Access keys |
| Images tagged with the commit ID, immutable | Pull Monday's exact version back | `latest` |
| ECR keeps 10 images | About two weeks of rollback | Keep all |
| Task failures emailed through SNS `cdebite-alerts` | Says which task failed and why | |
| CloudWatch alarm on EC2 status | An alert from the server dies with the server | Airflow alerts only |
| Alert email from a private file | Bots scrape emails from public repos | Email in code |
| Tags: project, team, environment, managed_by | See where costs come from | No tags |

## Verified

- SNS email subscription confirmed (it stays `PendingConfirmation` until the link is clicked); test message delivered.

## When it grows

| Now | Grows to | When |
|---|---|---|
| One AWS account | Separate dev and prod accounts | More than one engineer changing infrastructure |

## Not built yet

EC2, CloudWatch alarm, Snowflake role.
