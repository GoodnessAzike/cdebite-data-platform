# The badge for the Airflow server: who may wear it, which doors it opens, and the clip.

data "aws_caller_identity" "me" {}
data "aws_region" "current" {}

locals {
  # One path for every CDEBite secret (the secrets live in infra/aws-secrets).
  ssm_prefix      = "/production/data-engineering/cdebite"
  region          = data.aws_region.current.region
  account         = data.aws_caller_identity.me.account_id
  ssm_secrets_arn = "arn:aws:ssm:${local.region}:${local.account}:parameter${local.ssm_prefix}/*"
}

# 1. Trust: only EC2 may wear this badge.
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
  description        = "Badge for the Airflow server. Least privilege: 5 doors."
  assume_role_policy = data.aws_iam_policy_document.ec2_trust.json
}

# 2. Permissions: the doors, each limited to CDEBite only.
data "aws_iam_policy_document" "airflow_doors" {
  # SSM: read my secrets, only under my path.
  statement {
    sid       = "ReadMySecrets"
    actions   = ["ssm:GetParameter", "ssm:GetParameters"]
    resources = [local.ssm_secrets_arn]
  }

  # Raw S3: list needs the bucket (the shelf), write needs /* (the boxes). No delete.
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

  # Session Manager: only the 5 actions my tunnel needs. Replaces AWS's ready-made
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

  # SNS: publish alerts, to my topic only.
  statement {
    sid       = "SendAlerts"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.alerts.arn]
  }
}

resource "aws_iam_role_policy" "airflow_doors" {
  name   = "cdebite-airflow-doors"
  role   = aws_iam_role.airflow_ec2.id
  policy = data.aws_iam_policy_document.airflow_doors.json
}

# 3. The clip that attaches the badge to the server.
resource "aws_iam_instance_profile" "airflow_ec2" {
  name = "cdebite-airflow-ec2"
  role = aws_iam_role.airflow_ec2.name
}