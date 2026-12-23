# IAM role for Terraform CI in GitHub Actions: plan only, on pull requests from my repo.
# No access keys: GitHub proves who it is with a short-lived OIDC token, AWS hands back
# credentials that expire. I still run apply myself.

locals {
  # GitHub's immutable subject format (repos created after 15 July 2026): owner and repo
  # names plus their numeric IDs, so a deleted and re-created repo with the same name
  # can't assume this role. IDs from: gh api repos/<owner>/<repo>/actions/oidc/customization/sub
  github_repo  = "GoodnessAzike@98094683/cdebite-data-platform@1501513954"
  state_bucket = "arn:aws:s3:::cdebite-tfstate-a804"
}

# OIDC provider: lets AWS verify GitHub Actions' tokens.
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

# 1. Trust policy: only pull request runs from my repo may assume this role.
# Without the sub check, any workflow in any repo on GitHub could assume it.
data "aws_iam_policy_document" "ci_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${local.github_repo}:pull_request"]
    }
  }
}

resource "aws_iam_role" "ci_plan" {
  name                 = "cdebite-terraform-plan-ci"
  description          = "GitHub Actions: terraform plan on pull requests. Reads settings, never secrets or data."
  assume_role_policy   = data.aws_iam_policy_document.ci_trust.json
  max_session_duration = 3600
}

# 2. Permissions: my own read list. Settings only: no secret values, no customer files.
# A missing action shows up as AccessDenied in CI, then gets added here.
data "aws_iam_policy_document" "ci_read" {
  # State: read the state file. The only write is the lock file.
  statement {
    sid       = "ListStateBucket"
    actions   = ["s3:ListBucket"]
    resources = [local.state_bucket]
  }
  statement {
    sid       = "ReadState"
    actions   = ["s3:GetObject"]
    resources = ["${local.state_bucket}/aws/terraform.tfstate"]
  }
  statement {
    sid = "StateLockFile"
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject",
    ]
    resources = ["${local.state_bucket}/aws/terraform.tfstate.tflock"]
  }

  # Raw and logs buckets: their settings. ListBucket shows file names, never what's inside.
  # No s3:GetObject on raw: customer files stay unreadable.
  statement {
    sid = "ReadBucketSettings"
    actions = [
      "s3:ListBucket",
      "s3:GetBucket*",
      "s3:GetLifecycleConfiguration",
      "s3:GetEncryptionConfiguration",
      "s3:GetAccelerateConfiguration",
      "s3:GetReplicationConfiguration",
    ]
    resources = [aws_s3_bucket.raw.arn, aws_s3_bucket.logs.arn]
  }

  # ECR: repository settings, not the images.
  statement {
    sid = "ReadEcrSettings"
    actions = [
      "ecr:DescribeRepositories",
      "ecr:GetLifecyclePolicy",
      "ecr:ListTagsForResource",
    ]
    resources = [aws_ecr_repository.airflow.arn]
  }

  # SNS: the topic and my subscription's settings.
  statement {
    sid = "ReadSnsSettings"
    actions = [
      "sns:GetTopicAttributes",
      "sns:GetSubscriptionAttributes",
      "sns:ListTagsForResource",
    ]
    resources = [
      aws_sns_topic.alerts.arn,
      "${aws_sns_topic.alerts.arn}:*",
    ]
  }

  # Network and server: VPC, subnet, route table, gateway, security group and instance settings.
  # EC2 Describe actions can't be limited to one resource, so "*". They only read settings.
  statement {
    sid = "ReadNetworkSettings"
    actions = [
      "ec2:DescribeVpcs",
      "ec2:DescribeVpcAttribute",
      "ec2:DescribeSubnets",
      "ec2:DescribeInternetGateways",
      "ec2:DescribeRouteTables",
      "ec2:DescribeSecurityGroups",
      "ec2:DescribeSecurityGroupRules",
      "ec2:DescribeNetworkAcls",
      "ec2:DescribeInstances",
      "ec2:DescribeInstanceAttribute",
      "ec2:DescribeInstanceTypes",
      "ec2:DescribeInstanceCreditSpecifications",
      "ec2:DescribeVolumes",
      "ec2:DescribeTags",
    ]
    resources = ["*"]
  }

  # The Airflow image tag: a plain setting, not a secret.
  statement {
    sid       = "ReadImageTag"
    actions   = ["ssm:GetParameter", "ssm:GetParameters", "ssm:ListTagsForResource"]
    resources = [aws_ssm_parameter.airflow_image_tag.arn]
  }
  statement {
    sid       = "DescribeParameters"
    actions   = ["ssm:DescribeParameters"]
    resources = ["*"]
  }

  # Canonical's public Ubuntu image ID. Public parameters only, never CDEBite secrets.
  statement {
    sid       = "ReadUbuntuImageId"
    actions   = ["ssm:GetParameter", "ssm:GetParameters"]
    resources = ["arn:aws:ssm:${local.region}::parameter/aws/service/canonical/ubuntu/*"]
  }

  # Server schedules and the health check alarm.
  statement {
    sid = "ReadScheduleAndAlarm"
    actions = [
      "scheduler:GetSchedule",
      "cloudwatch:DescribeAlarms",
      "cloudwatch:ListTagsForResource",
    ]
    resources = [
      "arn:aws:scheduler:${local.region}:${local.account}:schedule/default/cdebite-*",
      "arn:aws:cloudwatch:${local.region}:${local.account}:alarm:cdebite-*",
    ]
  }

  # The 09:00 raw check: its function and log group.
  statement {
    sid = "ReadRawCheck"
    actions = [
      "lambda:GetFunction",
      "lambda:GetFunctionCodeSigningConfig",
      "lambda:ListVersionsByFunction",
      "lambda:GetRuntimeManagementConfig",
      "lambda:GetFunctionRecursionConfig",
    ]
    resources = ["arn:aws:lambda:${local.region}:${local.account}:function:cdebite-*"]
  }
  statement {
    sid       = "ReadLogGroups"
    actions   = ["logs:DescribeLogGroups", "logs:ListTagsForResource"]
    resources = ["arn:aws:logs:${local.region}:${local.account}:log-group:*"]
  }

  # IAM: CDEBite roles, instance profiles and the GitHub OIDC provider only.
  statement {
    sid = "ReadCdebiteIam"
    actions = [
      "iam:GetRole",
      "iam:GetRolePolicy",
      "iam:ListRolePolicies",
      "iam:ListAttachedRolePolicies",
      "iam:GetInstanceProfile",
      "iam:GetOpenIDConnectProvider",
    ]
    resources = [
      "arn:aws:iam::${local.account}:role/cdebite-*",
      "arn:aws:iam::${local.account}:instance-profile/cdebite-*",
      aws_iam_openid_connect_provider.github.arn,
    ]
  }
}

resource "aws_iam_role_policy" "ci_read" {
  name   = "cdebite-terraform-plan-read"
  role   = aws_iam_role.ci_plan.id
  policy = data.aws_iam_policy_document.ci_read.json
}

# CI needs this ARN as a GitHub secret (keeps my account ID out of the repo).
output "ci_plan_role_arn" {
  value = aws_iam_role.ci_plan.arn
}
