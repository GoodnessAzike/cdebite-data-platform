# Network

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/network-path-dark.svg">
  <img alt="Network end to end: the Airflow server opens every connection itself, each with its port and proof of identity: Google Sheets 443 with a service account, Supabase 5432 TLS read-only, CDE S3 443 with a read key, SSM, SNS, ECR and the raw bucket 443 with the EC2 role, Snowflake 443 with a key pair. Snowflake reads the raw bucket with an AWS role and external ID and the dashboard code from the public GitHub repo. GitHub Actions reaches ECR with OIDC. Access to Airflow is a Session Manager tunnel; anything from the internet is blocked, 0 inbound." src="images/network-path-light.svg">
</picture>

Every connection, end to end. The server inside it:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/network-flow-dark.svg">
  <img alt="Network: Airflow EC2 in a security group with no inbound rules inside a public subnet, outbound 443, 5432 and 80 through the internet gateway, Session Manager for access, strangers blocked" src="images/network-flow-light.svg">
</picture>

VPC `10.20.0.0/16`, one public subnet `10.20.1.0/24` (eu-central-1a), internet gateway, no NAT.

## Decisions

| Decision | Why | Not chosen |
|---|---|---|
| Public subnet, no NAT | 0 inbound, so no one gets in; NAT ~$35/month | Private subnet + NAT |
| 0 inbound, Session Manager | Access by IAM identity, not network location | Inbound rule for an admin IP |
| Outbound 443, 5432 | Least privilege | All outbound |
| Outbound 80 (with the server) | Ubuntu packages are signed | HTTPS mirrors |
| Default security group emptied | Nothing should get the spare key | AWS default (allows all) |
| One subnet, one AZ | One server | Multi-AZ |
| No auto public IP | The server requests it in its own code | Auto-assign |

**Trade-off:** one wrong inbound rule would expose the server. Guarded by: 0 inbound in code, CI plan on every PR, every security group change read before apply.

## Verified

- Two outbound ports are enough: DNS, instance metadata and time sync aren't filtered by security groups.
- After apply: 0 inbound, 2 outbound, default group 0 rules.

## When it grows

| Now | Grows to | When |
|---|---|---|
| Public subnet, no NAT | Private subnets with NAT or VPC endpoints | More servers, or a compliance requirement |
