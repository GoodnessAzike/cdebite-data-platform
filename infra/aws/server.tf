# Airflow server: one EC2 instance, started and stopped on a schedule.
# Disposable: logs go to the logs bucket, data to the raw bucket and Snowflake.

# Canonical publishes the current Ubuntu image ID in a public SSM parameter.
data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/arm64/hvm/ebs-gp3/ami-id"
}

resource "aws_instance" "airflow" {
  # Ubuntu 24.04 ARM: the same Debian family as Airflow's image.
  ami                         = data.aws_ssm_parameter.ubuntu.insecure_value
  instance_type               = "t4g.large" # 8 GB: Airflow needs 4 GB at least, 8 GB ideally
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.airflow.id]
  iam_instance_profile        = aws_iam_instance_profile.airflow_ec2.name
  associate_public_ip_address = true # outbound only: the security group has 0 inbound rules
  user_data = templatefile("${path.module}/user_data.sh", {
    compose_b64    = base64encode(file("${path.module}/../../airflow/docker-compose.yml"))
    region         = local.region
    raw_bucket     = aws_s3_bucket.raw.bucket
    logs_bucket    = aws_s3_bucket.logs.bucket
    topic_arn      = aws_sns_topic.alerts.arn
    tag_param      = aws_ssm_parameter.airflow_image_tag.name
    repository_url = aws_ecr_repository.airflow.repository_url
    registry       = split("/", aws_ecr_repository.airflow.repository_url)[0]
  })
  # Boot settings only run on first boot, so a change to them builds a new server.
  user_data_replace_on_change = true

  # IMDSv2 only: a tricked app can't get the role's credentials.
  # Hop limit 2: Airflow runs in Docker, one network hop from the instance.
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = 30
    encrypted             = true
    delete_on_termination = true
  }

  tags = {
    Name = "cdebite-airflow"
  }

  lifecycle {
    # A new Ubuntu image shouldn't replace a running server.
    # Update on purpose: terraform apply -replace=aws_instance.airflow
    # A stopped server has no public IP, which AWS reports as false; it gets a new one at
    # every start, so this only matters at creation.
    ignore_changes = [ami, associate_public_ip_address]
  }
}

# Alerts when the running server fails its health check. A scheduled stop sends no
# data, and missing data counts as healthy, so a planned stop never alerts.
resource "aws_cloudwatch_metric_alarm" "airflow_status" {
  alarm_name          = "cdebite-airflow-status-check"
  alarm_description   = "Airflow server failed its EC2 status check"
  namespace           = "AWS/EC2"
  metric_name         = "StatusCheckFailed"
  dimensions          = { InstanceId = aws_instance.airflow.id }
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 2
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
}
