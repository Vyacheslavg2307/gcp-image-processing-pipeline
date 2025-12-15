# Firestore Database Configuration

resource "google_firestore_database" "metadata" {
  project     = var.project_id
  name        = "(default)"
  location_id = var.region
  type        = "FIRESTORE_NATIVE"

  # Concurrency mode
  concurrency_mode = "OPTIMISTIC"

  # Prevent accidental deletion
  deletion_policy = "DELETE"

  lifecycle {
    prevent_destroy = true
  }

  # Point-in-time recovery for production
  point_in_time_recovery_enablement = "POINT_IN_TIME_RECOVERY_ENABLED"

  depends_on = [module.project_services]
}

