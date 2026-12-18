# Private ECR repository for the app image.
# Tags are immutable: one git SHA tag and one semver tag point to one digest forever.

variable "prefix" {
  type = string
}

resource "aws_ecr_repository" "app" {
  name                 = "${var.prefix}-campus-app"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true # lab teardown: delete even with images inside

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }
}

# Keep the last 20 images (cost); semver tags are kept forever.
resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name
  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "keep release images (v*)"
        selection = {
          tagStatus      = "tagged"
          tagPatternList = ["v*"]
          countType      = "imageCountMoreThan"
          countNumber    = 100
        }
        action = { type = "expire" }
      },
      {
        rulePriority = 2
        description  = "keep the last 20 images"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = 20
        }
        action = { type = "expire" }
      }
    ]
  })
}

output "repository_url" {
  value = aws_ecr_repository.app.repository_url
}

output "registry" {
  description = "Registry host, e.g. 123456789012.dkr.ecr.us-east-1.amazonaws.com"
  value       = split("/", aws_ecr_repository.app.repository_url)[0]
}
