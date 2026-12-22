# IAM role for image CD in GitHub Actions: on a push to main, build the Airflow image,
# push it to ECR and record its tag. Nothing else: no Terraform, no data, no secrets.

data "aws_iam_policy_document" "cd_trust" {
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
    # Only main: a pull request can build the image but never publish it.
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${local.github_repo}:ref:refs/heads/main"]
    }
  }
}

resource "aws_iam_role" "cd_image" {
  name                 = "cdebite-image-cd"
  description          = "GitHub Actions: push the Airflow image to ECR from main."
  assume_role_policy   = data.aws_iam_policy_document.cd_trust.json
  max_session_duration = 3600
}

data "aws_iam_policy_document" "cd_image" {
  # ECR: log in (AWS only allows "*" for this one), then push to my repo only.
  statement {
    sid       = "EcrLogin"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }
  statement {
    sid = "PushAirflowImage"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage",
      "ecr:BatchGetImage",
    ]
    resources = [aws_ecr_repository.airflow.arn]
  }

  # Record the new tag for the server's next boot. This one parameter only.
  statement {
    sid       = "RecordImageTag"
    actions   = ["ssm:PutParameter"]
    resources = [aws_ssm_parameter.airflow_image_tag.arn]
  }
}

resource "aws_iam_role_policy" "cd_image" {
  name   = "cdebite-image-push"
  role   = aws_iam_role.cd_image.id
  policy = data.aws_iam_policy_document.cd_image.json
}

# CD needs this ARN as a GitHub secret (keeps my account ID out of the repo).
output "cd_image_role_arn" {
  value = aws_iam_role.cd_image.arn
}
