# Starts the Airflow server every morning; a 09:00 hard stop is the backstop if
# Airflow's own last task can't stop it.

data "aws_iam_policy_document" "scheduler_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["scheduler.amazonaws.com"]
    }
    # Only schedules in this account may use the role.
    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.account]
    }
  }
}

resource "aws_iam_role" "scheduler" {
  name               = "cdebite-airflow-scheduler"
  assume_role_policy = data.aws_iam_policy_document.scheduler_trust.json
}

# Start and stop this server only.
data "aws_iam_policy_document" "scheduler_permissions" {
  statement {
    sid       = "StartStopAirflowServer"
    actions   = ["ec2:StartInstances", "ec2:StopInstances"]
    resources = [aws_instance.airflow.arn]
  }
}

resource "aws_iam_role_policy" "scheduler" {
  name   = "cdebite-airflow-scheduler"
  role   = aws_iam_role.scheduler.id
  policy = data.aws_iam_policy_document.scheduler_permissions.json
}

locals {
  server_schedules = {
    start = { cron = "cron(0 6 * * ? *)", action = "startInstances" }
    stop  = { cron = "cron(0 9 * * ? *)", action = "stopInstances" }
  }
}

resource "aws_scheduler_schedule" "airflow" {
  for_each = local.server_schedules

  name                         = "cdebite-airflow-${each.key}"
  schedule_expression          = each.value.cron
  schedule_expression_timezone = "UTC"

  flexible_time_window {
    mode = "OFF"
  }

  target {
    arn      = "arn:aws:scheduler:::aws-sdk:ec2:${each.value.action}"
    role_arn = aws_iam_role.scheduler.arn
    input    = jsonencode({ InstanceIds = [aws_instance.airflow.id] })

    # Retry for up to an hour, not the default 24: a 15:00 start is no use.
    retry_policy {
      maximum_event_age_in_seconds = 3600
      maximum_retry_attempts       = 3
    }
  }
}
