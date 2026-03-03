# Makefile Guide

Complete guide to using the Makefile for EKS cluster management.

## Quick Start

```bash
# Show all available commands
make help

# Complete deployment workflow
make deploy-new ENV=dev REGION=ap-southeast-2
```

## Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `ENV` | `dev` | Environment (dev, staging, prod) |
| `REGION` | `ap-southeast-2` | AWS region |
| `AWS_ACCOUNT_ID` | Auto-detected | Your AWS account ID |
| `BUCKET_NAME` | Auto-generated | S3 bucket name with account ID |

## Command Categories

### 1. Backend Setup

#### `make update-backend-config`
Updates backend configuration files with your AWS Account ID.

```bash
make update-backend-config
```

**What it does:**
- Gets your AWS Account ID
- Replaces `YOUR-AWS-ACCOUNT-ID` in all `.hcl` files
- Creates backup files

#### `make setup-backend ENV=dev REGION=ap-southeast-2`
Creates S3 backend infrastructure.

```bash
make setup-backend ENV=dev REGION=ap-southeast-2
```

**What it creates:**
- S3 bucket with unique name
- KMS key for encryption
- Bucket versioning
- Lifecycle policies
- Security policies

#### `make setup-backend-all REGION=ap-southeast-2`
Sets up backends for all environments.

```bash
make setup-backend-all REGION=ap-southeast-2
```

**Creates backends for:**
- Development
- Staging
- Production

#### `make check-backend ENV=dev`
Checks backend resources status.

```bash
make check-backend ENV=dev
```

**Checks:**
- S3 bucket existence
- Bucket versioning
- KMS key status
- State file presence

#### `make list-state-versions ENV=dev`
Lists all state file versions.

```bash
make list-state-versions ENV=dev
```

### 2. Terraform Initialization

#### `make init`
Initialize Terraform without backend (local state).

```bash
make init
```

#### `make init-backend ENV=dev`
Initialize Terraform with backend.

```bash
make init-backend ENV=dev
```

#### `make init-migrate ENV=dev`
Migrate existing state to backend.

```bash
make init-migrate ENV=dev
```

#### `make reconfigure ENV=dev`
Reconfigure backend.

```bash
make reconfigure ENV=dev
```

### 3. Terraform Operations

#### `make validate`
Validate Terraform configuration.

```bash
make validate
```

**Checks:**
- Syntax errors
- Configuration validity
- Formatting

#### `make fmt`
Format Terraform files.

```bash
make fmt
```

#### `make plan ENV=dev`
Create Terraform plan.

```bash
make plan ENV=dev
```

**Output:** `tfplan` file

#### `make apply ENV=dev`
Apply Terraform configuration (with confirmation).

```bash
make apply ENV=dev
```

#### `make apply-auto ENV=dev`
Apply without confirmation.

```bash
make apply-auto ENV=dev
```

**⚠️ Use with caution!**

#### `make destroy ENV=dev`
Destroy infrastructure (with confirmation).

```bash
make destroy ENV=dev
```

#### `make destroy-auto ENV=dev`
Destroy without confirmation.

```bash
make destroy-auto ENV=dev
```

**⚠️ Use with extreme caution!**

#### `make clean`
Clean Terraform files.

```bash
make clean
```

**Removes:**
- `.terraform/` directory
- `.terraform.lock.hcl`
- `tfplan`
- `terraform.tfstate*`

### 4. State Management

#### `make backup-state ENV=dev`
Backup Terraform state.

```bash
make backup-state ENV=dev
```

#### `make restore-state ENV=dev SOURCE=version-id`
Restore Terraform state.

```bash
make restore-state ENV=dev SOURCE=<version-id>
```

#### `make show-state`
Show current state resources.

```bash
make show-state
```

#### `make pull-state`
Pull remote state to local file.

```bash
make pull-state
```

### 5. Kubernetes Operations

#### `make kubeconfig ENV=dev`
Update kubeconfig for cluster access.

```bash
make kubeconfig ENV=dev
```

#### `make cluster-info`
Show cluster information.

```bash
make cluster-info
```

**Shows:**
- Cluster info
- Nodes
- Namespaces
- System pods

#### `make get-outputs`
Show Terraform outputs.

```bash
make get-outputs
```

### 6. Component Verification

#### `make verify-cilium`
Verify Cilium installation.

```bash
make verify-cilium
```

#### `make verify-istio`
Verify Istio installation.

```bash
make verify-istio
```

#### `make verify-opa`
Verify OPA Gatekeeper installation.

```bash
make verify-opa
```

#### `make verify-all`
Verify all components.

```bash
make verify-all
```

**Checks:**
- Cilium
- Istio
- OPA Gatekeeper
- Prometheus
- ArgoCD

### 7. Policy Management

#### `make apply-policies`
Apply OPA policies.

```bash
make apply-policies
```

#### `make apply-network-policies`
Apply network policies.

```bash
make apply-network-policies
```

#### `make apply-sample-operator`
Apply sample operator.

```bash
make apply-sample-operator
```

### 8. Logs and Debugging

#### `make logs-cilium`
Show Cilium logs.

```bash
make logs-cilium
```

#### `make logs-istio`
Show Istio logs.

```bash
make logs-istio
```

#### `make logs-opa`
Show OPA Gatekeeper logs.

```bash
make logs-opa
```

#### `make test-connectivity`
Test cluster connectivity.

```bash
make test-connectivity
```

### 9. Dashboard Access

#### `make grafana`
Access Grafana dashboard.

```bash
make grafana
```

**Access:** http://localhost:3000  
**Credentials:** admin / changeme

#### `make argocd`
Access ArgoCD dashboard.

```bash
make argocd
```

**Access:** https://localhost:8080  
**Get password:**
```bash
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d
```

#### `make hubble-ui`
Access Hubble UI (Cilium).

```bash
make hubble-ui
```

**Access:** http://localhost:12000

#### `make kiali-ui`
Access Kiali dashboard (Istio).

```bash
make kiali-ui
```

**Access:** http://localhost:20001

#### `make kubecost`
Access Kubecost dashboard.

```bash
make kubecost
```

**Access:** http://localhost:9090

### 10. Utilities

#### `make cost-estimate ENV=dev`
Estimate infrastructure costs.

```bash
make cost-estimate ENV=dev
```

**Requires:** [infracost](https://www.infracost.io/docs/)

#### `make docs`
Generate Terraform documentation.

```bash
make docs
```

**Requires:** [terraform-docs](https://terraform-docs.io/)

#### `make security-scan`
Run security scan.

```bash
make security-scan
```

**Requires:** [tfsec](https://github.com/aquasecurity/tfsec)

#### `make upgrade-cluster ENV=dev`
Upgrade cluster version.

```bash
make upgrade-cluster ENV=dev
```

**⚠️ Update `cluster_version` in tfvars first!**

### 11. Complete Workflows

#### `make deploy-new ENV=dev REGION=ap-southeast-2`
Complete deployment workflow for new cluster.

```bash
make deploy-new ENV=dev REGION=ap-southeast-2
```

**Steps:**
1. Updates backend configuration
2. Sets up backend
3. Initializes Terraform
4. Creates plan
5. Prompts for apply

#### `make deploy-complete ENV=dev REGION=ap-southeast-2`
Deploy everything automatically.

```bash
make deploy-complete ENV=dev REGION=ap-southeast-2
```

**⚠️ Use with caution! Auto-approves apply.**

**Steps:**
1. Updates backend config
2. Sets up backend
3. Initializes Terraform
4. Applies configuration
5. Updates kubeconfig

#### `make destroy-complete ENV=dev`
Destroy everything.

```bash
make destroy-complete ENV=dev
```

**⚠️ Use with extreme caution! Requires typing 'yes'.**

## Common Workflows

### First-Time Deployment

```bash
# 1. Update backend configuration
make update-backend-config

# 2. Set up backend
make setup-backend ENV=dev REGION=ap-southeast-2

# 3. Initialize Terraform
make init-backend ENV=dev

# 4. Plan deployment
make plan ENV=dev

# 5. Apply configuration
make apply ENV=dev

# 6. Update kubeconfig
make kubeconfig ENV=dev

# 7. Verify components
make verify-all
```

### Daily Operations

```bash
# Check cluster status
make cluster-info

# View logs
make logs-cilium
make logs-istio

# Access dashboards
make grafana
make argocd
```

### Making Changes

```bash
# 1. Edit Terraform files or tfvars

# 2. Validate changes
make validate

# 3. Plan changes
make plan ENV=dev

# 4. Apply changes
make apply ENV=dev
```

### Troubleshooting

```bash
# Check backend status
make check-backend ENV=dev

# List state versions
make list-state-versions ENV=dev

# Test connectivity
make test-connectivity

# View component logs
make logs-cilium
make logs-istio
make logs-opa
```

### Backup and Restore

```bash
# Backup state
make backup-state ENV=dev

# List available versions
make list-state-versions ENV=dev

# Restore from version
make restore-state ENV=dev SOURCE=<version-id>
```

### Multi-Environment Management

```bash
# Set up all environments
make setup-backend-all REGION=ap-southeast-2

# Deploy to dev
make init-backend ENV=dev
make apply ENV=dev

# Deploy to staging
make init-backend ENV=staging
make apply ENV=staging

# Deploy to prod
make init-backend ENV=prod
make apply ENV=prod
```

## Tips and Best Practices

### 1. Always Use Environment Variable

```bash
# Good
make plan ENV=dev

# Bad (uses default 'dev')
make plan
```

### 2. Check Before Applying

```bash
# Always plan first
make plan ENV=prod

# Review the plan carefully
# Then apply
make apply ENV=prod
```

### 3. Backup Before Major Changes

```bash
make backup-state ENV=prod
make apply ENV=prod
```

### 4. Use Auto-Approve Carefully

```bash
# Only for dev/testing
make apply-auto ENV=dev

# Never for production
# make apply-auto ENV=prod  # DON'T DO THIS
```

### 5. Verify After Deployment

```bash
make apply ENV=dev
make verify-all
make cluster-info
```

### 6. Regular Backups

```bash
# Daily backup
make backup-state ENV=prod

# Or use cron
0 2 * * * cd /path/to/project && make backup-state ENV=prod
```

## Troubleshooting

### Backend Not Found

```bash
# Check backend status
make check-backend ENV=dev

# If missing, create it
make setup-backend ENV=dev REGION=ap-southeast-2
```

### State Lock Issues

```bash
# Check for locks in S3
aws s3 ls s3://eks-terraform-state-123456789012-dev/eks-cluster/dev/

# Force unlock (use with caution)
terraform force-unlock <lock-id>
```

### Kubeconfig Issues

```bash
# Update kubeconfig
make kubeconfig ENV=dev

# Verify
kubectl cluster-info
```

### Component Not Running

```bash
# Check all components
make verify-all

# Check specific component
make verify-cilium
make verify-istio

# View logs
make logs-cilium
make logs-istio
```

## Environment-Specific Examples

### Development

```bash
make deploy-new ENV=dev REGION=ap-southeast-2
make verify-all
make grafana
```

### Staging

```bash
make init-backend ENV=staging
make plan ENV=staging
make apply ENV=staging
make kubeconfig ENV=staging
```

### Production

```bash
# Always plan first
make plan ENV=prod

# Review carefully
# Then apply with confirmation
make apply ENV=prod

# Verify
make verify-all
make cluster-info

# Backup
make backup-state ENV=prod
```

## Additional Resources

- **Makefile:** See `Makefile` for all targets
- **Backend Setup:** [BACKEND-SETUP-QUICK.md](BACKEND-SETUP-QUICK.md)
- **Quick Reference:** [QUICK-REFERENCE.md](QUICK-REFERENCE.md)
- **Full Documentation:** [docs/DOCUMENTATION-INDEX.md](docs/DOCUMENTATION-INDEX.md)

## Summary

The Makefile provides a convenient interface for all common operations:

- ✅ Backend setup and management
- ✅ Terraform operations
- ✅ State management
- ✅ Kubernetes operations
- ✅ Component verification
- ✅ Dashboard access
- ✅ Complete workflows

**Quick Start:**
```bash
make help
make deploy-new ENV=dev REGION=ap-southeast-2
```
