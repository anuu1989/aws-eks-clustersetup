# Deployment Flow and Component Interlinking

This document explains how the EKS infrastructure deployment works, the order of component deployment, and how all components are interconnected.

## Table of Contents

1. [Deployment Overview](#deployment-overview)
2. [Deployment Phases](#deployment-phases)
3. [Component Dependencies](#component-dependencies)
4. [Deployment Order](#deployment-order)
5. [Component Interlinking](#component-interlinking)
6. [Data Flow](#data-flow)
7. [Network Architecture](#network-architecture)
8. [Security Integration](#security-integration)
9. [Monitoring Integration](#monitoring-integration)
10. [Troubleshooting Deployment](#troubleshooting-deployment)

---

## Deployment Overview

The deployment follows a carefully orchestrated sequence to ensure dependencies are met and components integrate correctly.

### High-Level Flow

```
Terraform Init → VPC Creation → EKS Cluster → Wait Period → 
CNI (Cilium) → Service Mesh (Istio) → Add-ons & Features
```

### Deployment Time

- **VPC & Networking:** 2-3 minutes
- **EKS Cluster:** 15-20 minutes
- **Node Groups:** 5-7 minutes
- **Helm Releases:** 5-10 minutes
- **Total:** ~30-45 minutes

---

## Deployment Phases

### Phase 1: Foundation (0-5 minutes)

**Components:**
- Terraform state backend (S3 + KMS)
- AWS provider initialization
- Data sources (caller identity, availability zones)

**Purpose:** Establish infrastructure foundation and state management

**Key Files:**
- `versions.tf` - Provider configuration
- `backend.tf` - State backend
- `main.tf` - Data sources

---

### Phase 2: Networking (2-5 minutes)

**Components:**
- VPC with public/private subnets
- NAT Gateways (1 or 3 depending on config)
- Internet Gateway
- Route tables
- VPC Endpoints (S3, ECR, EC2, STS, CloudWatch Logs)
- Security groups for VPC endpoints

**Purpose:** Create isolated network environment for EKS cluster

**Key Files:**
- `vpc.tf` - VPC and networking resources

**Dependencies:**
- None (first infrastructure component)

**Outputs:**
- VPC ID
- Subnet IDs (public/private)
- NAT Gateway IDs
- Security group IDs


---

### Phase 3: Security Foundation (1-2 minutes)

**Components:**
- KMS key for EKS secrets encryption
- Security groups for nodes and cluster
- IAM roles and policies foundation

**Purpose:** Establish security controls before cluster creation

**Key Files:**
- `security.tf` - KMS keys and security groups

**Dependencies:**
- VPC (for security groups)

**Outputs:**
- KMS key ARN
- Security group IDs

---

### Phase 4: EKS Cluster Creation (15-20 minutes)

**Components:**
- EKS control plane
- OIDC provider for IRSA
- Cluster security groups
- CloudWatch log groups
- Cluster add-ons (CoreDNS, kube-proxy, EBS CSI driver)

**Purpose:** Create Kubernetes control plane

**Key Files:**
- `eks.tf` - EKS cluster and node groups

**Dependencies:**
- VPC and subnets
- KMS key
- Security groups

**Outputs:**
- Cluster endpoint
- Cluster certificate authority
- OIDC provider ARN
- Cluster security group ID


---

### Phase 5: Node Groups (5-7 minutes)

**Components:**
- Managed node groups (on-demand/spot)
- Launch templates
- Auto-scaling groups
- Node IAM roles
- Node security groups

**Purpose:** Create worker nodes for running workloads

**Key Files:**
- `eks.tf` - Node group configuration

**Dependencies:**
- EKS cluster
- Private subnets
- Security groups

**Outputs:**
- Node group IDs
- Node security group ID

---

### Phase 6: Wait Period (30 seconds)

**Component:**
- `time_sleep.wait_for_cluster` resource

**Purpose:** Ensure cluster is fully ready before deploying Helm charts

**Why Needed:**
- Cluster API server needs time to stabilize
- Node groups need to register
- CoreDNS needs to be running

**Key Files:**
- `eks.tf` - Wait resource

---

### Phase 7: IRSA Roles (1-2 minutes)

**Components:**
- IAM roles for service accounts
- Trust policies with OIDC provider
- IAM policies for AWS service access

**Purpose:** Enable pods to access AWS services securely

**Key Files:**
- `irsa.tf` - All IRSA roles

**Roles Created:**
- EBS CSI Driver
- Cluster Autoscaler
- AWS Load Balancer Controller
- cert-manager
- external-dns
- Sample Operator
- Velero (backup)
- And more...

**Dependencies:**
- EKS cluster (for OIDC provider)


---

### Phase 8: CNI - Cilium (2-3 minutes)

**Component:**
- Cilium CNI with eBPF

**Purpose:** Replace AWS VPC CNI with advanced networking

**Key Files:**
- `helm-cilium.tf`

**Features Enabled:**
- ENI mode for AWS integration
- Hubble for observability
- Network policies
- Bandwidth manager
- Host firewall
- Kube-proxy replacement

**Dependencies:**
- `time_sleep.wait_for_cluster`

**Why First:**
- CNI must be deployed before other pods can communicate
- Required for pod networking
- Foundation for network policies

---

### Phase 9: Service Mesh - Istio (3-4 minutes)

**Components:**
- Istio Base (CRDs)
- Istiod (control plane)
- Ingress Gateway
- Egress Gateway
- Kiali (visualization)

**Purpose:** Service mesh for traffic management and security

**Key Files:**
- `helm-istio.tf`

**Features:**
- mTLS between services
- Traffic management
- Observability
- Circuit breaking
- Retry logic

**Dependencies:**
- Cilium (networking must be ready)

**Deployment Order:**
1. `istio-base` (CRDs)
2. `istiod` (control plane) - depends on base
3. `istio-ingress` - depends on istiod
4. `istio-egress` - depends on istiod
5. `kiali` - depends on istiod


---

### Phase 10: Core Add-ons (Parallel, 2-3 minutes)

These components deploy in parallel after the wait period:

**A. Cluster Autoscaler**
- File: `helm-cluster-autoscaler.tf`
- Purpose: Auto-scale node groups
- Depends on: `time_sleep.wait_for_cluster`

**B. OPA Gatekeeper**
- File: `helm-opa-gatekeeper.tf`
- Purpose: Policy enforcement
- Depends on: `time_sleep.wait_for_cluster`

**C. AWS Load Balancer Controller**
- File: `helm-ingress.tf`
- Purpose: Provision ALB/NLB
- Depends on: `time_sleep.wait_for_cluster`

---

### Phase 11: Monitoring Stack (3-4 minutes)

**Components:**
- Prometheus (metrics collection)
- Grafana (visualization)
- AlertManager (alerting)

**Purpose:** Metrics and monitoring foundation

**Key Files:**
- `helm-prometheus-stack.tf`

**Dependencies:**
- `time_sleep.wait_for_cluster`

**Integration Points:**
- Scrapes metrics from Cilium
- Scrapes metrics from Istio
- Provides datasource for Grafana
- Receives alerts from various components

---

### Phase 12: Logging Stack (2-3 minutes)

**Components:**
- Loki (log aggregation)
- Promtail (log collection)
- Fluent Bit (CloudWatch integration)

**Purpose:** Centralized logging

**Key Files:**
- `helm-logging-stack.tf`

**Dependencies:**
- `time_sleep.wait_for_cluster`

**Integration:**
- Collects logs from all pods
- Sends to Loki for querying
- Forwards to CloudWatch (optional)
- Grafana datasource for log visualization


---

### Phase 13: Observability (2-3 minutes)

**Component:**
- Tempo (distributed tracing)

**Purpose:** Trace requests across services

**Key Files:**
- `helm-observability.tf`

**Dependencies:**
- `time_sleep.wait_for_cluster`
- `helm_release.prometheus_stack` (for metrics)

**Integration:**
- Receives traces from Istio
- Stores traces for querying
- Grafana datasource for trace visualization

---

### Phase 14: Security Tools (3-4 minutes)

**Components:**
- Falco (runtime security)
- Trivy Operator (vulnerability scanning)
- External Secrets Operator (AWS Secrets Manager)
- Sealed Secrets (encrypted secrets in Git)

**Purpose:** Enhanced security monitoring and secrets management

**Key Files:**
- `helm-security.tf`

**Dependencies:**
- `time_sleep.wait_for_cluster`

**Integration:**
- Falco monitors system calls via eBPF
- Trivy scans images and generates reports
- External Secrets syncs from AWS Secrets Manager
- Sealed Secrets enables GitOps for secrets

---

### Phase 15: Backup Solution (2-3 minutes)

**Component:**
- Velero (backup and restore)

**Purpose:** Disaster recovery

**Key Files:**
- `helm-backup.tf`

**Dependencies:**
- `time_sleep.wait_for_cluster`
- S3 bucket (created in same file)

**Features:**
- Automated daily backups
- Volume snapshots
- 30-day retention
- Cross-region backup support


---

### Phase 16: GitOps (2-3 minutes)

**Components:**
- ArgoCD (continuous delivery)
- Flux (alternative, optional)

**Purpose:** GitOps-based application deployment

**Key Files:**
- `helm-gitops.tf`

**Dependencies:**
- `time_sleep.wait_for_cluster`

**Features:**
- Declarative application management
- Git as source of truth
- Automated sync
- Multi-cluster support

---

### Phase 17: Ingress & Networking (2-3 minutes)

**Components:**
- NGINX Ingress Controller
- cert-manager (TLS certificates)
- external-dns (DNS management)

**Purpose:** External access and TLS management

**Key Files:**
- `helm-ingress.tf`

**Dependencies:**
- `time_sleep.wait_for_cluster`

**Integration:**
- NGINX handles HTTP/HTTPS traffic
- cert-manager provisions TLS certificates
- external-dns creates DNS records
- Works alongside Istio ingress gateway

---

### Phase 18: Autoscaling (2-3 minutes)

**Components:**
- Karpenter (advanced node provisioning)
- KEDA (event-driven autoscaling)

**Purpose:** Advanced autoscaling capabilities

**Key Files:**
- `helm-autoscaling.tf`

**Dependencies:**
- `time_sleep.wait_for_cluster`

**Features:**
- Karpenter: Fast node provisioning, spot instances
- KEDA: Scale based on events (SQS, Kafka, etc.)


---

### Phase 19: Cost & Policy (2-3 minutes)

**Components:**
- Kubecost (cost monitoring)
- Kyverno (policy engine)
- Chaos Mesh (optional)

**Purpose:** Cost optimization and policy enforcement

**Key Files:**
- `helm-cost-chaos.tf`
- `helm-policy.tf`

**Dependencies:**
- `time_sleep.wait_for_cluster`

**Features:**
- Kubecost: Real-time cost visibility
- Kyverno: Kubernetes-native policies
- Chaos Mesh: Resilience testing

---

### Phase 20: Sample Operator (1-2 minutes)

**Component:**
- Custom Kubernetes operator

**Purpose:** Demonstrate operator pattern

**Key Files:**
- `helm-sample-operator.tf`

**Dependencies:**
- Istio (for sidecar injection)

**Features:**
- Custom Resource Definitions
- Controller logic
- RBAC configuration
- AWS integration via IRSA

---

## Component Dependencies

### Dependency Graph

```
VPC
 ├─> Security Groups
 ├─> KMS Key
 └─> EKS Cluster
      ├─> OIDC Provider
      ├─> Node Groups
      ├─> time_sleep (30s wait)
      │    ├─> Cilium CNI ⭐ (MUST BE FIRST)
      │    │    └─> Istio Service Mesh ⭐ (MUST BE SECOND)
      │    │         ├─> Sample Operator
      │    │         └─> Monitoring (Prometheus/Grafana)
      │    │
      │    ├─> Cluster Autoscaler
      │    ├─> OPA Gatekeeper
      │    ├─> AWS LB Controller
      │    ├─> Prometheus Stack
      │    │    ├─> ServiceMonitors (Cilium, Istio)
      │    │    └─> Tempo (observability)
      │    │
      │    ├─> Loki Stack (logging)
      │    ├─> Fluent Bit
      │    ├─> Falco (security)
      │    ├─> Trivy Operator
      │    ├─> External Secrets
      │    ├─> Sealed Secrets
      │    ├─> Velero (backup)
      │    ├─> ArgoCD (GitOps)
      │    ├─> NGINX Ingress
      │    ├─> cert-manager
      │    ├─> external-dns
      │    ├─> Karpenter
      │    ├─> KEDA
      │    ├─> Kubecost
      │    └─> Kyverno
      │
      └─> IRSA Roles (parallel with Helm releases)
           ├─> EBS CSI Driver
           ├─> Cluster Autoscaler
           ├─> AWS LB Controller
           ├─> cert-manager
           ├─> external-dns
           ├─> Velero
           └─> Sample Operator
```


---

## Deployment Order

### Critical Order Requirements

1. **VPC MUST be first** - Everything else depends on networking
2. **EKS Cluster MUST wait for VPC** - Needs subnets and security groups
3. **30-second wait MUST happen** - Cluster needs to stabilize
4. **Cilium MUST be first Helm chart** - Provides pod networking
5. **Istio MUST wait for Cilium** - Needs working network
6. **Everything else can be parallel** - After Cilium and Istio

### Parallel Deployment Groups

After Cilium and Istio, these can deploy in parallel:

**Group A: Core Infrastructure**
- Cluster Autoscaler
- OPA Gatekeeper
- AWS Load Balancer Controller

**Group B: Monitoring**
- Prometheus Stack
- Loki Stack
- Fluent Bit
- Tempo

**Group C: Security**
- Falco
- Trivy Operator
- External Secrets
- Sealed Secrets

**Group D: Operations**
- Velero
- ArgoCD
- Kubecost
- Kyverno

**Group E: Networking**
- NGINX Ingress
- cert-manager
- external-dns

**Group F: Autoscaling**
- Karpenter
- KEDA

**Group G: Applications**
- Sample Operator

---

## Component Interlinking

### How Components Work Together

#### 1. Networking Layer

```
Cilium CNI
 ├─> Provides pod networking
 ├─> Enforces network policies
 ├─> Exposes metrics to Prometheus
 └─> Provides Hubble UI for observability

Istio Service Mesh
 ├─> Uses Cilium for pod networking
 ├─> Adds mTLS between services
 ├─> Sends traces to Tempo
 ├─> Exposes metrics to Prometheus
 └─> Provides Kiali for visualization
```


#### 2. Monitoring & Observability

```
Prometheus
 ├─> Scrapes metrics from:
 │    ├─> Cilium
 │    ├─> Istio
 │    ├─> Node Exporter
 │    ├─> Kube State Metrics
 │    └─> Application pods
 ├─> Stores metrics
 └─> Provides datasource to Grafana

Grafana
 ├─> Queries Prometheus (metrics)
 ├─> Queries Loki (logs)
 ├─> Queries Tempo (traces)
 └─> Displays unified dashboards

Loki
 ├─> Receives logs from Promtail
 ├─> Receives logs from Fluent Bit
 ├─> Stores logs
 └─> Provides datasource to Grafana

Tempo
 ├─> Receives traces from Istio
 ├─> Stores traces
 └─> Provides datasource to Grafana
```

#### 3. Security Layer

```
Falco
 ├─> Monitors system calls via eBPF
 ├─> Detects anomalies
 ├─> Sends alerts to AlertManager
 └─> Logs to Loki

Trivy Operator
 ├─> Scans container images
 ├─> Generates vulnerability reports
 ├─> Creates Kubernetes resources
 └─> Integrates with OPA/Kyverno

OPA Gatekeeper
 ├─> Enforces admission policies
 ├─> Validates resources
 ├─> Generates policy reports
 └─> Blocks non-compliant resources

Kyverno
 ├─> Enforces Kubernetes-native policies
 ├─> Mutates resources
 ├─> Generates reports
 └─> Works alongside OPA
```


#### 4. Ingress & Traffic Management

```
Traffic Flow:

Internet
 ↓
AWS NLB (created by AWS LB Controller or NGINX)
 ↓
Istio Ingress Gateway OR NGINX Ingress
 ↓
Istio Virtual Service (routing rules)
 ↓
Kubernetes Service
 ↓
Pod (with Istio sidecar)
 ↓
Application Container

DNS Management:
external-dns
 ├─> Watches Ingress/Service resources
 ├─> Creates Route53 records
 └─> Updates DNS automatically

TLS Management:
cert-manager
 ├─> Watches Certificate resources
 ├─> Requests certificates from Let's Encrypt
 ├─> Stores in Kubernetes Secrets
 └─> Auto-renews before expiry
```

#### 5. Autoscaling Integration

```
Horizontal Pod Autoscaling (HPA)
 ├─> Reads metrics from Metrics Server
 ├─> Scales pods based on CPU/memory
 └─> Works with KEDA for custom metrics

KEDA
 ├─> Scales based on external metrics
 │    ├─> SQS queue length
 │    ├─> Kafka lag
 │    └─> Custom metrics
 └─> Creates HPA resources

Cluster Autoscaler
 ├─> Watches for pending pods
 ├─> Scales node groups
 └─> Works with AWS Auto Scaling Groups

Karpenter
 ├─> Faster than Cluster Autoscaler
 ├─> Provisions nodes based on pod requirements
 ├─> Supports spot instances
 └─> Consolidates underutilized nodes
```


#### 6. Backup & Disaster Recovery

```
Velero
 ├─> Backs up Kubernetes resources
 ├─> Creates EBS snapshots
 ├─> Stores in S3 bucket
 ├─> Scheduled daily backups
 └─> Enables restore to same/different cluster

Integration:
 ├─> Uses IRSA for S3 access
 ├─> Uses EBS CSI driver for snapshots
 └─> Can backup specific namespaces
```

#### 7. GitOps Workflow

```
ArgoCD
 ├─> Watches Git repository
 ├─> Compares desired state (Git) vs actual state (cluster)
 ├─> Syncs automatically or manually
 ├─> Deploys applications
 └─> Provides UI for visualization

Integration:
 ├─> Works with Sealed Secrets for encrypted secrets
 ├─> Uses External Secrets for AWS Secrets Manager
 ├─> Integrates with Istio for traffic management
 └─> Monitored by Prometheus
```

#### 8. Cost Management

```
Kubecost
 ├─> Reads metrics from Prometheus
 ├─> Calculates costs per:
 │    ├─> Namespace
 │    ├─> Pod
 │    ├─> Label
 │    └─> Service
 ├─> Provides optimization recommendations
 └─> Integrates with AWS Cost Explorer
```

---

## Data Flow

### Metrics Flow

```
Application Pods
 ↓ (expose /metrics endpoint)
Prometheus
 ↓ (scrape metrics)
Prometheus Storage
 ↓ (query)
Grafana Dashboards
 ↓ (alerts)
AlertManager
 ↓ (notifications)
Slack/PagerDuty/Email
```

### Logs Flow

```
Application Pods
 ↓ (stdout/stderr)
Container Runtime
 ↓ (log files)
Promtail OR Fluent Bit
 ↓ (forward logs)
Loki
 ↓ (query)
Grafana Log Explorer
```

### Traces Flow

```
Application (instrumented)
 ↓ (send spans)
Istio Sidecar
 ↓ (forward traces)
Tempo
 ↓ (query)
Grafana Trace Explorer
```


### Security Events Flow

```
System Calls
 ↓ (eBPF monitoring)
Falco
 ↓ (detect anomalies)
Falco Alerts
 ↓ (forward)
AlertManager
 ↓ (notify)
Security Team

Container Images
 ↓ (scan)
Trivy Operator
 ↓ (generate reports)
VulnerabilityReport CRs
 ↓ (review)
Security Dashboard
```

---

## Network Architecture

### Pod-to-Pod Communication

```
Pod A (10.0.10.5)
 ↓ (Cilium eBPF)
Cilium Agent
 ↓ (ENI routing)
AWS ENI
 ↓ (VPC routing)
AWS ENI
 ↓ (Cilium eBPF)
Cilium Agent
 ↓
Pod B (10.0.11.8)
```

### Pod-to-Service Communication

```
Pod
 ↓ (ClusterIP)
Cilium Service Load Balancer
 ↓ (eBPF load balancing)
Backend Pods (round-robin)
```

### External-to-Pod Communication

```
Internet
 ↓
Route53 (DNS)
 ↓
AWS NLB/ALB
 ↓
Istio Ingress Gateway OR NGINX Ingress
 ↓ (mTLS if Istio)
Service
 ↓
Pod (with Istio sidecar)
```

### Pod-to-AWS Service Communication

```
Pod
 ↓ (IRSA token)
AWS STS
 ↓ (assume role)
IAM Role
 ↓ (access)
AWS Service (S3, Secrets Manager, etc.)
```


---

## Security Integration

### Multi-Layer Security

```
Layer 1: Network (Cilium)
 ├─> Network policies
 ├─> Host firewall
 └─> Bandwidth management

Layer 2: Service Mesh (Istio)
 ├─> mTLS between services
 ├─> Authorization policies
 └─> Traffic encryption

Layer 3: Admission Control (OPA/Kyverno)
 ├─> Policy enforcement
 ├─> Resource validation
 └─> Mutation

Layer 4: Runtime Security (Falco)
 ├─> System call monitoring
 ├─> Anomaly detection
 └─> Real-time alerts

Layer 5: Vulnerability Scanning (Trivy)
 ├─> Image scanning
 ├─> Configuration scanning
 └─> Compliance reports

Layer 6: Secrets Management
 ├─> External Secrets (AWS Secrets Manager)
 ├─> Sealed Secrets (encrypted in Git)
 └─> KMS encryption at rest
```

### Security Event Correlation

```
Falco detects suspicious activity
 ↓
Logs to Loki
 ↓
Grafana dashboard shows alert
 ↓
Trivy report shows vulnerable image
 ↓
OPA policy blocks future deployments
 ↓
Incident response workflow
```

---

## Monitoring Integration

### Unified Observability

```
Grafana (Single Pane of Glass)
 ├─> Metrics (Prometheus)
 │    ├─> Cluster metrics
 │    ├─> Node metrics
 │    ├─> Pod metrics
 │    ├─> Cilium metrics
 │    └─> Istio metrics
 │
 ├─> Logs (Loki)
 │    ├─> Application logs
 │    ├─> System logs
 │    ├─> Audit logs
 │    └─> Security logs
 │
 └─> Traces (Tempo)
      ├─> Request traces
      ├─> Service dependencies
      └─> Performance analysis
```

### Dashboard Hierarchy

```
Level 1: Cluster Overview
 ├─> Node health
 ├─> Pod status
 ├─> Resource utilization
 └─> Cost overview (Kubecost)

Level 2: Component Dashboards
 ├─> Cilium dashboard
 ├─> Istio dashboard
 ├─> Application dashboards
 └─> Security dashboards

Level 3: Detailed Analysis
 ├─> Individual pod metrics
 ├─> Trace analysis
 ├─> Log correlation
 └─> Cost breakdown
```


---

## Troubleshooting Deployment

### Common Issues and Resolution

#### Issue 1: Helm Release Timeout

**Symptom:** Helm release fails with timeout error

**Cause:** Pods not starting due to:
- Image pull errors
- Resource constraints
- Network issues

**Resolution:**
```bash
# Check pod status
kubectl get pods -n <namespace>

# Describe pod
kubectl describe pod <pod-name> -n <namespace>

# Check events
kubectl get events -n <namespace> --sort-by='.lastTimestamp'

# Check Helm release
helm list -n <namespace>
helm get all <release-name> -n <namespace>
```

#### Issue 2: Cilium Not Ready

**Symptom:** Pods can't communicate, DNS not working

**Cause:** Cilium pods not running

**Resolution:**
```bash
# Check Cilium status
kubectl get pods -n kube-system -l k8s-app=cilium

# Check Cilium connectivity
kubectl -n kube-system exec -it ds/cilium -- cilium status

# Restart Cilium if needed
kubectl rollout restart ds/cilium -n kube-system
```

#### Issue 3: Istio Sidecar Not Injected

**Symptom:** Application pods don't have Istio sidecar

**Cause:** Namespace not labeled

**Resolution:**
```bash
# Label namespace for injection
kubectl label namespace <namespace> istio-injection=enabled

# Restart pods
kubectl rollout restart deployment/<deployment> -n <namespace>

# Verify injection
kubectl get pods -n <namespace> -o jsonpath='{.items[*].spec.containers[*].name}'
```

#### Issue 4: IRSA Not Working

**Symptom:** Pods can't access AWS services

**Cause:** IAM role not properly configured

**Resolution:**
```bash
# Check service account annotation
kubectl get sa <service-account> -n <namespace> -o yaml

# Verify OIDC provider
aws eks describe-cluster --name <cluster-name> --query "cluster.identity.oidc.issuer"

# Check IAM role trust policy
aws iam get-role --role-name <role-name>

# Test from pod
kubectl run -it --rm debug --image=amazon/aws-cli --restart=Never -- sts get-caller-identity
```


#### Issue 5: Prometheus Not Scraping Metrics

**Symptom:** No metrics in Grafana

**Cause:** ServiceMonitor not configured or targets not discovered

**Resolution:**
```bash
# Check Prometheus targets
kubectl port-forward -n monitoring svc/prometheus-operated 9090:9090
# Open http://localhost:9090/targets

# Check ServiceMonitors
kubectl get servicemonitor -A

# Check Prometheus logs
kubectl logs -n monitoring -l app.kubernetes.io/name=prometheus
```

#### Issue 6: Node Group Not Scaling

**Symptom:** Pods pending, nodes not added

**Cause:** Autoscaler not working or IAM permissions

**Resolution:**
```bash
# Check autoscaler logs
kubectl logs -n kube-system -l app.kubernetes.io/name=cluster-autoscaler

# Check pending pods
kubectl get pods -A | grep Pending

# Check node group tags
aws eks describe-nodegroup --cluster-name <cluster> --nodegroup-name <nodegroup>

# Verify IAM role
aws iam get-role --role-name <cluster-name>-cluster-autoscaler
```

---

## Deployment Verification Checklist

After deployment completes, verify each component:

### 1. Infrastructure
```bash
✓ VPC created
✓ Subnets created (public/private)
✓ NAT gateways running
✓ VPC endpoints active
✓ Security groups configured
```

### 2. EKS Cluster
```bash
✓ Cluster active
✓ Nodes ready
✓ CoreDNS running
✓ kube-proxy running
✓ EBS CSI driver running
```

### 3. Networking
```bash
✓ Cilium pods running
✓ Hubble relay running
✓ Network policies applied
✓ Pod-to-pod communication working
```

### 4. Service Mesh
```bash
✓ Istio control plane running
✓ Ingress gateway has LoadBalancer IP
✓ Egress gateway running
✓ Kiali accessible
```

### 5. Monitoring
```bash
✓ Prometheus scraping targets
✓ Grafana accessible
✓ Dashboards loading
✓ AlertManager configured
```

### 6. Logging
```bash
✓ Loki receiving logs
✓ Promtail running on all nodes
✓ Fluent Bit forwarding to CloudWatch
✓ Logs queryable in Grafana
```

### 7. Security
```bash
✓ Falco detecting events
✓ Trivy scanning images
✓ OPA policies enforced
✓ Kyverno policies active
```

### 8. Operations
```bash
✓ Velero backups scheduled
✓ ArgoCD accessible
✓ Kubecost showing costs
✓ Autoscalers responding
```

---

## Summary

This deployment creates a fully integrated, production-ready Kubernetes platform where:

1. **Networking** is handled by Cilium with eBPF
2. **Service mesh** is provided by Istio with mTLS
3. **Monitoring** is unified in Grafana (metrics, logs, traces)
4. **Security** is multi-layered (network, mesh, admission, runtime)
5. **Operations** are automated (backups, GitOps, autoscaling)
6. **Cost** is visible and optimized with Kubecost

All components are interconnected and work together to provide:
- High availability
- Security
- Observability
- Scalability
- Cost efficiency

**Total deployment time:** ~30-45 minutes  
**Components deployed:** 20+ features  
**Integration points:** 50+ connections between components

---

## Next Steps

After deployment:

1. **Access Dashboards** - See [QUICK-REFERENCE.md](../QUICK-REFERENCE.md)
2. **Deploy Applications** - See [OPERATIONS.md](OPERATIONS.md)
3. **Configure Alerts** - See [ADVANCED-FEATURES.md](ADVANCED-FEATURES.md)
4. **Set Up GitOps** - See [DEPLOYMENT.md](DEPLOYMENT.md)
5. **Review Security** - See [SECURITY.md](SECURITY.md)

For detailed component documentation, see [ADVANCED-FEATURES.md](ADVANCED-FEATURES.md).
