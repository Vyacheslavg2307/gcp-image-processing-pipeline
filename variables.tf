variable "project_id" {
  description = "The GCP project ID"
  type        = string
}

variable "project_number" {
  description = "The GCP project number"
  type        = string
}

variable "region" {
  description = "The GCP region for resources"
  type        = string
  default     = "us-central1"
}

variable "environment" {
  description = "Environment name (e.g., dev, staging, prod)"
  type        = string
  default     = "prod"
}

variable "upload_bucket_name" {
  description = "Name for the upload bucket"
  type        = string
}

variable "processed_bucket_name" {
  description = "Name for the processed images bucket"
  type        = string
}

variable "signed_url_expiry_seconds" {
  description = "Expiry time for signed URLs in seconds"
  type        = number
  default     = 900 # 15 minutes
}

variable "image_retention_days" {
  description = "Number of days to retain images in Cloud Storage before auto-deletion"
  type        = number
  default     = 90
}

variable "metadata_ttl_days" {
  description = "Number of days to retain metadata in Firestore"
  type        = number
  default     = 90
}


variable "pubsub_message_retention_duration" {
  description = "Message retention duration for Pub/Sub"
  type        = string
  default     = "604800s" # 7 days
}

variable "function_timeout_seconds" {
  description = "Timeout for Cloud Functions in seconds"
  type        = number
  default     = 540 # 9 minutes
}

variable "function_memory_mb" {
  description = "Memory allocation for Cloud Functions in MB"
  type        = number
  default     = 512
}

variable "function_min_instances" {
  description = "Minimum number of function instances to reduce cold starts"
  type        = number
  default     = 0
}

variable "function_max_instances" {
  description = "Maximum number of function instances"
  type        = number
  default     = 100
}

variable "labels" {
  description = "Labels to apply to all resources"
  type        = map(string)
  default = {
    managed_by = "terraform"
    project    = "image-processing-pipeline"
  }
}

variable "activate_apis" {
  description = "List of GCP APIs to enable for the project"
  type        = list(string)
  default     = []
}
