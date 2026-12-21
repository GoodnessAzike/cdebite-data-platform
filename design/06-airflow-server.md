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
| Stop task `all_done` + 09:00 hard stop | Net 1: failed DAG. Net 2: Airflow itself fails | One net |
| 06:00 start, 06:15 DAG, 09:00 hard stop (UTC) | Defaults until real run times are known | |
| Own Session Manager permissions (5 actions) | Least privilege: the AWS policy allows reading every secret in the account | `AmazonSSMManagedInstanceCore` |

~$4.87 for two weeks at 3 hours a day.

## Verified

- `AmazonSSMManagedInstanceCore` allows `ssm:GetParameter` on `*`; replaced with the 5 actions AWS documents as the Session Manager minimum.
- Simulator on the EC2 role: raw write allowed, raw delete denied, ECR push denied, own secrets allowed, other paths denied.

## Not built yet

Server, logs bucket, scheduler, port 80. Check Ubuntu sources are `http://` on first boot.
