# The image registry. This is the infrastructure half of Q7 in
# archive/docs/infra-audit-log.md: where the image lives.
#
# Who builds it and what pushes it is the other half, and it is not Terraform:
# the build is the application repository's job. Nothing here runs a build, and
# nothing here pulls. The hosts pull with their instance role, which is why the
# compute module is given this repository's ARN.
#
# One repository for one image. conduct-migrations.md says the API, the workers
# and the migrations ship in the same image, so one repository is the whole
# registry this pilot needs. The tag carries the commit; the tag is immutable so
# a deployed tag can never come to mean different bytes.

resource "aws_ecr_repository" "app" {
  name                 = "${var.name}/app"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = false

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = merge(var.tags, { Purpose = "application-image" })
}

# Untagged layers are the build cache of a push that was superseded. They cost
# storage and nothing else, so they go after a week. Tagged images are the
# history: keep the last thirty, which is more than a pilot can deploy.
resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Expire untagged images after 7 days"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 7
        }
        action = { type = "expire" }
      },
      {
        rulePriority = 2
        description  = "Keep the last 30 tagged images"
        selection = {
          tagStatus      = "tagged"
          tagPatternList = ["*"]
          countType      = "imageCountMoreThan"
          countNumber    = 30
        }
        action = { type = "expire" }
      },
    ]
  })
}
