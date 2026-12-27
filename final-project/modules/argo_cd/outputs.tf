data "kubernetes_secret_v1" "argo_cd" {
  metadata {
    name      = "argocd-initial-admin-secret"
    namespace = helm_release.argo_cd.namespace
  }
}

output "port_forward" {
  description = "Command that opens Argo CD at https://localhost:8081"
  value       = "kubectl port-forward svc/${helm_release.argo_cd.name}-server 8081:443 -n ${helm_release.argo_cd.namespace}"
}

output "admin_password" {
  description = "Initial password of the admin user"
  value       = data.kubernetes_secret_v1.argo_cd.data["password"]
  sensitive   = true
}
