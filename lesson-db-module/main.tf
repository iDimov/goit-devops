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
      Project   = "lesson-db-module"
      ManagedBy = "terraform"
    }
  }
}

locals {
  private_subnets = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]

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
  private_subnets    = local.private_subnets
  availability_zones = ["eu-north-1a", "eu-north-1b", "eu-north-1c"]
  vpc_name           = "lesson-db-module-vpc"
}

module "ecr" {
  source       = "./modules/ecr"
  ecr_name     = "lesson-db-module-ecr"
  scan_on_push = true
}

module "eks" {
  source          = "./modules/eks"
  cluster_name    = "lesson-db-module-eks"
  cluster_version = "1.37"
  subnet_ids      = module.vpc.private_subnet_ids
  instance_type   = "t3.medium"
  desired_size    = 2
  min_size        = 2
  max_size        = 3

  # Nodes need the NAT route to join the cluster
  depends_on = [module.vpc]
}

module "jenkins" {
  source             = "./modules/jenkins"
  cluster_name       = module.eks.cluster_name
  ecr_repository_url = module.ecr.repository_url
  ecr_repository_arn = module.ecr.repository_arn
  source_repo_url    = "https://github.com/iDimov/goit-devops.git"
  source_branch      = "lesson-db-module"
  gitops_repo_url    = var.gitops_repo_url
  github_username    = var.github_username
  github_token       = var.github_token
  allowed_cidrs      = var.allowed_cidrs

  depends_on = [module.eks]
}

module "argo_cd" {
  source             = "./modules/argo_cd"
  gitops_repo_url    = var.gitops_repo_url
  ecr_repository_url = module.ecr.repository_url
  allowed_cidrs      = var.allowed_cidrs

  depends_on = [module.eks]
}

module "rds" {
  source     = "./modules/rds"
  name       = "lesson-db"
  use_aurora = var.use_aurora

  engine   = "postgres"
  multi_az = false

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnet_ids

  # EKS nodes and pods run in the private subnets
  allowed_cidr_blocks = local.private_subnets

  # Maximum for the AWS free plan
  backup_retention_period = 1

  # Lets terraform destroy work without leaving a snapshot
  skip_final_snapshot = true
}
