#!/bin/bash
# Script to restore Terraform state from backup
# Usage: ./scripts/restore-state.sh <environment> <region> <backup-file-or-version-id>

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

if [ $# -lt 3 ]; then
    print_error "Usage: $0 <environment> <region> <backup-file-or-version-id>"
    print_error "Example: $0 dev ap-southeast-2 ./backups/dev/terraform.tfstate.20240101-120000.backup"
    print_error "Or:      $0 dev ap-southeast-2 <version-id>"
    exit 1
fi

ENVIRONMENT=$1
REGION=$2
SOURCE=$3
BUCKET_NAME="eks-terraform-state-${ENVIRONMENT}"
STATE_KEY="eks-cluster/${ENVIRONMENT}/terraform.tfstate"

print_warning "=========================================="
print_warning "WARNING: This will restore Terraform state"
print_warning "=========================================="
print_warning "Environment: ${ENVIRONMENT}"
print_warning "Region: ${REGION}"
print_warning "Bucket: ${BUCKET_NAME}"
print_warning "Source: ${SOURCE}"
echo ""
read -p "Are you sure you want to continue? (yes/no): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    print_info "Restore cancelled"
    exit 0
fi

# Create a backup of current state before restoring
TIMESTAMP=$(date +%Y%m%d-%H%M%S)
BACKUP_DIR="./backups/${ENVIRONMENT}"
mkdir -p ${BACKUP_DIR}
CURRENT_BACKUP="${BACKUP_DIR}/terraform.tfstate.before-restore-${TIMESTAMP}.backup"

print_info "Creating backup of current state before restore..."
aws s3 cp "s3://${BUCKET_NAME}/${STATE_KEY}" "${CURRENT_BACKUP}" --region ${REGION} 2>/dev/null || print_warning "No current state to backup"

# Check if source is a file or version ID
if [ -f "$SOURCE" ]; then
    # Restore from local file
    print_info "Restoring from local file: ${SOURCE}"
    aws s3 cp "${SOURCE}" "s3://${BUCKET_NAME}/${STATE_KEY}" --region ${REGION}
else
    # Restore from S3 version
    print_info "Restoring from S3 version: ${SOURCE}"
    aws s3api copy-object \
        --bucket ${BUCKET_NAME} \
        --copy-source "${BUCKET_NAME}/${STATE_KEY}?versionId=${SOURCE}" \
        --key ${STATE_KEY} \
        --region ${REGION}
fi

if [ $? -eq 0 ]; then
    print_info "State restored successfully!"
    print_info "Previous state backed up to: ${CURRENT_BACKUP}"
    echo ""
    print_info "Next steps:"
    echo "  1. Run: terraform init -reconfigure -backend-config=backend-config/${ENVIRONMENT}.hcl"
    echo "  2. Run: terraform plan to verify the state"
else
    print_error "Failed to restore state"
    exit 1
fi
