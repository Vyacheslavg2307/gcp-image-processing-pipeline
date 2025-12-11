# IAM Configuration - Service Accounts and Permissions
# Using terraform-google-modules/iam/google for service accounts

# Service account for signed URL generator function
resource "google_service_account" "url_generator" {
  account_id   = "signed-url-generator"
  display_name = "Signed URL Generator Function"
  description  = "Service account for Cloud Function that generates signed URLs for uploads"
  project      = var.project_id
}

# Grant Storage Object Creator permission to URL generator
resource "google_storage_bucket_iam_member" "url_generator_upload" {
  bucket = var.upload_bucket_name
  role   = "roles/storage.objectCreator"
  member = "serviceAccount:${google_service_account.url_generator.email}"

  depends_on = [module.storage]
}

# Grant ability to create signed URLs
resource "google_project_iam_member" "url_generator_signer" {
  project = var.project_id
  role    = "roles/iam.serviceAccountTokenCreator"
  member  = "serviceAccount:${google_service_account.url_generator.email}"
}

# Grant service account the ability to act as itself for signing
resource "google_service_account_iam_member" "url_generator_self_signer" {
  service_account_id = google_service_account.url_generator.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = "serviceAccount:${google_service_account.url_generator.email}"
}

# Grant default compute service account access to upload bucket for signed URL generation
resource "google_storage_bucket_iam_member" "compute_upload_signer" {
  bucket = var.upload_bucket_name
  role   = "roles/storage.objectCreator"
  member = "serviceAccount:${var.project_number}-compute@developer.gserviceaccount.com"

  depends_on = [module.storage]
}

# Service account for image processor function
resource "google_service_account" "processor" {
  account_id   = "image-processor"
  display_name = "Image Processor Function"
  description  = "Service account for Cloud Function that processes uploaded images"
  project      = var.project_id
}

# Grant Storage Object Viewer for reading uploads
resource "google_storage_bucket_iam_member" "processor_read_upload" {
  bucket = var.upload_bucket_name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${google_service_account.processor.email}"

  depends_on = [module.storage]
}

# Grant Storage Object Creator for writing processed images
resource "google_storage_bucket_iam_member" "processor_write_processed" {
  bucket = var.processed_bucket_name
  role   = "roles/storage.objectCreator"
  member = "serviceAccount:${google_service_account.processor.email}"

  depends_on = [module.storage]
}

# Grant Firestore User permission for metadata writes
resource "google_project_iam_member" "processor_firestore" {
  project = var.project_id
  role    = "roles/datastore.user"
  member  = "serviceAccount:${google_service_account.processor.email}"
}


# Cloud Functions service agent permissions
# Grant Eventarc Event Receiver role to Cloud Functions service agent
resource "google_project_iam_member" "cloudfunctions_eventarc" {
  project = var.project_id
  role    = "roles/eventarc.eventReceiver"
  member  = "serviceAccount:${var.project_number}-compute@developer.gserviceaccount.com"
}

# Grant Cloud Run Invoker for Pub/Sub to invoke functions
resource "google_project_iam_member" "pubsub_cloudrun_invoker" {
  project = var.project_id
  role    = "roles/run.invoker"
  member  = "serviceAccount:service-${var.project_number}@gcp-sa-pubsub.iam.gserviceaccount.com"
}

# Grant Artifact Registry Reader for pulling function images
resource "google_project_iam_member" "cloudfunctions_artifact_registry" {
  project = var.project_id
  role    = "roles/artifactregistry.reader"
  member  = "serviceAccount:${var.project_number}-compute@developer.gserviceaccount.com"
}

# Grant logging permissions for all function service accounts
resource "google_project_iam_member" "url_generator_logs" {
  project = var.project_id
  role    = "roles/logging.logWriter"
  member  = "serviceAccount:${google_service_account.url_generator.email}"
}

resource "google_project_iam_member" "processor_logs" {
  project = var.project_id
  role    = "roles/logging.logWriter"
  member  = "serviceAccount:${google_service_account.processor.email}"
}

# Cloud Run Service IAM Bindings for Image Processor
# Allow Pub/Sub service account to invoke image processor
resource "google_cloud_run_service_iam_member" "image_processor_pubsub" {
  service  = "image-processor"
  location = var.region
  role     = "roles/run.invoker"
  member   = "serviceAccount:service-${var.project_number}@gcp-sa-pubsub.iam.gserviceaccount.com"

  depends_on = [module.image_processor]
}

# Allow Pub/Sub service agent to mint OIDC tokens for the processor SA
resource "google_service_account_iam_member" "pubsub_sa_token_creator" {
  service_account_id = google_service_account.processor.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = "serviceAccount:service-${var.project_number}@gcp-sa-pubsub.iam.gserviceaccount.com"
}
