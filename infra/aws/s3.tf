# A short random code for the bucket name: unique, and reveals nothing about the account.
resource "random_id" "raw_suffix" {
  byte_length = 2
}

# The raw layer: every source lands here first, untouched.
resource "aws_s3_bucket" "raw" {
  bucket = "cdebite-raw-prod-${random_id.raw_suffix.hex}"

  # Deleting raw data must be a deliberate act, never an accident.
  lifecycle {
    prevent_destroy = true
  }
}

# A same-day rerun overwrites the file. Versioning lets me undo a bad overwrite or a delete.
resource "aws_s3_bucket_versioning" "raw" {
  bucket = aws_s3_bucket.raw.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Old versions are kept 30 days: long enough to catch slow problems, wrong-but-not-failed data.
resource "aws_s3_bucket_lifecycle_configuration" "raw" {
  bucket = aws_s3_bucket.raw.id

  rule {
    id     = "expire-old-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }

  depends_on = [aws_s3_bucket_versioning.raw]
}

# Raw holds orders, payments and customers. Nothing about it is ever public.
resource "aws_s3_bucket_public_access_block" "raw" {
  bucket = aws_s3_bucket.raw.id

  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

# SSE-S3: free and simpler. Written in code so a change shows up in a plan.
resource "aws_s3_bucket_server_side_encryption_configuration" "raw" {
  bucket = aws_s3_bucket.raw.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}