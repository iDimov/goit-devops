# The bucket and table must exist before this backend is used, see README.md
terraform {
  backend "s3" {
    bucket         = "valerii-dimov-tfstate"
    key            = "lesson-db-module/terraform.tfstate"
    region         = "eu-north-1"
    dynamodb_table = "terraform-locks"
    encrypt        = true
  }
}
