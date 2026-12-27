terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "aws" {
  region = "eu-north-1"

  default_tags {
    tags = {
      Project   = "final-project"
      ManagedBy = "terraform"
    }
  }
}

locals {
  gitops_chart_path = "final-project/django-app"

  cluster_auth = {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--region", "eu-north-1", "--cluster-name", module.eks.cluster_name]
  }
}

provider "kubernetes" {
  host                   = module.eks.cluster_endpoint
  cluster_ca_certificate = base64decode(module.eks.cluster_ca_certificate)

  exec {
    api_version = local.cluster_auth.api_version
    command     = local.cluster_auth.command
    args        = local.cluster_auth.args
  }
}

provider "helm" {
  kubernetes = {
    host                   = module.eks.cluster_endpoint
    cluster_ca_certificate = base64decode(module.eks.cluster_ca_certificate)
    exec                   = local.cluster_auth
  }
}

module "s3_backend" {
  source      = "./modules/s3-backend"
  bucket_name = "valerii-dimov-tfstate"
  table_name  = "terraform-locks"
}

module "vpc" {
  source             = "./modules/vpc"
  vpc_cidr_block     = "10.0.0.0/16"
  public_subnets     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  private_subnets    = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]
  availability_zones = ["eu-north-1a", "eu-north-1b", "eu-north-1c"]
  vpc_name           = "final-project-vpc"
}

module "ecr" {
  source       = "./modules/ecr"
  ecr_name     = "final-project-ecr"
  scan_on_push = true
}

module "eks" {
  source          = "./modules/eks"
  cluster_name    = "final-project-eks"
  cluster_version = "1.37"
  subnet_ids      = module.vpc.private_subnet_ids
  instance_type   = "t3.medium"
  desired_size    = 3
  min_size        = 2
  max_size        = 4

  # Nodes need the NAT route to join the cluster
  depends_on = [module.vpc]
}

resource "random_password" "db" {
  length  = 32
  special = false
}

module "rds" {
  source   = "./modules/rds"
  name     = "final-project-db"
  engine   = "postgres"
  password = random_password.db.result

  use_aurora = var.use_aurora

  vpc_id                     = module.vpc.vpc_id
  subnet_ids                 = module.vpc.private_subnet_ids
  allowed_security_group_ids = [module.eks.cluster_security_group_id]

  # Maximum for the AWS free plan
  backup_retention_period = 1

  # Lets terraform destroy work without leaving a snapshot
  skip_final_snapshot = true
}

module "jenkins" {
  source             = "./modules/jenkins"
  cluster_name       = module.eks.cluster_name
  ecr_repository_url = module.ecr.repository_url
  ecr_repository_arn = module.ecr.repository_arn
  source_repo_url    = "https://github.com/iDimov/goit-devops.git"
  source_branch      = "final-project"
  jenkinsfile_path   = "final-project/Django/Jenkinsfile"
  gitops_repo_url    = var.gitops_repo_url
  gitops_chart_path  = local.gitops_chart_path
  github_username    = var.github_username
  github_token       = var.github_token

  depends_on = [module.eks]
}

module "argo_cd" {
  source             = "./modules/argo_cd"
  gitops_repo_url    = var.gitops_repo_url
  gitops_chart_path  = local.gitops_chart_path
  ecr_repository_url = module.ecr.repository_url
  db_host            = module.rds.endpoint
  db_name            = module.rds.db_name
  db_username        = module.rds.username
  db_password        = random_password.db.result

  depends_on = [module.eks]
}

module "monitoring" {
  source = "./modules/monitoring"

  depends_on = [module.eks]
}
