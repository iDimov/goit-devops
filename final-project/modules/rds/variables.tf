variable "name" {
  description = "Database identifier, also used as a prefix for related resources"
  type        = string
}

variable "use_aurora" {
  description = "true creates an Aurora cluster, false creates a single RDS instance"
  type        = bool
  default     = false
}

# Engine

variable "engine" {
  description = "Database type: postgres or mysql. With use_aurora it becomes aurora-postgresql or aurora-mysql"
  type        = string
  default     = "postgres"

  validation {
    condition     = contains(["postgres", "mysql"], var.engine)
    error_message = "engine must be postgres or mysql."
  }
}

variable "engine_version" {
  description = "Full engine version. null uses the current AWS default for the engine"
  type        = string
  default     = null
}

variable "instance_class" {
  description = "Instance class. null uses db.t4g.micro for RDS and db.t4g.medium for Aurora"
  type        = string
  default     = null
}

variable "multi_az" {
  description = "RDS: standby copy in another availability zone. Aurora: additional reader instance"
  type        = bool
  default     = false
}

# Network

variable "vpc_id" {
  description = "VPC for the security group"
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets in at least two availability zones"
  type        = list(string)

  validation {
    condition     = length(var.subnet_ids) >= 2
    error_message = "subnet_ids must contain at least two subnets."
  }
}

variable "allowed_cidr_blocks" {
  description = "CIDR blocks allowed to connect to the database"
  type        = list(string)
  default     = []
}

variable "allowed_security_group_ids" {
  description = "Security groups allowed to connect to the database"
  type        = list(string)
  default     = []
}

# Database

variable "db_name" {
  description = "Name of the initial database"
  type        = string
  default     = "app"
}

variable "username" {
  description = "Master user name"
  type        = string
  default     = "dbadmin"
}

variable "password" {
  description = "Master user password. null lets AWS generate and rotate it in Secrets Manager"
  type        = string
  default     = null
  sensitive   = true
}

variable "parameters" {
  description = "Database parameters, merged with the module defaults. apply_method is immediate or pending-reboot"
  type = map(object({
    value        = string
    apply_method = optional(string, "immediate")
  }))
  default = {}
}

variable "aurora_cluster_parameters" {
  description = "Cluster-level parameters, used only with Aurora"
  type = map(object({
    value        = string
    apply_method = optional(string, "immediate")
  }))
  default = {}
}

# Storage, used only without Aurora

variable "allocated_storage" {
  description = "Storage size in GB, used only without Aurora"
  type        = number
  default     = 20
}

variable "max_allocated_storage" {
  description = "Storage autoscaling limit in GB, 0 disables autoscaling. Used only without Aurora"
  type        = number
  default     = 100
}

# Maintenance

variable "backup_retention_period" {
  description = "Number of days to keep automatic backups"
  type        = number
  default     = 7
}

variable "deletion_protection" {
  description = "Forbid deleting the database"
  type        = bool
  default     = false
}

variable "skip_final_snapshot" {
  description = "Delete the database without a final snapshot"
  type        = bool
  default     = false
}

variable "allow_major_version_upgrade" {
  description = "Allow upgrading to a new major engine version"
  type        = bool
  default     = false
}

variable "apply_immediately" {
  description = "Apply changes immediately instead of in the maintenance window"
  type        = bool
  default     = false
}
