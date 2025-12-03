# Enable required GCP APIs and services
# Using terraform-google-modules/project-factory/google//modules/project_services

module "project_services" {
  source  = "terraform-google-modules/project-factory/google//modules/project_services"
  version = "~> 18.2"

  project_id = var.project_id

  activate_apis = var.activate_apis

  disable_services_on_destroy = false
  disable_dependent_services  = false
}
