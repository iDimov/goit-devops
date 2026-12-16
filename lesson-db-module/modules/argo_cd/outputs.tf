data "kubernetes_service_v1" "argo_cd" {
  metadata {
    name      = "${helm_release.argo_cd.name}-server"
    namespace = helm_release.argo_cd.namespace
  }
}

data "kubernetes_secret_v1" "argo_cd" {
  metadata {
    name      = "argocd-initial-admin-secret"
    namespace = helm_release.argo_cd.namespace
  }
}

output "url" {
  description = "Argo CD URL"
  value       = "https://${data.kubernetes_service_v1.argo_cd.status[0].load_balancer[0].ingress[0].hostname}"
}

output "admin_password" {
  description = "Initial password of the admin user"
  value       = data.kubernetes_secret_v1.argo_cd.data["password"]
  sensitive   = true
}
