# Project Structure

This document describes the organization of the EKS infrastructure codebase.

## Root Directory

```
.
├── README.md                    # Project overview and quick start
├── LICENSE                      # MIT License
├── Makefile                     # Common operations and shortcuts
├── PROJECT-STRUCTURE.md         # This file
│
├── *.tf                         # Terraform configuration files
│   ├── main.tf                  # Main configuration and locals
│   ├── variables.tf             # Input variables and feature flags
│   ├── outputs.tf               # Output values
│   ├── versions.tf              # Provider versions and configuration
│   ├── backend.tf               # S3 backend with native locking
│   ├── vpc.tf                   # VPC and networking resources
│   ├── eks.tf                   # EKS cluster configuration
│   ├── irsa.tf                  # IAM Roles for Service Accounts
│   ├── security.tf              # Security groups and KMS
│   ├── helm-*.tf                # Helm chart deployments (see below)
│
├── backend-config/              # Backend configurations per environment
│   ├── README.md
│   ├── dev.hcl
│   ├── staging.hcl
│   └── prod.hcl
│
├── environments/                # Environment-specific variable files
│   ├── README.md
│   ├── dev.tfvars
│   ├── staging.tfvars
│   └── prod.tfvars
│
├── manifests/                   # Kubernetes manifests
│   ├── network-policies/        # Network policy definitions
│   ├── opa-policies/            # OPA Gatekeeper policies
│   └── sample-operator/         # Sample operator CRDs
│
├── sample-operator/             # Go-based Kubernetes operator
│   ├── README.md
│   ├── DEPLOYMENT-GUIDE.md
│   ├── Dockerfile
│   ├── Makefile
│   ├── main.go
│   ├── go.mod
│   ├── go.sum
│   ├── api/                     # CRD definitions
│   ├── controllers/             # Controller logic
│   └── config/                  # Kubernetes configs
│
├── scripts/                     # Utility scripts
│   ├── setup-backend-s3-native.sh
│   ├── setup-backend.sh
│   ├── backup-state.sh
│   └── restore-state.sh
│
└── docs/                        # Documentation
    ├── QUICK-START.md
    ├── GETTING-STARTED.md
    ├── DOCUMENTATION-INDEX.md
    ├── FEATURES-QUICK-REFERENCE.md
    ├── DEPLOYMENT-CHECKLIST.md
    ├── ADVANCED-FEATURES.md
    ├── ARCHITECTURE.md
    ├── BACKEND-ARCHITECTURE.md
    ├── BACKEND-SETUP.md
    ├── DEPLOYMENT.md
    ├── OPERATIONS.md
    ├── SECURITY.md
    ├── TROUBLESHOOTING.md
    └── S3-NATIVE-LOCKING.md
```

## Terraform Files

### Core Infrastructure

| File | Purpose |
|------|---------|
| `main.tf` | Main configuration, data sources, and local values |
| `variables.tf` | All input variables and feature flags |
| `outputs.tf` | Output values for cluster access and configuration |
| `versions.tf` | Terraform and provider version constraints |
| `backend.tf` | S3 backend configuration with native locking |
| `vpc.tf` | VPC, subnets, NAT gateways, and networking |
| `eks.tf` | EKS cluster, node groups, and add-ons |
| `irsa.tf` | IAM roles for service accounts (IRSA) |
| `security.tf` | Security groups, KMS keys, and policies |

### Helm Chart Deployments

| File | Components |
|------|------------|
| `helm-cilium.tf` | Cilium CNI with eBPF networking |
| `helm-istio.tf` | Istio service mesh (base, istiod, gateways, kiali) |
| `helm-opa-gatekeeper.tf` | OPA Gatekeeper policy engine |
| `helm-cluster-autoscaler.tf` | Cluster autoscaler |
| `helm-prometheus-stack.tf` | Prometheus, Grafana, AlertManager |
| `helm-logging-stack.tf` | Loki, Promtail, Fluent Bit |
| `helm-observability.tf` | Tempo distributed tracing |
| `helm-security.tf` | Falco, Trivy, External Secrets, Sealed Secrets |
| `helm-backup.tf` | Velero backup and restore |
| `helm-gitops.tf` | ArgoCD and Flux |
| `helm-ingress.tf` | AWS LB Controller, NGINX, cert-manager, external-dns |
| `helm-autoscaling.tf` | Karpenter and KEDA |
| `helm-cost-chaos.tf` | Kubecost and Chaos Mesh |
| `helm-policy.tf` | Kyverno policy engine |
| `helm-sample-operator.tf` | Sample operator deployment |

## Configuration Directories

### backend-config/

Contains HCL files for Terraform backend configuration per environment.

**Files:**
- `dev.hcl` - Development backend
- `staging.hcl` - Staging backend
- `prod.hcl` - Production backend
- `README.md` - Backend configuration guide

**Usage:**
```bash
terraform init -backend-config=backend-config/dev.hcl
```

### environments/

Contains `.tfvars` files with environment-specific variable values.

**Files:**
- `dev.tfvars` - Development environment (cost-optimized)
- `staging.tfvars` - Staging environment (production-like)
- `prod.tfvars` - Production environment (full features)
- `README.md` - Environment configuration guide

**Usage:**
```bash
terraform apply -var-file=environments/dev.tfvars
```

## Manifests Directory

### manifests/network-policies/

Kubernetes NetworkPolicy resources for network segmentation.

**Files:**
- `deny-all.yaml` - Default deny all traffic
- `allow-dns.yaml` - Allow DNS queries
- `allow-internal.yaml` - Allow internal cluster traffic

### manifests/opa-policies/

OPA Gatekeeper constraint templates and constraints.

**Files:**
- `constraint-template-*.yaml` - Policy templates
- `constraint-*.yaml` - Policy instances

**Policies:**
- Block NodePort services
- Require container resource limits
- Require specific labels

### manifests/sample-operator/

Sample operator CRD and example custom resources.

**Files:**
- `crd.yaml` - CustomResourceDefinition
- `example-cr.yaml` - Example custom resource

## Sample Operator

Go-based Kubernetes operator demonstrating best practices.

### Structure

```
sample-operator/
├── README.md              # Operator overview
├── DEPLOYMENT-GUIDE.md    # Deployment instructions
├── Dockerfile             # Container image
├── Makefile               # Build and deploy commands
├── main.go                # Entry point
├── go.mod                 # Go module definition
├── go.sum                 # Go dependencies
│
├── api/v1alpha1/          # API definitions
│   ├── groupversion_info.go
│   └── sampleresource_types.go
│
├── controllers/           # Controller logic
│   └── sampleresource_controller.go
│
└── config/                # Kubernetes configurations
    ├── manager/           # Operator deployment
    ├── rbac/              # RBAC resources
    └── samples/           # Example CRs
```

## Scripts Directory

Utility scripts for common operations.

| Script | Purpose |
|--------|---------|
| `setup-backend-s3-native.sh` | Create S3 backend with native locking |
| `setup-backend.sh` | Legacy backend setup (with DynamoDB) |
| `backup-state.sh` | Backup Terraform state |
| `restore-state.sh` | Restore Terraform state |

## Documentation Directory

### Quick Start Guides

- `QUICK-START.md` - 5-minute deployment guide
- `GETTING-STARTED.md` - Complete step-by-step guide
- `FEATURES-QUICK-REFERENCE.md` - Command reference

### Deployment

- `DEPLOYMENT-CHECKLIST.md` - Production deployment checklist
- `DEPLOYMENT.md` - Detailed deployment procedures
- `BACKEND-SETUP.md` - Backend configuration guide
- `S3-NATIVE-LOCKING.md` - S3 native locking details

### Features & Architecture

- `ADVANCED-FEATURES.md` - Comprehensive feature documentation
- `ARCHITECTURE.md` - System architecture overview
- `BACKEND-ARCHITECTURE.md` - Backend architecture details

### Operations

- `OPERATIONS.md` - Day-to-day operations guide
- `SECURITY.md` - Security best practices
- `TROUBLESHOOTING.md` - Common issues and solutions

### Index

- `DOCUMENTATION-INDEX.md` - Complete documentation index

## File Naming Conventions

### Terraform Files

- `*.tf` - Terraform configuration files
- `helm-*.tf` - Helm chart deployments (grouped by category)
- Core files use descriptive names: `vpc.tf`, `eks.tf`, `security.tf`

### Configuration Files

- `*.tfvars` - Terraform variable files
- `*.hcl` - Backend configuration files
- Environment-specific files use environment name: `dev.tfvars`, `prod.hcl`

### Documentation

- `*.md` - Markdown documentation
- ALL-CAPS for root-level docs: `README.md`, `LICENSE`
- Descriptive names for guides: `GETTING-STARTED.md`, `TROUBLESHOOTING.md`

## Module Organization

This project uses a flat structure with feature flags rather than nested modules:

**Advantages:**
- Simpler to understand and maintain
- Easy to enable/disable features
- Clear dependency relationships
- Single state file
- Faster plan/apply cycles

**Feature Control:**
All features are controlled via boolean variables in `variables.tf`:
```hcl
variable "enable_prometheus_stack" {
  description = "Enable Prometheus monitoring stack"
  type        = bool
  default     = true
}
```

## Adding New Features

To add a new feature:

1. Create `helm-<feature>.tf` for Helm deployments
2. Add feature flag variable in `variables.tf`
3. Add IRSA role in `irsa.tf` if needed
4. Add outputs in `outputs.tf`
5. Update documentation in `docs/ADVANCED-FEATURES.md`
6. Add example configuration in environment files

## Best Practices

### File Organization

- Keep related resources together in the same file
- Use descriptive file names
- Group Helm charts by category (monitoring, security, etc.)
- Separate IRSA roles into `irsa.tf`

### Configuration

- Use feature flags for optional components
- Provide sensible defaults
- Document all variables
- Use locals for computed values

### Documentation

- Keep README concise
- Detailed docs in `docs/` directory
- Include examples in documentation
- Maintain documentation index

## Production Readiness

This structure is production-ready with:

- ✅ Clear separation of concerns
- ✅ Environment-specific configurations
- ✅ Backend state management
- ✅ Comprehensive documentation
- ✅ Security best practices
- ✅ Modular feature flags
- ✅ Sample operator code
- ✅ Utility scripts

## Next Steps

- Review [GETTING-STARTED.md](docs/GETTING-STARTED.md) for deployment
- Check [ADVANCED-FEATURES.md](docs/ADVANCED-FEATURES.md) for features
- See [OPERATIONS.md](docs/OPERATIONS.md) for day-to-day operations
