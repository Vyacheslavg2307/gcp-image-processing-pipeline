# Pub/Sub configuration for event buffering and notifications
# Using terraform-google-modules/pubsub/google

# Dead letter topic for failed processing messages (must exist before subscription)
resource "google_pubsub_topic" "image_processing_dlq" {
  name    = "image-processing-dlq"
  project = var.project_id
  labels  = var.labels

  depends_on = [module.project_services]
}

# Topic for image processing events from Cloud Storage
module "image_processing_pubsub" {
  source  = "terraform-google-modules/pubsub/google"
  version = "~> 8.3"

  project_id = var.project_id
  topic      = "image-processing-events"

  topic_labels = var.labels

  depends_on = [google_pubsub_topic.image_processing_dlq]
}

# Reference to the topic created by the module
data "google_pubsub_topic" "image_processing" {
  name    = module.image_processing_pubsub.topic
  project = var.project_id

  depends_on = [module.image_processing_pubsub]
}

resource "google_pubsub_subscription" "image_processor" {
  name    = "image-processor-subscription"
  project = var.project_id
  topic   = data.google_pubsub_topic.image_processing.name

  ack_deadline_seconds = 600

  push_config {
    push_endpoint = module.image_processor.function_uri

    oidc_token {
      service_account_email = google_service_account.processor.email
      audience              = module.image_processor.function_uri
    }
  }

  retry_policy {
    minimum_backoff = "10s"
    maximum_backoff = "600s"
  }

  dead_letter_policy {
    dead_letter_topic     = google_pubsub_topic.image_processing_dlq.id
    max_delivery_attempts = 5
  }

  labels = var.labels

  depends_on = [
    google_pubsub_topic.image_processing_dlq,
    module.image_processor
  ]
}

resource "google_pubsub_subscription" "image_processing_dlq_sub" {
  name    = "image-processing-dlq-subscription"
  project = var.project_id
  topic   = google_pubsub_topic.image_processing_dlq.name

  # Retain messages for 7 days for manual inspection
  message_retention_duration = "604800s"
  ack_deadline_seconds       = 60

  labels = var.labels
}

# Grant DLQ permissions
resource "google_pubsub_topic_iam_member" "image_processing_dlq_publisher" {
  project = var.project_id
  topic   = google_pubsub_topic.image_processing_dlq.name
  role    = "roles/pubsub.publisher"
  member  = "serviceAccount:service-${var.project_number}@gcp-sa-pubsub.iam.gserviceaccount.com"
}

