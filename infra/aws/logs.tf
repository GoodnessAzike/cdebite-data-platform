# Airflow task logs, uploaded at the end of each task (Airflow remote logging).
# Separate from the raw bucket: each bucket has one job, its own retention and access.

resource "random_id" "logs_suffix" {
  byte_length = 2
}

resource "aws_s3_bucket" "logs" {
  bucket = "cdebite-logs-prod-${random_id.logs_suffix.hex}"
}

# No versioning: each log is written once under a unique path and never edited.

resource "aws_s3_bucket_public_access_block" "logs" {
  bucket                  = aws_s3_bucket.logs.id
  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Logs are kept 7 days: failures alert by email immediately.
resource "aws_s3_bucket_lifecycle_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id
  rule {
    id     = "expire-logs"
    status = "Enabled"
    filter {}
    expiration {
      days = 7
    }
  }
}
