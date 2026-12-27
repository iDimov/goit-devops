data "kubernetes_secret_v1" "jenkins" {
  metadata {
    name      = helm_release.jenkins.name
    namespace = helm_release.jenkins.namespace
  }
}

output "port_forward" {
  description = "Command that opens Jenkins at http://localhost:8080"
  value       = "kubectl port-forward svc/${helm_release.jenkins.name} 8080:8080 -n ${helm_release.jenkins.namespace}"
}

output "admin_password" {
  description = "Password of the admin user"
  value       = data.kubernetes_secret_v1.jenkins.data["jenkins-admin-password"]
  sensitive   = true
}
