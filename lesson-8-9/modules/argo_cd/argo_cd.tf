resource "helm_release" "argo_cd" {
  name             = "argocd"
  namespace        = var.namespace
  create_namespace = true
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.chart_version
  timeout          = 600

  values = [templatefile("${path.module}/values.yaml", {
    allowed_cidrs = jsonencode(var.allowed_cidrs)
  })]
}

resource "kubernetes_namespace_v1" "app" {
  metadata {
    name = var.app_namespace
  }
}

# Passwords are created here to keep them out of Git

resource "random_password" "app" {
  for_each = toset(["POSTGRES_PASSWORD", "DJANGO_SECRET_KEY"])

  length  = 50
  special = false
}

resource "kubernetes_secret_v1" "app" {
  metadata {
    name      = "django-app-secret"
    namespace = kubernetes_namespace_v1.app.metadata[0].name
  }

  data = { for key, password in random_password.app : key => password.result }
}

# Argo CD applications and repositories

resource "helm_release" "apps" {
  name      = "argocd-apps"
  namespace = helm_release.argo_cd.namespace
  chart     = "${path.module}/charts"

  values = [yamlencode({
    repositories = [{
      name = "gitops"
      url  = var.gitops_repo_url
    }]
    applications = [{
      name           = "django-app"
      namespace      = kubernetes_namespace_v1.app.metadata[0].name
      repoURL        = var.gitops_repo_url
      targetRevision = "main"
      path           = "charts/django-app"
      parameters = {
        "image.repository" = var.ecr_repository_url
      }
    }]
  })]

  depends_on = [kubernetes_secret_v1.app]
}
