# Network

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

## Not built yet

Port 80, Session Manager test.
