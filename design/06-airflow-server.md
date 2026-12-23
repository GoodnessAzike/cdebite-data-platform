# Airflow server

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/ec2-schedule-dark.svg">
  <img alt="The Airflow server: a scheduler starts it at 06:00, it boots Ubuntu, Docker and Airflow, the DAG runs at 06:15 and writes logs to the logs bucket and data to the raw bucket, the last task stops the server, and a 09:00 hard stop is the backstop" src="images/ec2-schedule-light.svg">
</picture>

## Decisions

| Decision | Why | Not chosen |
|---|---|---|
| Scheduled, not 24/7 | Most files are static | 24/7 (~$29 for two weeks) |
| t4g.large (8 GB, ARM) | 4 GB could kill tasks mid-run | t4g.medium; Intel t3 |
| Ubuntu 24.04 | Same Debian family as Airflow's image | Amazon Linux 2023 |
| 30 GB gp3, encrypted, deleted with the server | The server is disposable: logs in S3, data in S3 and Snowflake | Keep the disk |
| Separate logs bucket | Each bucket has one job | `logs/` in raw |
| Logs kept 7 days | Failures alert by email immediately | 30 or 90 days |
| Scheduler starts, Airflow's last task stops | Never stops mid-task | Fixed stop; by hand |
| Stop task as a teardown + 09:00 hard stop | Net 1: runs after a failed task without hiding it, the run stays failed. Net 2: Airflow itself fails | `all_done` task, which turns a failed run green; one net |
| 06:00 start, 06:15 DAG, 09:00 hard stop (UTC) | Defaults until real run times are known | |
| IMDSv2 required, hop limit 2 | A tricked app can't get the role's credentials; 2 hops reach the Docker containers | IMDSv1 allowed |
| Latest Ubuntu image at first build, then `ignore_changes = [ami]` | A new image shouldn't replace a running server | Always latest; pinned ID; own images (Packer) |
| Docker installed at first boot (`user_data.sh`) | A replaced server rebuilds itself with no manual steps | Installed by hand |
| At every boot, run the image tag CD recorded in SSM | CD pushes the image, not me; the server never builds anything | Build on the server; `latest` tag |
| Airflow metadata in Postgres on the server disk | A rerun only needs the run's window, not history | RDS (~$15 a month for a database used 10 minutes a day) |
| DAG starts unpaused | A replaced server starts with an empty database and must still run at 06:15 | Unpause by hand after every replacement |
| Health check alarm, missing data = healthy | A planned stop shouldn't send an alert | Missing data = alarm |
| 09:00 check: today's file in the raw bucket, else alert | Catches everything, including a server that never starts | Snowflake freshness check; accept the risk |
| Scheduler has its own role: start and stop this server only | Least privilege | Wide EC2 permissions |
| Own Session Manager permissions (5 actions) | Least privilege: the AWS policy allows reading every secret in the account | `AmazonSSMManagedInstanceCore` |

~$4.87 for two weeks at 3 hours a day.

## Verified

- `AmazonSSMManagedInstanceCore` allows `ssm:GetParameter` on `*`; replaced with the 5 actions AWS documents as the Session Manager minimum.
- Simulator on the EC2 role: raw write allowed, raw delete denied, ECR push denied, own secrets allowed, other paths denied.

## When it grows

| Now | Grows to | When |
|---|---|---|
| One EC2 server with Docker | MWAA, or EKS with RDS for the Airflow metadata | More pipelines or teams, or runs outgrow the 3-hour window |
| Email alerts and the 09:00 check | Slack or PagerDuty, and a data observability tool | An on-call rota |
