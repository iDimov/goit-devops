variable "namespace" {
  description = "Namespace for Argo CD"
  type        = string
  default     = "argocd"
}

variable "chart_version" {
  description = "Argo CD Helm chart version"
  type        = string
  default     = "10.20.4"
}

variable "app_namespace" {
  description = "Namespace for the Django application"
  type        = string
  default     = "django-app"
}

variable "gitops_repo_url" {
  description = "Repository with the Helm chart of the application"
  type        = string
}

variable "ecr_repository_url" {
  description = "ECR repository with the application image"
  type        = string
}

variable "allowed_cidrs" {
  description = "CIDR blocks allowed to open the Argo CD UI"
  type        = list(string)
}
