# Cloud Monitoring Configuration
# Dashboards and alerting policies for the image processing pipeline

# Custom dashboard for pipeline monitoring
resource "google_monitoring_dashboard" "pipeline" {
  dashboard_json = jsonencode({
    displayName = "Image Processing Pipeline Dashboard"
    mosaicLayout = {
      columns = 12
      tiles = [
        {
          width  = 6
          height = 4
          widget = {
            title = "Pub/Sub - Processing Queue Depth"
            xyChart = {
              dataSets = [{
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = "resource.type=\"pubsub_subscription\" AND resource.labels.subscription_id=\"image-processor-subscription\" AND metric.type=\"pubsub.googleapis.com/subscription/num_undelivered_messages\""
                  }
                }
              }]
            }
          }
        },
        {
          width  = 6
          height = 4
          xPos   = 6
          widget = {
            title = "Pub/Sub - Oldest Unacked Message Age"
            xyChart = {
              dataSets = [{
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = "resource.type=\"pubsub_subscription\" AND resource.labels.subscription_id=\"image-processor-subscription\" AND metric.type=\"pubsub.googleapis.com/subscription/oldest_unacked_message_age\""
                  }
                }
              }]
            }
          }
        },
        {
          width  = 4
          height = 4
          yPos   = 4
          widget = {
            title = "Image Processor - Execution Count"
            xyChart = {
              dataSets = [{
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = "resource.type=\"cloud_run_revision\" AND resource.labels.service_name=\"image-processor\" AND metric.type=\"run.googleapis.com/request_count\""
                  }
                }
              }]
            }
          }
        },
        {
          width  = 4
          height = 4
          xPos   = 4
          yPos   = 4
          widget = {
            title = "Image Processor - Error Rate"
            xyChart = {
              dataSets = [{
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = "resource.type=\"cloud_run_revision\" AND resource.labels.service_name=\"image-processor\" AND metric.type=\"run.googleapis.com/request_count\" AND metric.labels.response_code_class=\"5xx\""
                  }
                }
              }]
            }
          }
        },
        {
          width  = 4
          height = 4
          xPos   = 8
          yPos   = 4
          widget = {
            title = "Image Processor - Execution Time"
            xyChart = {
              dataSets = [{
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = "resource.type=\"cloud_run_revision\" AND resource.labels.service_name=\"image-processor\" AND metric.type=\"run.googleapis.com/request_latencies\""
                  }
                }
              }]
            }
          }
        },
        {
          width  = 6
          height = 4
          yPos   = 8
          widget = {
            title = "Cloud Storage - Upload Bucket Requests"
            xyChart = {
              dataSets = [{
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter = "resource.type=\"gcs_bucket\" AND resource.labels.bucket_name=\"${var.upload_bucket_name}\" AND metric.type=\"storage.googleapis.com/api/request_count\""
                  }
                }
              }]
            }
          }
        },
        {
          width  = 6
          height = 4
          xPos   = 6
          yPos   = 8
          widget = {
            title = "Firestore - Read/Write Operations"
            xyChart = {
              dataSets = [
                {
                  timeSeriesQuery = {
                    timeSeriesFilter = {
                      filter = "resource.type=\"datastore_database\" AND metric.type=\"datastore.googleapis.com/api/request_count\""
                    }
                  }
                }
              ]
            }
          }
        },
        {
          width  = 12
          height = 4
          yPos   = 12
          widget = {
            title = "Dead Letter Queue Messages"
            xyChart = {
              dataSets = [
                {
                  timeSeriesQuery = {
                    timeSeriesFilter = {
                      filter = "resource.type=\"pubsub_subscription\" AND resource.labels.subscription_id=\"image-processing-dlq-subscription\" AND metric.type=\"pubsub.googleapis.com/subscription/num_undelivered_messages\""
                    }
                  }
                }
              ]
            }
          }
        }
      ]
    }
  })

  project = var.project_id

  depends_on = [module.project_services]
}

# Alert Policy: High Pub/Sub Queue Depth
resource "google_monitoring_alert_policy" "high_queue_depth" {
  display_name = "High Processing Queue Depth"
  project      = var.project_id
  combiner     = "OR"

  conditions {
    display_name = "Undelivered messages > 100"

    condition_threshold {
      filter          = "resource.type=\"pubsub_subscription\" AND resource.labels.subscription_id=\"image-processor-subscription\" AND metric.type=\"pubsub.googleapis.com/subscription/num_undelivered_messages\""
      duration        = "300s"
      comparison      = "COMPARISON_GT"
      threshold_value = 100

      aggregations {
        alignment_period   = "60s"
        per_series_aligner = "ALIGN_MEAN"
      }
    }
  }

  alert_strategy {
    auto_close = "1800s"
  }

  documentation {
    content = "The image processing queue has more than 100 undelivered messages. This may indicate processing issues or high upload volume."
  }
}

# Log-based metric for tracking processed images
resource "google_logging_metric" "images_processed" {
  name    = "images_processed_count"
  project = var.project_id
  filter  = "resource.type=\"cloud_run_revision\" AND resource.labels.service_name=\"image-processor\" AND textPayload=~\"Image processed successfully\""

  metric_descriptor {
    metric_kind = "DELTA"
    value_type  = "INT64"
    unit        = "1"
    labels {
      key         = "function_name"
      value_type  = "STRING"
      description = "Name of the function"
    }
  }

  label_extractors = {
    "function_name" = "EXTRACT(resource.labels.service_name)"
  }
}
