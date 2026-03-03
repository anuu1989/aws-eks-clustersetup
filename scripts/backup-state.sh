#!/bin/bash
# Script to manually backup Terraform state
# Usage: ./scripts/backup-state.sh <environment> <region>

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

if [ $# -lt 2 ]; then
    print_error "Usage: $0 <environment> <region>"
    print_error "Example: $0 dev ap-southeast-2"
    exit 1
fi

ENVIRONMENT=$1
REGION=$2
BUCKET_NAME="eks-terraform-state-${ENVIRONMENT}"
STATE_KEY="eks-cluster/${ENVIRONMENT}/terraform.tfstate"
BACKUP_DIR="./backups/${ENVIRONMENT}"
TIMESTAMP=$(date +%Y%m%d-%H%M%S)
BACKUP_FILE="${BACKUP_DIR}/terraform.tfstate.${TIMESTAMP}.backup"

print_info "Creating backup of Terraform state..."
print_info "Environment: ${ENVIRONMENT}"
print_info "Region: ${REGION}"
print_info "Bucket: ${BUCKET_NAME}"

# Create backup directory
mkdir -p ${BACKUP_DIR}

# Download current state
print_info "Downloading current state from S3..."
aws s3 cp "s3://${BUCKET_NAME}/${STATE_KEY}" "${BACKUP_FILE}" --region ${REGION}

if [ $? -eq 0 ]; then
    print_info "Backup created successfully: ${BACKUP_FILE}"
    
    # Create a compressed version
    gzip -c "${BACKUP_FILE}" > "${BACKUP_FILE}.gz"
    print_info "Compressed backup: ${BACKUP_FILE}.gz"
    
    # List all backups
    echo ""
    print_info "Available backups:"
    ls -lh ${BACKUP_DIR}/
    
    # Show S3 versions
    echo ""
    print_info "S3 versions (last 10):"
    aws s3api list-object-versions \
        --bucket ${BUCKET_NAME} \
        --prefix ${STATE_KEY} \
        --max-items 10 \
        --region ${REGION} \
        --query 'Versions[*].[VersionId,LastModified,Size]' \
        --output table
else
    print_error "Failed to create backup"
    exit 1
fi
