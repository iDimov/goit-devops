resource "kubernetes_namespace_v1" "jenkins" {
  metadata {
    name = var.namespace
  }
}

resource "kubernetes_secret_v1" "github" {
  metadata {
    name      = "github"
    namespace = kubernetes_namespace_v1.jenkins.metadata[0].name
  }

  data = {
    username = var.github_username
    token    = var.github_token
  }
}

resource "helm_release" "jenkins" {
  name       = "jenkins"
  namespace  = kubernetes_namespace_v1.jenkins.metadata[0].name
  repository = "https://charts.jenkins.io"
  chart      = "jenkins"
  version    = var.chart_version
  timeout    = 900

  values = [templatefile("${path.module}/values.yaml", {
    ecr_repository_url = var.ecr_repository_url
    source_repo_url    = var.source_repo_url
    source_branch      = var.source_branch
    gitops_repo_url    = var.gitops_repo_url
    github_secret      = kubernetes_secret_v1.github.metadata[0].name
    gitops_chart_path  = var.gitops_chart_path
    jenkinsfile_path   = var.jenkinsfile_path
  })]

  # The first build starts right after the installation and needs ECR access
  depends_on = [
    kubernetes_service_account_v1.kaniko,
    aws_eks_pod_identity_association.kaniko,
    aws_iam_role_policy.kaniko,
  ]
}

# ECR access for Kaniko

resource "kubernetes_service_account_v1" "kaniko" {
  metadata {
    name      = "kaniko"
    namespace = kubernetes_namespace_v1.jenkins.metadata[0].name
  }
}

resource "aws_iam_role" "kaniko" {
  name = "${var.cluster_name}-kaniko"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = ["sts:AssumeRole", "sts:TagSession"]
      Principal = { Service = "pods.eks.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy" "kaniko" {
  name = "ecr-push"
  role = aws_iam_role.kaniko.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:BatchGetImage",
          "ecr:CompleteLayerUpload",
          "ecr:GetDownloadUrlForLayer",
          "ecr:InitiateLayerUpload",
          "ecr:PutImage",
          "ecr:UploadLayerPart",
        ]
        Resource = var.ecr_repository_arn
      },
    ]
  })
}

resource "aws_eks_pod_identity_association" "kaniko" {
  cluster_name    = var.cluster_name
  namespace       = kubernetes_namespace_v1.jenkins.metadata[0].name
  service_account = kubernetes_service_account_v1.kaniko.metadata[0].name
  role_arn        = aws_iam_role.kaniko.arn
}
