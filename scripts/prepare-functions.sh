#!/bin/bash
# Script to prepare Cloud Function source code archives

set -e

echo "Preparing Cloud Function source archives..."

# Create scripts directory if it doesn't exist
mkdir -p scripts

# Function to create zip archive
create_zip() {
    local function_name=$1
    local function_dir="functions/${function_name}"
    
    echo "Creating archive for ${function_name}..."
    
    cd "${function_dir}"
    
    # Remove old zip if exists
    rm -f source.zip
    
    # Create new zip with source files
    zip -r source.zip main.py requirements.txt
    
    echo "✓ Created ${function_dir}/source.zip"
    
    cd ../..
}

# Create archives for all three functions
create_zip "url-generator"
create_zip "processor"
create_zip "notifier"

echo ""
echo "All function archives created successfully!"
echo ""
echo "You can now run: terraform init && terraform apply"
