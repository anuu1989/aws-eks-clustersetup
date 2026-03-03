#!/bin/bash
# Script to update backend configuration files with your AWS Account ID
# Usage: ./scripts/update-backend-config.sh

set -e

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

echo -e "${GREEN}Updating backend configuration files with AWS Account ID...${NC}"
echo ""

# Check if AWS CLI is installed
if ! command -v aws &> /dev/null; then
    echo -e "${RED}ERROR: AWS CLI is not installed. Please install it first.${NC}"
    exit 1
fi

# Get AWS Account ID
echo -e "${GREEN}Getting AWS Account ID...${NC}"
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text 2>/dev/null)

if [ -z "$ACCOUNT_ID" ]; then
    echo -e "${RED}ERROR: Failed to get AWS Account ID. Please check your AWS credentials.${NC}"
    echo "Run: aws configure"
    exit 1
fi

echo -e "${GREEN}AWS Account ID: ${ACCOUNT_ID}${NC}"
echo ""

# Update dev.hcl
echo -e "${GREEN}Updating backend-config/dev.hcl...${NC}"
sed -i.bak "s/YOUR-AWS-ACCOUNT-ID/${ACCOUNT_ID}/g" backend-config/dev.hcl
echo "  Bucket: eks-terraform-state-${ACCOUNT_ID}-dev"

# Update staging.hcl
echo -e "${GREEN}Updating backend-config/staging.hcl...${NC}"
sed -i.bak "s/YOUR-AWS-ACCOUNT-ID/${ACCOUNT_ID}/g" backend-config/staging.hcl
echo "  Bucket: eks-terraform-state-${ACCOUNT_ID}-staging"

# Update prod.hcl
echo -e "${GREEN}Updating backend-config/prod.hcl...${NC}"
sed -i.bak "s/YOUR-AWS-ACCOUNT-ID/${ACCOUNT_ID}/g" backend-config/prod.hcl
echo "  Bucket: eks-terraform-state-${ACCOUNT_ID}-prod"

echo ""
echo -e "${GREEN}✓ Backend configuration files updated successfully!${NC}"
echo ""
echo -e "${YELLOW}Backup files created:${NC}"
echo "  - backend-config/dev.hcl.bak"
echo "  - backend-config/staging.hcl.bak"
echo "  - backend-config/prod.hcl.bak"
echo ""
echo -e "${GREEN}Next steps:${NC}"
echo "  1. Create the S3 backend: ./scripts/setup-backend-s3-native.sh dev ap-southeast-2"
echo "  2. Initialize Terraform: terraform init -backend-config=backend-config/dev.hcl"
echo ""
