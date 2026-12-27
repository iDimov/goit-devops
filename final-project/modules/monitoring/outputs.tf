data "kubernetes_secret_v1" "grafana" {
  metadata {
    name      = "grafana"
    namespace = helm_release.monitoring.namespace
  }
}

output "port_forward" {
  description = "Command that opens Grafana at http://localhost:3000"
  value       = "kubectl port-forward svc/grafana 3000:80 -n ${helm_release.monitoring.namespace}"
}

output "admin_password" {
  description = "Password of the admin user"
  value       = data.kubernetes_secret_v1.grafana.data["admin-password"]
  sensitive   = true
}
