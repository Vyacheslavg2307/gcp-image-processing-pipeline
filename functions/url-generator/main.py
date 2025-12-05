"""
Cloud Function to generate signed URLs for direct image uploads to Cloud Storage.
Uses a service account key for signing.
"""

import os
import functions_framework
from datetime import timedelta
from flask import jsonify
import json
from google.oauth2 import service_account
from google.cloud import secretmanager


@functions_framework.http
def generate_signed_url(request):
    """Generate a signed URL for Cloud Storage upload."""
    
    # CORS headers
    if request.method == 'OPTIONS':
        return '', 204, {
            'Access-Control-Allow-Origin': '*',
            'Access-Control-Allow-Methods': 'POST',
            'Access-Control-Allow-Headers': 'Content-Type',
            'Access-Control-Max-Age': '3600'
        }

    headers = {'Access-Control-Allow-Origin': '*'}

    try:
        bucket_name = os.environ.get('UPLOAD_BUCKET')
        expiry_seconds = int(os.environ.get('URL_EXPIRY_SECONDS', 900))
        
        if not bucket_name:
            return jsonify({'error': 'UPLOAD_BUCKET not configured'}), 500, headers
        
        request_json = request.get_json(silent=True) or {}
        filename = request_json.get('filename')
        content_type = request_json.get('content_type', 'image/jpeg')
        
        if not filename:
            return jsonify({'error': 'filename is required'}), 400, headers
        
        # Validate content type
        if content_type not in ['image/jpeg', 'image/png', 'image/gif', 'image/webp']:
            return jsonify({'error': 'Invalid content_type'}), 400, headers
        
        # Generate signed URL using the service account key
        from google.cloud import storage
        
        # Load service account credentials from Secret Manager
        try:
            project_id = os.environ.get('PROJECT_ID')
            secret_client = secretmanager.SecretManagerServiceClient()
            secret_name = secret_client.secret_version_path(
                project_id, 'signed-url-generator-key', 'latest'
            )
            response = secret_client.access_secret_version(request={'name': secret_name})
            sa_key_json = json.loads(response.payload.data.decode('UTF-8'))
            credentials = service_account.Credentials.from_service_account_info(sa_key_json)
        except Exception as e:
            print(f"Error loading credentials from Secret Manager: {e}")
            import traceback
            traceback.print_exc()
            return jsonify({'error': 'Failed to load credentials from Secret Manager'}), 500, headers
        
        # Create storage client with explicit credentials
        client = storage.Client(credentials=credentials)
        bucket = client.bucket(bucket_name)
        blob = bucket.blob(filename)
        
        url = blob.generate_signed_url(
            version='v4',
            expiration=timedelta(seconds=expiry_seconds),
            method='PUT',
            content_type=content_type
        )
        
        return jsonify({
            'url': url,
            'filename': filename,
            'bucket': bucket_name,
            'content_type': content_type,
            'expires_in_seconds': expiry_seconds,
            'method': 'PUT'
        }), 200, headers
        
    except Exception as e:
        print(f"Error: {e}")
        import traceback
        traceback.print_exc()
        return jsonify({'error': str(e)}), 500, headers
