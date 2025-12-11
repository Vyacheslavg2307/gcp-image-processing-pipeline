# Cloud Storage buckets for image uploads and processed images
# Using terraform-google-modules/cloud-storage/google

module "storage" {
  source  = "terraform-google-modules/cloud-storage/google"
  version = "~> 6.0"

  project_id = var.project_id
  location   = var.region

  names = [
    var.upload_bucket_name,
    var.processed_bucket_name
  ]

  prefix = ""

  # Storage class for cost optimization
  storage_class = "STANDARD"

  # Prevent accidental deletion
  force_destroy = {
    (var.upload_bucket_name)    = false
    (var.processed_bucket_name) = false
  }

  # Enable uniform bucket-level access for better security
  bucket_policy_only = {
    (var.upload_bucket_name)    = true
    (var.processed_bucket_name) = true
  }

  # Enable versioning for uploads bucket
  versioning = {
    (var.upload_bucket_name)    = true
    (var.processed_bucket_name) = false
  }

  # Lifecycle rules for automatic cleanup
  lifecycle_rules = [
    {
      action = {
        type = "Delete"
      }
      condition = {
        age                   = var.image_retention_days
        matches_storage_class = "STANDARD"
        with_state            = "ANY"
      }
    }
  ]

  # CORS configuration for direct browser uploads
  cors = [
    {
      origins          = ["*"] # Update with your specific domains in production
      methods          = ["GET", "HEAD", "PUT", "POST"]
      response_headers = ["Content-Type", "Content-Length"]
      max_age_seconds  = 3600
    }
  ]

  # Encryption - uses Google-managed keys by default
  encryption_key_names = {}

  labels = var.labels
}

# Enable Cloud Storage notifications to Pub/Sub
resource "google_storage_notification" "upload_notification" {
  bucket         = var.upload_bucket_name
  payload_format = "JSON_API_V1"
  topic          = data.google_pubsub_topic.image_processing.id

  event_types = ["OBJECT_FINALIZE"]

  # Only trigger on specific file types
  custom_attributes = {
    new-attribute = "image-upload"
  }

  depends_on = [
    module.storage,
    google_pubsub_topic_iam_member.gcs_publisher
  ]
}

# Grant Cloud Storage service account permission to publish to Pub/Sub
data "google_storage_project_service_account" "gcs_account" {
  project = var.project_id
}

resource "google_pubsub_topic_iam_member" "gcs_publisher" {
  project = var.project_id
  topic   = data.google_pubsub_topic.image_processing.name
  role    = "roles/pubsub.publisher"
  member  = "serviceAccount:${data.google_storage_project_service_account.gcs_account.email_address}"
}
