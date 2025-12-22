# GCP Image Processing Pipeline

Complete AWS to GCP migration with automated infrastructure and secure key management.

---

## Quick Start

### Prerequisites
- GCP project with billing enabled
- `gcloud` CLI configured
- `terraform` >= 1.0
- `jq`, `gsutil`, `curl`

### Manual Setup (Sensitive Credentials Only)

```bash
# 1. Create service account key
gcloud iam service-accounts keys create /tmp/sa-key.json \
  --iam-account=signed-url-generator@PROJECT_ID.iam.gserviceaccount.com \
  --project=PROJECT_ID

# 2. Store in Secret Manager
gcloud secrets versions add signed-url-generator-key \
  --data-file=/tmp/sa-key.json \
  --project=PROJECT_ID

# 3. Cleanup
rm /tmp/sa-key.json
```

### Automated Infrastructure Deployment

```bash
# Initialize and deploy infrastructure
terraform init
terraform plan
terraform apply

# Get API Gateway endpoint
terraform output api_gateway_signed_url_endpoint

# Verify deployment
terraform plan  # Should show: No changes
```

---

## Infrastructure Overview

### Architecture Flow

```
Client → API Gateway → Signed URL Generator (Cloud Function)
              ↓
         Returns signed URL
              ↓
Client uploads → Cloud Storage (upload bucket)
              ↓
         Cloud Storage Notification
              ↓
         Pub/Sub Topic (image-processing-events)
              ↓
         Eventarc Trigger → Image Processor (Cloud Function)
              ↓
    ┌────────┬────────┐
    ↓        ↓        ↓
Thumbnail  Metadata  Logs
(Cloud     (Firestore) (Cloud
Storage)            Logging)
```

### Components (Infrastructure Resources)

| Component | AWS | GCP | Details |
|-----------|-----|-----|---------|
| **Signed URLs** | S3 API | Cloud Function | HTTP endpoint, service account key in Secret Manager |
| **Upload** | S3 bucket | Cloud Storage bucket | `viacheslav-horbachov-idp-uploads` |
| **Trigger** | S3 Event | Cloud Storage Notification | Auto-publishes to Pub/Sub topic |
| **Message Queue** | SQS | Pub/Sub | `image-processing-events` topic + subscription |
| **Processing** | Lambda | Cloud Function Gen 2 | Resize image, extract EXIF, store metadata |
| **Thumbnails** | S3 | Cloud Storage | `viacheslav-horbachov-idp-processed/thumbnails/` |
| **Metadata DB** | DynamoDB + TTL | Firestore | Collection: `image_metadata`, TTL: 90 days |
| **Monitoring** | CloudWatch | Cloud Logging | Function logs + custom dashboard |
| **API** | API Gateway | API Gateway | `POST /v1/signed-url` endpoint |

---

## API Endpoint

**Get Signed URL:**

First, get your API Gateway URL:
```bash
terraform output api_gateway_signed_url_endpoint
```

Then use it to generate signed URLs:
```bash
API_ENDPOINT=$(terraform output -raw api_gateway_signed_url_endpoint)
curl -X POST "$API_ENDPOINT" \
  -H "Content-Type: application/json" \
  -d '{"filename":"image.png","content_type":"image/png"}'
```

**Response:**
```json
{
  "url": "https://storage.googleapis.com/...",
  "filename": "image.png",
  "bucket": "viacheslav-horbachov-idp-uploads",
  "expires_in_seconds": 900
}
```

---

## Testing

### End-to-End Test

```bash
# 1. Get API endpoint
API_ENDPOINT=$(terraform output -raw api_gateway_signed_url_endpoint)

# 2. Get signed URL
SIGNED_URL=$(curl -s -X POST "$API_ENDPOINT" \
  -H "Content-Type: application/json" \
  -d '{"filename":"test.png","content_type":"image/png"}' | jq -r '.url')

# 3. Upload image
curl -X PUT "$SIGNED_URL" \
  -H "Content-Type: image/png" \
  --data-binary @test-image.png

# 4. Verify upload bucket (2 seconds)
sleep 2
gsutil ls gs://viacheslav-horbachov-idp-uploads/

# 5. Check processing (15 seconds)
sleep 15
gsutil ls gs://viacheslav-horbachov-idp-processed/thumbnails/

# 6. View function logs
gcloud functions logs read image-processor --region=us-central1 --limit=5

# 7. Query Firestore metadata
gcloud firestore databases describe
```

### Quick Test Script

```bash
# Run included test script (automated E2E)
bash quick-test.sh
```

---

## Key Features

✅ **Signed URL Generation**
- Service account key in Secret Manager
- Cloud Function generates signed URLs
- 15-minute expiration
- CORS-enabled for client uploads

✅ **Image Processing**
- Automatic thumbnail generation (200x200px)
- EXIF data extraction
- Metadata stored in Firestore
- TTL-based auto-deletion (90 days)

✅ **Reliability**
- Pub/Sub with retry policy (10s-600s exponential backoff)
- Dead Letter Queue for failed messages (max 5 delivery attempts)
- Idempotency check (prevents duplicate processing)
- Point-in-time recovery for Firestore database

✅ **Monitoring**
- Cloud Logging for all function executions
- Custom dashboard (queue depth, latency, errors)
- Alert policy for high queue depth

---

## File Structure

```
.
├── README.md                    # This file
├── *.tf                         # Terraform configuration (12 files)
├── terraform.tfstate*           # State files (local backend)
├── functions/
│   ├── url-generator/
│   │   ├── main.py             # Signed URL generator
│   │   ├── requirements.txt     # Dependencies
│   │   └── source.zip           # Packaged function
│   └── processor/
│       ├── main.py             # Image processor
│       ├── requirements.txt     # Dependencies
│       └── source.zip           # Packaged function
└── scripts/
    ├── quick-test.sh           # End-to-end test
    └── prepare-functions.sh     # Function packaging
```

---

## Terraform Files

| File | Purpose |
|------|---------|
| `main.tf` | Provider configuration |
| `variables.tf` | Input variables |
| `outputs.tf` | Output values |
| `backend.tf` | Remote state configuration |
| `services.tf` | Enable required APIs |
| `storage.tf` | Cloud Storage buckets |
| `functions.tf` | Cloud Functions (both) |
| `iam.tf` | Service accounts & IAM bindings |
| `pubsub.tf` | Pub/Sub topics & subscriptions |
| `firestore.tf` | Firestore database |
| `api_gateway.tf` | API Gateway configuration |
| `monitoring.tf` | Cloud Logging & dashboard |
| `secrets.tf` | Secret Manager IAM |

---

## Environment Variables

### Signed URL Generator Function
- `PROJECT_ID`: GCP project ID
- `UPLOAD_BUCKET`: Upload bucket name
- `URL_EXPIRY_SECONDS`: 900 (15 minutes)
- Secret: `signed-url-generator-key` (service account JSON)

### Image Processor Function
- `PROJECT_ID`: GCP project ID
- `UPLOAD_BUCKET`: Upload bucket name
- `PROCESSED_BUCKET`: Processed bucket name
- `FIRESTORE_DATABASE`: Firestore database
- `METADATA_TTL_DAYS`: 90

---

## Manual Step Explanation

Why certain steps must be manual:

1. **Service Account Key Creation** - Never store private keys in version control
2. **Secret Manager Storage** - Only way to securely manage sensitive credentials

All other infrastructure (62 resources) is fully automated via Terraform.

---

## Troubleshooting

**Signed URL returns 403:**
```bash
# Check Secret Manager permissions
gcloud secrets get-iam-policy signed-url-generator-key
```

**Image not processing:**
```bash
# Check function logs for errors
gcloud functions logs read image-processor --limit=20

# Check Cloud Run permissions
gcloud run services get-iam-policy image-processor --region=us-central1

# Verify Pub/Sub subscription
gcloud pubsub subscriptions describe image-processor-subscription
```

**No metadata in Firestore:**
```bash
# Check processor logs
gcloud functions logs read image-processor --limit=20

# Verify Firestore database exists
gcloud firestore databases describe --database='(default)'

# Check IAM permissions
gcloud projects get-iam-policy $(terraform output -raw project_id) \
  --flatten="bindings[].members" --filter="bindings.members:*image-processor*" \
  --format='table(bindings.role)'
```

---

## Cost Estimate

- Cloud Storage: $2-5/month
- Cloud Functions: $5-10/month
- Pub/Sub: $1-3/month
- Firestore: $2-8/month
- Cloud Logging: $1-2/month
- API Gateway: $3-5/month

**Total: ~$14-33/month** (based on typical usage)

---

## AWS to GCP Migration Summary

| Service | AWS | GCP |
|---------|-----|-----|
| Signed URLs | S3 API | Cloud Function |
| Storage | S3 | Cloud Storage |
| Events | S3 Event | Cloud Storage Notification |
| Queue | SQS | Pub/Sub |
| Processing | Lambda | Cloud Functions |
| Database | DynamoDB | Firestore |
| Monitoring | CloudWatch | Cloud Logging |
| API | API Gateway | API Gateway |

**All AWS features replicated** (except email notifications - intentionally excluded)

---

## Security Notes

- **Service Account Keys:** Stored securely in Secret Manager, never in code
- **IAM Principle of Least Privilege:** Each function has only necessary permissions
- **Private Functions:** Image processor is not publicly accessible
- **CORS:** Configure specific origins in production (currently allows all)
- **Firestore:** Point-in-time recovery enabled for data protection

---

## Next Steps

1. **Deploy:** Run `terraform apply`
2. **Setup Secret:** Execute manual gcloud steps (3 commands only)
3. **Test:** Execute `bash quick-test.sh` (E2E pipeline test)
4. **Monitor:** Check Cloud Logging dashboard via `terraform output monitoring_dashboard_url`
5. **Verify:** Run `terraform plan` to ensure no drift

