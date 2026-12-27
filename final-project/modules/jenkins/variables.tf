variable "namespace" {
  description = "Namespace for Jenkins"
  type        = string
  default     = "jenkins"
}

variable "chart_version" {
  description = "Jenkins Helm chart version"
  type        = string
  default     = "5.14.17"
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
}

variable "ecr_repository_url" {
  description = "ECR repository the pipeline pushes to"
  type        = string
}

variable "ecr_repository_arn" {
  description = "ARN of the ECR repository"
  type        = string
}

variable "source_repo_url" {
  description = "Repository with the application code and Jenkinsfile"
  type        = string
}

variable "source_branch" {
  description = "Branch to build"
  type        = string
}

variable "gitops_repo_url" {
  description = "Repository where the pipeline updates the image tag"
  type        = string
}

variable "github_username" {
  description = "GitHub user that owns the token"
  type        = string
}

variable "github_token" {
  description = "GitHub token with write access to the GitOps repository"
  type        = string
  sensitive   = true
}

variable "gitops_chart_path" {
  description = "Path to the Helm chart in the GitOps repository"
  type        = string
}

variable "jenkinsfile_path" {
  description = "Path to the Jenkinsfile in the source repository"
  type        = string
}
