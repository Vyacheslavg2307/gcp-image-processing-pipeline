# Google Cloud Secret Manager Configuration
# Manages IAM permissions for service account keys stored in Secret Manager
# NOTE: The secret itself is created and populated via gcloud:
#   gcloud iam service-accounts keys create /tmp/sa-key.json \
#     --iam-account=signed-url-generator@PROJECT_ID.iam.gserviceaccount.com
#   gcloud secrets versions add signed-url-generator-key --data-file=/tmp/sa-key.json

# Reference the existing secret (created manually via gcloud)
resource "google_secret_manager_secret" "signed_url_generator_key" {
  secret_id = "signed-url-generator-key"
  project   = var.project_id

  labels = var.labels

  replication {
    auto {}
  }

  lifecycle {
    ignore_changes = [labels]
  }

  depends_on = [module.project_services]
}

# Grant the Compute Engine default service account access to read the secret
# This allows the Cloud Function to access the service account key
resource "google_secret_manager_secret_iam_member" "signed_url_generator_key_accessor" {
  secret_id = google_secret_manager_secret.signed_url_generator_key.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${var.project_number}-compute@developer.gserviceaccount.com"
}
