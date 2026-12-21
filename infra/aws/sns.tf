# The megaphone: Airflow and CloudWatch shout into this topic, SNS emails me.
resource "aws_sns_topic" "alerts" {
  name = "cdebite-alerts"
}

# My email, from a private file, never in the code (bots scrape public repos).
resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}