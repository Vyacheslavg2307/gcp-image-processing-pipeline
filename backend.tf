# Terraform Backend Configuration

terraform {
  backend "gcs" {
    bucket = "viacheslav-horbachov-idp-tf-state"
    prefix = "task-3"
  }
}
