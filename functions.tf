# Cloud Functions (Gen 2) Configuration using official Google module
# Two functions: URL generator, image processor

# Create Cloud Storage bucket for function source code
resource "google_storage_bucket" "function_source" {
  name          = "${var.project_id}-function-source"
  location      = var.region
  project       = var.project_id
  force_destroy = true

  uniform_bucket_level_access = true

  labels = var.labels
}

# 1. Signed URL Generator Function

resource "google_storage_bucket_object" "url_generator_source" {
  name   = "url-generator-${filemd5("${path.module}/functions/url-generator/source.zip")}.zip"
  bucket = google_storage_bucket.function_source.name
  source = "${path.module}/functions/url-generator/source.zip"
}

module "signed_url_generator" {
  source  = "GoogleCloudPlatform/cloud-functions/google"
  version = "~> 0.7"

  function_name = "signed-url-generator"
  location      = var.region
  project_id    = var.project_id
  description   = "Generates signed URLs for direct image uploads to Cloud Storage"
  runtime       = "python311"
  entrypoint    = "generate_signed_url"

  storage_source = {
    bucket     = google_storage_bucket.function_source.name
    object     = google_storage_bucket_object.url_generator_source.name
    generation = null
  }

  service_config = {
    max_instance_count             = var.function_max_instances
    min_instance_count             = var.function_min_instances
    available_memory               = "${var.function_memory_mb}M"
    timeout_seconds                = 60
    service_account_email          = "${var.project_number}-compute@developer.gserviceaccount.com"
    ingress_settings               = "ALLOW_ALL"
    all_traffic_on_latest_revision = true

    runtime_env_variables = {
      PROJECT_ID         = var.project_id
      UPLOAD_BUCKET      = var.upload_bucket_name
      URL_EXPIRY_SECONDS = var.signed_url_expiry_seconds
      ENVIRONMENT        = var.environment
      LOG_EXECUTION_ID   = "true"
    }
  }

  labels = var.labels

  members = {
    invokers = ["allUsers"]
  }

  depends_on = [module.project_services]
}

# 2. Image Processor Function

resource "google_storage_bucket_object" "processor_source" {
  name   = "processor-${filemd5("${path.module}/functions/processor/source.zip")}.zip"
  bucket = google_storage_bucket.function_source.name
  source = "${path.module}/functions/processor/source.zip"
}

module "image_processor" {
  source  = "GoogleCloudPlatform/cloud-functions/google"
  version = "~> 0.7"

  function_name = "image-processor"
  location      = var.region
  project_id    = var.project_id
  description   = "Processes uploaded images: resize, extract metadata, write to Firestore"
  runtime       = "python311"
  entrypoint    = "process_image"

  storage_source = {
    bucket     = google_storage_bucket.function_source.name
    object     = google_storage_bucket_object.processor_source.name
    generation = null
  }

  service_config = {
    max_instance_count             = var.function_max_instances
    min_instance_count             = var.function_min_instances
    available_memory               = "${var.function_memory_mb}M"
    timeout_seconds                = var.function_timeout_seconds
    service_account_email          = google_service_account.processor.email
    ingress_settings               = "ALLOW_ALL"
    all_traffic_on_latest_revision = true
    allow_unauthenticated_access   = true

    runtime_env_variables = {
      PROJECT_ID         = var.project_id
      UPLOAD_BUCKET      = var.upload_bucket_name
      PROCESSED_BUCKET   = var.processed_bucket_name
      FIRESTORE_DATABASE = google_firestore_database.metadata.name
      METADATA_TTL_DAYS  = var.metadata_ttl_days
      ENVIRONMENT        = var.environment
    }
  }

  labels = var.labels

  members = {
    invokers = ["allUsers"]
  }

  depends_on = [module.project_services]
}

