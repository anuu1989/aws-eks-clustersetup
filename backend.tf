# Terraform Backend Configuration
# This file is used to configure the S3 backend after initial setup
# 
# To use this backend:
# 1. Run scripts/setup-backend.sh to create S3 bucket and DynamoDB table
# 2. Uncomment the backend block in versions.tf
# 3. Run: terraform init -migrate-state

# Backend configuration can also be provided via backend config file
# Usage: terraform init -backend-config=backend-config/dev.hcl
