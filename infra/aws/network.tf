# Network for the Airflow EC2 instance: one VPC, one public subnet, no NAT gateway.
#
# Public subnet = a route to the internet gateway. AWS recommends private subnets;
# this design is public because a NAT gateway (~$35/month) is over the $10 budget.
# What keeps it safe: the security group has 0 inbound rules, so nothing can connect in.
# Access is through Session Manager, which the instance reaches outbound on 443.
# Trade-off: one wrong inbound rule would expose the instance (only one wall), so CI
# plans every change and every ~ on the security group gets read before apply.

resource "aws_vpc" "main" {
  cidr_block           = "10.20.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "cdebite-vpc" }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = { Name = "cdebite-igw" }
}

# One subnet in one Availability Zone: one Airflow instance doesn't need more.
# No automatic public IP: the instance asks for one itself, so it's explicit in ec2.tf.
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.20.1.0/24"
  availability_zone       = "eu-central-1a"
  map_public_ip_on_launch = false

  tags = { Name = "cdebite-public-a" }
}

# The route that makes the subnet public: all internet traffic goes to the internet gateway.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = { Name = "cdebite-public" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# Security group for Airflow: 0 inbound rules. Outbound only on 443, 5432 and 80.
# Terraform removes AWS's default "allow all outbound" rule from groups it creates.
# DNS, the instance metadata service and time sync aren't filtered by security groups.
resource "aws_security_group" "airflow" {
  name        = "cdebite-airflow"
  description = "Airflow EC2: no inbound, outbound 443, 5432 and 80 only"
  vpc_id      = aws_vpc.main.id

  tags = { Name = "cdebite-airflow" }
}

resource "aws_vpc_security_group_egress_rule" "https" {
  security_group_id = aws_security_group.airflow.id
  description       = "HTTPS: AWS APIs, Session Manager, ECR, Google Sheets, Snowflake, packages"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "postgres" {
  security_group_id = aws_security_group.airflow.id
  description       = "Postgres: Supabase connection pooler"
  ip_protocol       = "tcp"
  from_port         = 5432
  to_port           = 5432
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "http" {
  security_group_id = aws_security_group.airflow.id
  description       = "HTTP: Ubuntu package mirrors (packages are signed, apt verifies them)"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

# Every VPC comes with a default security group that allows all traffic between its
# members and all outbound. Nothing should use it, so Terraform empties it.
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  tags = { Name = "cdebite-default-unused" }
}
