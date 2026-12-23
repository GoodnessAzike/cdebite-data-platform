# 09:00 UTC: a Lambda checks that today's run wrote a file for every raw table, and emails
# the missing ones. It runs outside the server, so it also catches a server that never started.

data "archive_file" "raw_check" {
  type        = "zip"
  source_dir  = "${path.module}/../../monitor"
  output_path = "${path.module}/.build/raw_check.zip"
  excludes    = ["__pycache__"]
}

data "aws_iam_policy_document" "lambda_trust" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "raw_check" {
  name               = "cdebite-raw-check"
  assume_role_policy = data.aws_iam_policy_document.lambda_trust.json
}

# List the raw bucket, never read a file; publish one alert; write its own logs.
data "aws_iam_policy_document" "raw_check" {
  statement {
    sid       = "ListRawBucket"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.raw.arn]
  }
  statement {
    sid       = "PublishAlert"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.alerts.arn]
  }
  statement {
    sid       = "WriteOwnLogs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.raw_check.arn}:*"]
  }
}

resource "aws_iam_role_policy" "raw_check" {
  name   = "cdebite-raw-check"
  role   = aws_iam_role.raw_check.id
  policy = data.aws_iam_policy_document.raw_check.json
}

resource "aws_cloudwatch_log_group" "raw_check" {
  name              = "/aws/lambda/cdebite-raw-check"
  retention_in_days = 30
}

resource "aws_lambda_function" "raw_check" {
  function_name    = "cdebite-raw-check"
  role             = aws_iam_role.raw_check.arn
  filename         = data.archive_file.raw_check.output_path
  source_code_hash = data.archive_file.raw_check.output_base64sha256
  handler          = "raw_check.handler"
  runtime          = "python3.13"
  architectures    = ["arm64"]
  timeout          = 30

  environment {
    variables = {
      RAW_BUCKET      = aws_s3_bucket.raw.id
      ALERT_TOPIC_ARN = aws_sns_topic.alerts.arn
    }
  }

  depends_on = [aws_cloudwatch_log_group.raw_check]
}

# Its own scheduler role: invoke this function only.
resource "aws_iam_role" "raw_check_scheduler" {
  name               = "cdebite-raw-check-scheduler"
  assume_role_policy = data.aws_iam_policy_document.scheduler_trust.json
}

data "aws_iam_policy_document" "raw_check_scheduler" {
  statement {
    actions   = ["lambda:InvokeFunction"]
    resources = [aws_lambda_function.raw_check.arn]
  }
}

resource "aws_iam_role_policy" "raw_check_scheduler" {
  name   = "cdebite-raw-check-scheduler"
  role   = aws_iam_role.raw_check_scheduler.id
  policy = data.aws_iam_policy_document.raw_check_scheduler.json
}

resource "aws_scheduler_schedule" "raw_check" {
  name                         = "cdebite-raw-check"
  schedule_expression          = "cron(0 9 * * ? *)"
  schedule_expression_timezone = "UTC"

  flexible_time_window {
    mode = "OFF"
  }

  target {
    arn      = aws_lambda_function.raw_check.arn
    role_arn = aws_iam_role.raw_check_scheduler.arn

    retry_policy {
      maximum_event_age_in_seconds = 3600
      maximum_retry_attempts       = 3
    }
  }
}

# If the check itself breaks, that is an alert too: a silent check is worse than none.
resource "aws_cloudwatch_metric_alarm" "raw_check_errors" {
  alarm_name          = "cdebite-raw-check-errors"
  alarm_description   = "The 09:00 raw bucket check failed to run"
  namespace           = "AWS/Lambda"
  metric_name         = "Errors"
  dimensions          = { FunctionName = aws_lambda_function.raw_check.function_name }
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
}
