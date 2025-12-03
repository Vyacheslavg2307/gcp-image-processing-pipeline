output "project_id" {
  description = "The GCP project ID"
  value       = var.project_id
}

output "upload_bucket_name" {
  description = "Name of the upload bucket"
  value       = var.upload_bucket_name
}

output "processed_bucket_name" {
  description = "Name of the processed images bucket"
  value       = var.processed_bucket_name
}

output "upload_bucket_url" {
  description = "URL of the upload bucket"
  value       = "gs://${var.upload_bucket_name}"
}

output "buckets" {
  description = "Bucket details from storage module"
  value       = module.storage.buckets
}

output "signed_url_generator_function_url" {
  description = "URL of the signed URL generator function"
  value       = module.signed_url_generator.function_uri
}

output "image_processing_topic" {
  description = "Pub/Sub topic for image processing events"
  value       = data.google_pubsub_topic.image_processing.name
}

output "firestore_database" {
  description = "Firestore database name"
  value       = google_firestore_database.metadata.name
}

output "service_accounts" {
  description = "Service accounts created for the pipeline"
  value = {
    url_generator = google_service_account.url_generator.email
    processor     = google_service_account.processor.email
  }
}

output "monitoring_dashboard_url" {
  description = "URL to the monitoring dashboard"
  value       = "https://console.cloud.google.com/monitoring/dashboards/custom/${google_monitoring_dashboard.pipeline.id}?project=${var.project_id}"
}

output "api_gateway_url" {
  description = "URL of the Image Upload API Gateway"
  value       = google_api_gateway_gateway.image_upload_gateway.default_hostname
}

output "api_gateway_signed_url_endpoint" {
  description = "Full endpoint URL for generating signed URLs"
  value       = "https://${google_api_gateway_gateway.image_upload_gateway.default_hostname}/v1/signed-url"
}
