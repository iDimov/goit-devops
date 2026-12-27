resource "helm_release" "argo_cd" {
  name             = "argocd"
  namespace        = var.namespace
  create_namespace = true
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.chart_version
  timeout          = 600

  values = [file("${path.module}/values.yaml")]
}

resource "kubernetes_namespace_v1" "app" {
  metadata {
    name = var.app_namespace
  }
}

# Secrets are created here to keep them out of Git

resource "random_password" "django_secret_key" {
  length  = 50
  special = false
}

resource "kubernetes_secret_v1" "app" {
  metadata {
    name      = "django-app-secret"
    namespace = kubernetes_namespace_v1.app.metadata[0].name
  }

  data = {
    DJANGO_SECRET_KEY = random_password.django_secret_key.result
    POSTGRES_PASSWORD = var.db_password
  }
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
      path           = var.gitops_chart_path
      parameters = {
        "image.repository"     = var.ecr_repository_url
        "config.POSTGRES_HOST" = var.db_host
        "config.POSTGRES_DB"   = var.db_name
        "config.POSTGRES_USER" = var.db_username
      }
    }]
  })]

  depends_on = [kubernetes_secret_v1.app]
}
