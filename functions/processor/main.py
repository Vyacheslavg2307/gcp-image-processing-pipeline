"""
Cloud Function to process uploaded images: resize, extract metadata, notify.
Replaces AWS Lambda image processor triggered by SQS.
"""

import os
import json
import base64
from datetime import datetime, timedelta
import functions_framework
from google.cloud import storage, firestore
from PIL import Image
import io


@functions_framework.http
def process_image(request):
    """
    Process uploaded image: resize, extract metadata, write to Firestore.
    Triggered by Pub/Sub push subscription with GCS event data.
    """
    envelope = request.get_json(silent=True)
    if not envelope or "message" not in envelope:
        print("Bad Request: no Pub/Sub message received")
        return ("OK", 200)

    try:
        # Parse Pub/Sub message
        pubsub_message = base64.b64decode(envelope["message"]["data"])
        event_data = json.loads(pubsub_message)
        
        bucket_name = event_data.get('bucket')
        object_name = event_data.get('name')
        generation = event_data.get('generation')
        
        print(f"Processing image: gs://{bucket_name}/{object_name} (generation: {generation})")
        
        # Check for duplicate processing (idempotency)
        db = firestore.Client()
        idempotency_key = f"{object_name}_{generation}"
        
        # Check if already processed
        existing = db.collection('image_metadata').where('idempotencyKey', '==', idempotency_key).limit(1).get()
        if len(list(existing)) > 0:
            print(f"Image already processed: {object_name}")
            return ("Already processed", 200)
        
        # Download image from Cloud Storage
        storage_client = storage.Client()
        bucket = storage_client.bucket(bucket_name)
        blob = bucket.blob(object_name)
        
        # Skip if not an image (check content type and filename extension)
        content_type = blob.content_type or ''
        valid_extensions = ('.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp')
        is_image_ext = any(object_name.lower().endswith(ext) for ext in valid_extensions)
        
        if not content_type.startswith('image/') and not is_image_ext:
            print(f"Skipping non-image file: {object_name}")
            return ("Non-image file skipped", 200)
        
        # Set content type if not already set
        if not content_type.startswith('image/'):
            ext_to_type = {
                '.jpg': 'image/jpeg',
                '.jpeg': 'image/jpeg',
                '.png': 'image/png',
                '.gif': 'image/gif',
                '.webp': 'image/webp',
                '.bmp': 'image/bmp'
            }
            for ext, mime_type in ext_to_type.items():
                if object_name.lower().endswith(ext):
                    content_type = mime_type
                    break
        
        image_bytes = blob.download_as_bytes()
        if not image_bytes:
            print(f"Failed to download image bytes: {object_name}")
            return ("Failed to download", 500)  # Trigger retry
        
        try:
            image = Image.open(io.BytesIO(image_bytes))
            image.load()  # Force load to validate image
        except Exception as e:
            print(f"Failed to open image: {str(e)}")
            return ("Invalid image format", 500)  # Trigger retry so it goes to DLQ
        
        # Extract EXIF data
        exif_data = {}
        if hasattr(image, '_getexif') and image._getexif():
            exif_data = {str(k): str(v) for k, v in image._getexif().items()}
        
        # Resize image (create thumbnail)
        thumbnail = image.copy()
        thumbnail.thumbnail((200, 200), Image.Resampling.LANCZOS)
        
        # Upload processed image
        processed_bucket_name = os.environ.get('PROCESSED_BUCKET')
        processed_bucket = storage_client.bucket(processed_bucket_name)
        processed_blob = processed_bucket.blob(f'thumbnails/{object_name}')
        
        thumb_bytes = io.BytesIO()
        thumbnail.save(thumb_bytes, format=image.format if image.format else 'JPEG')
        thumb_bytes.seek(0)
        processed_blob.upload_from_file(thumb_bytes, content_type=content_type)
        
        print(f"Thumbnail created: gs://{processed_bucket_name}/thumbnails/{object_name}")
        
        # Prepare metadata
        ttl_days = int(os.environ.get('METADATA_TTL_DAYS', 90))
        expires_at = datetime.utcnow() + timedelta(days=ttl_days)
        
        metadata = {
            'idempotencyKey': idempotency_key,
            'objectKey': object_name,
            'generation': generation,
            'bucket': bucket_name,
            'size': blob.size,
            'contentType': content_type,
            'width': image.width,
            'height': image.height,
            'format': image.format,
            'mode': image.mode,
            'uploadedAt': firestore.SERVER_TIMESTAMP,
            'expiresAt': expires_at,
            'processed': True,
            'thumbnailPath': processed_blob.name,
            'thumbnailBucket': processed_bucket_name,
            'exifData': exif_data
        }
        
        # Write to Firestore
        doc_ref = db.collection('image_metadata').add(metadata)
        print(f"Metadata written to Firestore: {doc_ref[1].id}")
        print(f"Image processed successfully: {object_name}")

        return ("OK", 200)

    except Exception as e:
        print(f"Error processing image: {str(e)}")
        return ("Internal Server Error", 500)  # 5xx triggers Pub/Sub retry -> DLQ after max attempts
