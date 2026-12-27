variable "vpc_cidr_block" {
  description = "VPC CIDR block"
  type        = string
}

variable "public_subnets" {
  description = "Public subnet CIDR blocks"
  type        = list(string)
}

variable "private_subnets" {
  description = "Private subnet CIDR blocks"
  type        = list(string)
}

variable "availability_zones" {
  description = "Availability zones, one per public/private subnet pair"
  type        = list(string)
}

variable "vpc_name" {
  description = "VPC name, also used as a prefix for resource names"
  type        = string
}
