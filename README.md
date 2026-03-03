# AWS EKS Cluster with Advanced Features

Production-ready Infrastructure as Code for deploying a secure, feature-rich Amazon EKS cluster with 20+ enterprise capabilities.

---

## 🚀 Quick Start

Choose your path:

- **Fast Track (5 min):** [QUICK-START.md](docs/QUICK-START.md) - Deploy now
- **Complete Guide (1 hour):** [GETTING-STARTED.md](docs/GETTING-STARTED.md) - Step-by-step walkthrough
- **Explore Features:** [ADVANCED-FEATURES.md](docs/ADVANCED-FEATURES.md) - Understand capabilities

---

## Features

### Core Infrastructure
- **EKS Cluster** with managed node groups and autoscaling
- **Cilium CNI** for advanced networking and security
- **AWS EBS CSI Driver** for persistent storage
- **Istio Service Mesh** for traffic management and observability
- **IRSA** (IAM Roles for Service Accounts) for secure AWS access
- **Network Policies** and security controls

### Monitoring & Observability
- **Prometheus Stack** - Metrics collection with Grafana dashboards
- **Loki Stack** - Log aggregation and querying
- **Fluent Bit** - CloudWatch Logs integration
- **Tempo** - Distributed tracing (Jaeger, OpenTelemetry)
- Pre-configured dashboards for Kubernetes, Istio, and Cilium

### Security
- **Falco** - Runtime security monitoring with eBPF
- **Trivy Operator** - Automated vulnerability scanning
- **OPA Gatekeeper** - Policy enforcement and admission control
- **Kyverno** - Kubernetes-native policy management
- **External Secrets Operator** - AWS Secrets Manager integration
- **Sealed Secrets** - Encrypted secrets in Git

### Backup & Disaster Recovery
- **Velero** - Automated backups to S3 with volume snapshots
- Daily backup schedules with 30-day retention
- Point-in-time recovery capabilities

### GitOps
- **ArgoCD** - Declarative GitOps continuous delivery
- **Flux** - Alternative GitOps toolkit (optional)
- Application sets and multi-cluster support

### Ingress & Networking
- **AWS Load Balancer Controller** - ALB/NLB provisioning
- **NGINX Ingress Controller** - High-performance ingress
- **cert-manager** - Automatic TLS certificate management
- **external-dns** - Automatic DNS record management

### Autoscaling
- **Cluster Autoscaler** - Node group scaling
- **Karpenter** - Advanced node provisioning with Spot support
- **KEDA** - Event-driven autoscaling (SQS, Kafka, etc.)

### Cost Management
- **Kubecost** - Real-time cost monitoring and optimization
- AWS Cost Explorer integration
- Cost allocation by namespace, pod, and label

### Chaos Engineering
- **Chaos Mesh** - Chaos experiments and resilience testing
- Pod, network, stress, and time chaos
- Web UI for experiment management

### Sample Operator
- Custom Kubernetes operator written in Go
- Demonstrates CRDs, controllers, and RBAC
- Production-ready deployment patterns

## Prerequisites

- AWS CLI configured with appropriate credentials
- Terraform >= 1.9.0 ⚠️ **[Upgrade Guide](TERRAFORM-UPGRADE-GUIDE.md)** if you have older version
- kubectl >= 1.28
- helm >= 3.12
- istioctl >= 1.20

**Note:** Terraform 1.9.0+ is required for S3 native locking (no DynamoDB needed).

## Quick Deploy

### Fast Deploy (3 commands)

```bash
# 1. Create terraform.tfvars with your configuration
# 2. Initialize
terraform init

# 3. Deploy (takes ~30 minutes)
terraform apply -auto-approve

# Configure kubectl
aws eks update-kubeconfig --region ap-southeast-2 --name my-eks-cluster
```

### Documentation Quick Links

| Document | Purpose | When to Use |
|----------|---------|-------------|
| **[GETTING-STARTED.md](GETTING-STARTED.md)** | Complete setup guide | First time deployment |
| **[QUICK-START.md](QUICK-START.md)** | 5-minute quick deploy | Fast deployment |
| **[BACKEND-SETUP-QUICK.md](BACKEND-SETUP-QUICK.md)** | Backend setup guide | Before first deployment |
| **[MAKEFILE-GUIDE.md](MAKEFILE-GUIDE.md)** | Makefile commands | Using make commands |
| **[docs/DEPLOYMENT-FLOW.md](docs/DEPLOYMENT-FLOW.md)** | Deployment flow & interlinking | Understand how it works |
| **[DOCUMENTATION-INDEX.md](DOCUMENTATION-INDEX.md)** | All documentation | Find specific docs |
| **[FEATURES-QUICK-REFERENCE.md](FEATURES-QUICK-REFERENCE.md)** | Command reference | Daily operations |
| **[docs/ADVANCED-FEATURES.md](docs/ADVANCED-FEATURES.md)** | Feature details | Deep dive |
| **[DEPLOYMENT-CHECKLIST.md](DEPLOYMENT-CHECKLIST.md)** | Production checklist | Production deploy |
| **[docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)** | Fix issues | When problems occur |

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                         VPC (10.0.0.0/16)                   │
│  ┌──────────────────┐  ┌──────────────────┐                │
│  │  Public Subnet   │  │  Public Subnet   │                │
│  │   10.0.1.0/24    │  │   10.0.2.0/24    │                │
│  │   (NAT Gateway)  │  │   (NAT Gateway)  │                │
│  └──────────────────┘  └──────────────────┘                │
│  ┌──────────────────┐  ┌──────────────────┐                │
│  │ Private Subnet   │  │ Private Subnet   │                │
│  │  10.0.10.0/24    │  │  10.0.11.0/24    │                │
│  │  (EKS Nodes)     │  │  (EKS Nodes)     │                │
│  └──────────────────┘  └──────────────────┘                │
│           │                      │                          │
│           └──────────┬───────────┘                          │
│                      │                                      │
│              ┌───────▼────────┐                             │
│              │  EKS Cluster   │                             │
│              │   + Cilium     │                             │
│              │   + Istio      │                             │
│              │   + OPA        │                             │
│              └────────────────┘                             │
└─────────────────────────────────────────────────────────────┘
```

## Directory Structure

```
.
├── main.tf                          # Main Terraform configuration
├── variables.tf                     # Input variables (all feature flags)
├── outputs.tf                       # Output values
├── versions.tf                      # Provider versions (Terraform 1.9+)
├── backend.tf                       # S3 backend with native locking
├── vpc.tf                           # VPC and networking
├── eks.tf                           # EKS cluster configuration
├── irsa.tf                          # IAM roles for service accounts
├── security.tf                      # Security groups and policies
├── helm-cilium.tf                   # Cilium CNI
├── helm-istio.tf                    # Istio service mesh
├── helm-opa-gatekeeper.tf           # OPA Gatekeeper policies
├── helm-cluster-autoscaler.tf       # Cluster autoscaler
├── helm-prometheus-stack.tf         # Prometheus, Grafana, AlertManager
├── helm-logging-stack.tf            # Loki, Promtail, Fluent Bit
├── helm-observability.tf            # Tempo distributed tracing
├── helm-security.tf                 # Falco, Trivy, External Secrets
├── helm-backup.tf                   # Velero backup solution
├── helm-gitops.tf                   # ArgoCD, Flux
├── helm-ingress.tf                  # AWS LB Controller, NGINX, cert-manager
├── helm-autoscaling.tf              # Karpenter, KEDA
├── helm-cost-chaos.tf               # Kubecost, Chaos Mesh
├── helm-policy.tf                   # Kyverno policies
├── helm-sample-operator.tf          # Sample operator deployment
├── backend-config/                  # Backend configurations
│   ├── dev.hcl
│   ├── staging.hcl
│   └── prod.hcl
├── environments/                    # Environment-specific configs
│   ├── dev.tfvars
│   ├── staging.tfvars
│   └── prod.tfvars
├── manifests/                       # Kubernetes manifests
│   ├── network-policies/
│   ├── opa-policies/
│   └── sample-operator/
├── sample-operator/                 # Go-based Kubernetes operator
│   ├── main.go
│   ├── api/
│   ├── controllers/
│   ├── config/
│   ├── Dockerfile
│   ├── Makefile
│   ├── README.md
│   └── DEPLOYMENT-GUIDE.md
├── scripts/                         # Utility scripts
│   ├── setup-backend-s3-native.sh
│   ├── backup-state.sh
│   └── restore-state.sh
└── docs/                            # Documentation
    ├── ADVANCED-FEATURES.md         # Comprehensive feature guide
    ├── BACKEND-SETUP.md
    ├── DEPLOYMENT.md
    ├── SECURITY.md
    ├── TROUBLESHOOTING.md
    └── OPERATIONS.md
```

## Configuration

### Feature Flags

All advanced features can be enabled/disabled via variables in `terraform.tfvars`:

```hcl
# Core Configuration
cluster_name    = "my-eks-cluster"
cluster_version = "1.28"
region          = "ap-southeast-2"
vpc_cidr        = "10.0.0.0/16"

# Node Groups
node_groups = {
  general = {
    desired_size   = 3
    min_size       = 2
    max_size       = 10
    instance_types = ["t3.large"]
  }
}

# Monitoring & Observability
enable_prometheus_stack = true
enable_loki_stack       = true
enable_fluent_bit       = true
enable_tempo            = true

# Security
enable_falco            = true
enable_trivy_operator   = true
enable_external_secrets = true
enable_sealed_secrets   = true

# Backup & DR
enable_velero           = true
velero_backup_schedule  = "0 2 * * *"  # Daily at 2 AM

# GitOps
enable_argocd           = true
enable_flux             = false

# Ingress & Networking
enable_aws_load_balancer_controller = true
enable_nginx_ingress                = true
enable_cert_manager                 = true
enable_external_dns                 = true
external_dns_domain_filters         = ["example.com"]

# Autoscaling
enable_karpenter        = true
enable_keda             = true

# Cost & Chaos
enable_kubecost         = true
enable_chaos_mesh       = false  # Disabled by default

# Policy
enable_kyverno          = true
```

See [docs/ADVANCED-FEATURES.md](docs/ADVANCED-FEATURES.md) for detailed configuration options.

## Components

### 1. Cilium CNI
- eBPF-based networking
- Network policies enforcement
- Hubble for observability
- Cluster mesh support

### 2. AWS EBS CSI Driver
- Dynamic volume provisioning
- Volume snapshots
- Volume resizing
- Encryption at rest

### 3. Istio Service Mesh
- Traffic management
- Security (mTLS)
- Observability
- Gateway configuration

### 4. OPA Gatekeeper
- Policy enforcement
- Admission control
- Constraint templates
- Audit capabilities

### 5. IRSA (IAM Roles for Service Accounts)
- Fine-grained AWS permissions
- No static credentials
- Automatic token rotation
- Audit trail

## Security Features

- Private EKS endpoint option
- Encrypted secrets with KMS
- Network policies with Cilium
- Pod security standards
- RBAC configurations
- Security group rules
- VPC flow logs
- CloudTrail integration

## Monitoring & Logging

- CloudWatch Container Insights
- Prometheus metrics
- Istio telemetry
- Cilium Hubble UI
- EKS control plane logs

## Sample Operator

Includes a sample Kubernetes operator that demonstrates:
- Custom Resource Definitions (CRDs)
- Controller pattern
- RBAC setup
- Service account configuration
- Deployment best practices

## Post-Deployment Steps

1. **Verify Cilium Installation**
   ```bash
   cilium status --wait
   kubectl get pods -n kube-system -l k8s-app=cilium
   ```

2. **Check Istio**
   ```bash
   kubectl get pods -n istio-system
   istioctl verify-install
   ```

3. **Validate OPA Gatekeeper**
   ```bash
   kubectl get constrainttemplates
   kubectl get constraints
   ```

4. **Access Monitoring Dashboards**
   ```bash
   # Grafana
   kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80
   # Default: admin / changeme
   
   # ArgoCD
   kubectl port-forward -n argocd svc/argocd-server 8080:443
   
   # Kubecost
   kubectl port-forward -n kubecost svc/kubecost-cost-analyzer 9090:9090
   ```

5. **Test Sample Operator**
   ```bash
   kubectl apply -f manifests/sample-operator/example-cr.yaml
   kubectl get sampleresources
   ```

6. **Verify Backups**
   ```bash
   velero backup get
   velero schedule get
   ```

For detailed feature usage, see [docs/ADVANCED-FEATURES.md](docs/ADVANCED-FEATURES.md)

## Cleanup

```bash
terraform destroy -var-file="environments/dev.tfvars"
```

## Cost Optimization

- Use Spot instances with Karpenter for non-critical workloads
- Enable Cluster Autoscaler or Karpenter for dynamic scaling
- Right-size node groups based on Kubecost recommendations
- Use KEDA for scale-to-zero capabilities
- Implement pod disruption budgets
- Monitor costs with Kubecost dashboards
- Set up budget alerts in AWS Cost Explorer

**Estimated Monthly Costs** (all features enabled):
- Compute: $500-1000 (5-10 t3.large nodes)
- Storage: $50-100 (EBS volumes)
- Data Transfer: $50-200
- S3: $10-50 (backups, traces, logs)
- **Total**: ~$610-1350/month

See [docs/ADVANCED-FEATURES.md](docs/ADVANCED-FEATURES.md) for detailed cost breakdown.

## Support & Troubleshooting

See [TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) for common issues and solutions.

## License

MIT License - See LICENSE file for details
