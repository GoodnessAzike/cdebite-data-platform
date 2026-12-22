# ECR repository for the Airflow images. One image per git commit.
resource "aws_ecr_repository" "airflow" {
  name = "cdebite-airflow"

  # A tag can't be overwritten, so a commit ID always means one exact image.
  # A mistake gets a new commit and a new tag.
  image_tag_mutability = "IMMUTABLE"
}

# Keep the last 10 images (about two weeks of rollback), delete older ones.
resource "aws_ecr_lifecycle_policy" "airflow" {
  repository = aws_ecr_repository.airflow.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the last 10 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 10
      }
      action = { type = "expire" }
    }]
  })
}
# The image tag the server runs. CD writes it after each push; the server reads it at boot.
# Terraform creates it once and leaves the value to CD.
resource "aws_ssm_parameter" "airflow_image_tag" {
  name  = "${local.ssm_prefix}/airflow/image-tag"
  type  = "String"
  value = "none"

  lifecycle {
    ignore_changes = [value]
  }
}
