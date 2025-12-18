# Cloud API Gateway Configuration
# Exposes the signed URL generator Cloud Function as an HTTP API
# Replaces AWS API Gateway HTTP API

# Create the API
resource "google_api_gateway_api" "image_upload_api" {
  provider     = google-beta
  api_id       = "image-upload-api"
  display_name = "Image Upload API"
  project      = var.project_id

  depends_on = [module.project_services]
}

# Create OpenAPI specification for the API Gateway
# This defines the endpoints and how they map to the Cloud Function
resource "google_api_gateway_api_config" "image_upload_api_config" {
  provider             = google-beta
  api                  = google_api_gateway_api.image_upload_api.api_id
  api_config_id_prefix = "config-"
  display_name         = "Image Upload API Config"
  project              = var.project_id

  openapi_documents {
    document {
      path = "openapi.yaml"
      contents = base64encode(templatefile("${path.module}/openapi.yaml", {
        function_url = module.signed_url_generator.function_uri
      }))
    }
  }

  depends_on = [
    google_api_gateway_api.image_upload_api,
    module.signed_url_generator
  ]
}

# Create the API Gateway service (backend)
resource "google_api_gateway_gateway" "image_upload_gateway" {
  provider     = google-beta
  api_config   = google_api_gateway_api_config.image_upload_api_config.id
  gateway_id   = "image-upload-gateway"
  display_name = "Image Upload Gateway"
  project      = var.project_id
  region       = var.region

  depends_on = [google_api_gateway_api_config.image_upload_api_config]
}
