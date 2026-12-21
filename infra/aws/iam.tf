# IAM role for the Airflow EC2 instance: trust policy, permissions, instance profile.

data "aws_caller_identity" "me" {}
data "aws_region" "current" {}

locals {
  # One path for every CDEBite secret (the secrets live in infra/aws-secrets).
  ssm_prefix      = "/production/data-engineering/cdebite"
  region          = data.aws_region.current.region
  account         = data.aws_caller_identity.me.account_id
  ssm_secrets_arn = "arn:aws:ssm:${local.region}:${local.account}:parameter${local.ssm_prefix}/*"
}

# 1. Trust policy: only EC2 may assume this role.
data "aws_iam_policy_document" "ec2_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "airflow_ec2" {
  name               = "cdebite-airflow-ec2"
  description        = "Airflow EC2 instance role. Least privilege, scoped to CDEBite resources."
  assume_role_policy = data.aws_iam_policy_document.ec2_trust.json
}

# 2. Permissions, each scoped to CDEBite resources only.
data "aws_iam_policy_document" "airflow_permissions" {
  # SSM: read my secrets, only under my path.
  statement {
    sid       = "ReadMySecrets"
    actions   = ["ssm:GetParameter", "ssm:GetParameters"]
    resources = [local.ssm_secrets_arn]
  }

  # Raw S3: ListBucket acts on the bucket ARN, PutObject on objects (/*). No delete.
  statement {
    sid       = "ListRawBucket"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.raw.arn]
  }
  statement {
    sid       = "WriteRawFiles"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.raw.arn}/*"]
  }

  # ECR: log in (AWS only allows "*" for this one), then pull from my repo only.
  # No push: CD does that.
  statement {
    sid       = "EcrLogin"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }
  statement {
    sid = "PullAirflowImage"
    actions = [
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
      "ecr:BatchCheckLayerAvailability",
    ]
    resources = [aws_ecr_repository.airflow.arn]
  }

  # Session Manager: only the 5 actions a session needs. Replaces AWS's ready-made
  # policy, which could also read every secret in the account (simulator test).
  # "*" because these actions can't be limited to one resource.
  statement {
    sid = "SessionManagerTunnel"
    actions = [
      "ssm:UpdateInstanceInformation",
      "ssmmessages:CreateControlChannel",
      "ssmmessages:CreateDataChannel",
      "ssmmessages:OpenControlChannel",
      "ssmmessages:OpenDataChannel",
    ]
    resources = ["*"]
  }

  # Logs bucket: Airflow uploads task logs and reads them back for the UI. No delete:
  # the 7-day lifecycle rule removes them.
  statement {
    sid       = "ListLogsBucket"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.logs.arn]
  }
  statement {
    sid       = "ReadWriteLogs"
    actions   = ["s3:PutObject", "s3:GetObject"]
    resources = ["${aws_s3_bucket.logs.arn}/*"]
  }

  # SNS: publish alerts, to my topic only.
  statement {
    sid       = "SendAlerts"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.alerts.arn]
  }

  # Airflow's last task stops the server when the work is done. This server only.
  statement {
    sid       = "StopItself"
    actions   = ["ec2:StopInstances"]
    resources = [aws_instance.airflow.arn]
  }
}

# The inline policy was renamed from airflow_doors; moved keeps Terraform's record of it.
moved {
  from = aws_iam_role_policy.airflow_doors
  to   = aws_iam_role_policy.airflow_permissions
}

resource "aws_iam_role_policy" "airflow_permissions" {
  name   = "cdebite-airflow-permissions"
  role   = aws_iam_role.airflow_ec2.id
  policy = data.aws_iam_policy_document.airflow_permissions.json
}

# 3. Instance profile: attaches the role to the EC2 instance.
resource "aws_iam_instance_profile" "airflow_ec2" {
  name = "cdebite-airflow-ec2"
  role = aws_iam_role.airflow_ec2.name
}