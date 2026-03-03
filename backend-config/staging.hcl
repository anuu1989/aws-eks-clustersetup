# Staging Environment Backend Configuration
# Usage: terraform init -backend-config=backend-config/staging.hcl
# NOTE: Replace YOUR-AWS-ACCOUNT-ID with your actual AWS account ID
# Or run: ./scripts/setup-backend-s3-native.sh staging ap-southeast-2

bucket         = "eks-terraform-state-YOUR-AWS-ACCOUNT-ID-staging"
key            = "eks-cluster/staging/terraform.tfstate"
region         = "ap-southeast-2"
encrypt        = true
kms_key_id     = "alias/terraform-state-key-staging"

# S3 native locking (Terraform 1.9+) - No DynamoDB needed
use_lockfile   = true

# Workspace configuration
workspace_key_prefix = "workspaces"

# Security settings
acl = "private"

# Skip checks (set to true if needed)
skip_metadata_api_check     = false
skip_region_validation      = false
skip_credentials_validation = false
