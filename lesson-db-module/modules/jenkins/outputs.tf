data "kubernetes_service_v1" "jenkins" {
  metadata {
    name      = helm_release.jenkins.name
    namespace = helm_release.jenkins.namespace
  }
}

data "kubernetes_secret_v1" "jenkins" {
  metadata {
    name      = helm_release.jenkins.name
    namespace = helm_release.jenkins.namespace
  }
}

output "url" {
  description = "Jenkins URL"
  value       = "http://${data.kubernetes_service_v1.jenkins.status[0].load_balancer[0].ingress[0].hostname}"
}

output "admin_password" {
  description = "Password of the admin user"
  value       = data.kubernetes_secret_v1.jenkins.data["jenkins-admin-password"]
  sensitive   = true
}
