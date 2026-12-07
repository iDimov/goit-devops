data "aws_caller_identity" "current" {}

resource "aws_ecr_repository" "main" {
  name = var.ecr_name

  # Lets terraform destroy remove a repository that still has images
  force_delete = true

  image_scanning_configuration {
    scan_on_push = var.scan_on_push
  }
}

# Push and pull only from the current AWS account
data "aws_iam_policy_document" "access" {
  statement {
    sid = "AllowAccountPushPull"

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"]
    }

    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
    ]
  }
}

resource "aws_ecr_repository_policy" "access" {
  repository = aws_ecr_repository.main.name
  policy     = data.aws_iam_policy_document.access.json
}
