variable "gitops_repo_url" {
  description = "Repository with the Helm chart: Jenkins updates it, Argo CD deploys from it"
  type        = string
  default     = "https://github.com/iDimov/goit-devops-gitops.git"
}

variable "github_username" {
  description = "GitHub user that owns the token"
  type        = string
  default     = "iDimov"
}

variable "github_token" {
  description = "GitHub token with write access to the GitOps repository"
  type        = string
  sensitive   = true
}

variable "allowed_cidrs" {
  description = "CIDR blocks allowed to open Jenkins and Argo CD"
  type        = list(string)
}

variable "use_aurora" {
  description = "Create an Aurora cluster instead of a single RDS instance"
  type        = bool
  default     = false
}
