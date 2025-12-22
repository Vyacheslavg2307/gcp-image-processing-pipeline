project_id     = "viacheslav-horbachov-idp"
project_number = "849530471715"
region         = "us-central1"
environment    = "idp"

upload_bucket_name    = "viacheslav-horbachov-idp-uploads"
processed_bucket_name = "viacheslav-horbachov-idp-processed"

signed_url_expiry_seconds = 900 # 15 minutes
image_retention_days      = 90
metadata_ttl_days         = 90

# Configure function resources
function_timeout_seconds = 540
function_memory_mb       = 512
function_min_instances   = 1 # Set to 1 to reduce cold starts
function_max_instances   = 5

labels = {
  managed_by  = "terraform"
  project     = "image-processing-pipeline"
  environment = "idp"
}

# GCP APIs to enable for the project
activate_apis = [
  "storage.googleapis.com",              # Cloud Storage for image uploads and processing
  "pubsub.googleapis.com",               # Pub/Sub for event buffering
  "cloudfunctions.googleapis.com",       # Cloud Functions for serverless compute
  "run.googleapis.com",                  # Cloud Run (required by Cloud Functions Gen 2)
  "cloudbuild.googleapis.com",           # Cloud Build for function deployments
  "eventarc.googleapis.com",             # Eventarc for event routing
  "firestore.googleapis.com",            # Firestore for metadata storage
  "secretmanager.googleapis.com",        # Secret Manager for API keys
  "monitoring.googleapis.com",           # Cloud Monitoring for dashboards and alerts
  "logging.googleapis.com",              # Cloud Logging for centralized logs
  "iam.googleapis.com",                  # IAM for service accounts and permissions
  "artifactregistry.googleapis.com",     # Artifact Registry for container images
  "cloudresourcemanager.googleapis.com", # Resource Manager for project management
  "apigateway.googleapis.com",           # API Gateway for HTTP API endpoints
  "servicecontrol.googleapis.com",       # Service Control (required by API Gateway)
  "servicemanagement.googleapis.com",    # Service Management (required by API Gateway)
]
