# Architecture Overview

## High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│                              AWS Cloud                                   │
│                                                                          │
│  ┌────────────────────────────────────────────────────────────────────┐ │
│  │                    VPC (10.0.0.0/16)                               │ │
│  │                                                                    │ │
│  │  ┌──────────────────────┐  ┌──────────────────────┐              │ │
│  │  │  Public Subnet AZ-A  │  │  Public Subnet AZ-B  │              │ │
│  │  │    10.0.1.0/24       │  │    10.0.2.0/24       │              │ │
│  │  │                      │  │                      │              │ │
│  │  │  ┌────────────────┐  │  │  ┌────────────────┐  │              │ │
│  │  │  │  NAT Gateway   │  │  │  │  NAT Gateway   │  │              │ │
│  │  │  └────────────────┘  │  │  └────────────────┘  │              │ │
│  │  │  ┌────────────────┐  │  │  ┌────────────────┐  │              │ │
│  │  │  │ Internet GW    │  │  │  │ Internet GW    │  │              │ │
│  │  │  └────────────────┘  │  │  └────────────────┘  │              │ │
│  │  └──────────────────────┘  └──────────────────────┘              │ │
│  │           │                          │                            │ │
│  │  ┌────────▼──────────────┐  ┌───────▼───────────────┐            │ │
│  │  │ Private Subnet AZ-A   │  │ Private Subnet AZ-B   │            │ │
│  │  │   10.0.10.0/24        │  │   10.0.11.0/24        │            │ │
│  │  │                       │  │                       │            │ │
│  │  │  ┌─────────────────┐  │  │  ┌─────────────────┐  │            │ │
│  │  │  │  EKS Worker     │  │  │  │  EKS Worker     │  │            │ │
│  │  │  │  Node 1         │  │  │  │  Node 2         │  │            │ │
│  │  │  │                 │  │  │  │                 │  │            │ │
│  │  │  │  ┌───────────┐  │  │  │  │  ┌───────────┐  │  │            │ │
│  │  │  │  │ Cilium    │  │  │  │  │  │ Cilium    │  │  │            │ │
│  │  │  │  │ Agent     │  │  │  │  │  │ Agent     │  │  │            │ │
│  │  │  │  └───────────┘  │  │  │  │  └───────────┘  │  │            │ │
│  │  │  │  ┌───────────┐  │  │  │  │  ┌───────────┐  │  │            │ │
│  │  │  │  │ Pods      │  │  │  │  │  │ Pods      │  │  │            │ │
│  │  │  │  │ + Istio   │  │  │  │  │  │ + Istio   │  │  │            │ │
│  │  │  │  │   Sidecar │  │  │  │  │  │   Sidecar │  │  │            │ │
│  │  │  │  └───────────┘  │  │  │  │  └───────────┘  │  │            │ │
│  │  │  └─────────────────┘  │  │  └─────────────────┘  │            │ │
│  │  └───────────────────────┘  └───────────────────────┘            │ │
│  │                                                                   │ │
│  │  ┌─────────────────────────────────────────────────────────────┐ │ │
│  │  │              EKS Control Plane (Managed by AWS)             │ │ │
│  │  │  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐   │ │ │
│  │  │  │ API      │  │ etcd     │  │ Scheduler│  │ Controller│   │ │ │
│  │  │  │ Server   │  │          │  │          │  │ Manager   │   │ │ │
│  │  │  └──────────┘  └──────────┘  └──────────┘  └──────────┘   │ │ │
│  │  └─────────────────────────────────────────────────────────────┘ │ │
│  │                                                                   │ │
│  │  ┌─────────────────────────────────────────────────────────────┐ │ │
│  │  │                    VPC Endpoints                            │ │ │
│  │  │  S3 │ ECR │ EC2 │ STS │ CloudWatch Logs                     │ │ │
│  │  └─────────────────────────────────────────────────────────────┘ │ │
│  └────────────────────────────────────────────────────────────────────┘ │
│                                                                          │
│  ┌────────────────────────────────────────────────────────────────────┐ │
│  │                      AWS Services                                  │ │
│  │  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐          │ │
│  │  │   KMS    │  │   IAM    │  │CloudWatch│  │CloudTrail│          │ │
│  │  └──────────┘  └──────────┘  └──────────┘  └──────────┘          │ │
│  └────────────────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────────────┘
```

## Component Architecture

### 1. Networking Layer

#### Cilium CNI
```
┌─────────────────────────────────────────┐
│           Cilium Architecture           │
├─────────────────────────────────────────┤
│                                         │
│  ┌───────────────────────────────────┐  │
│  │      Cilium Operator              │  │
│  │  - ENI Management                 │  │
│  │  - CRD Management                 │  │
│  └───────────────────────────────────┘  │
│                                         │
│  ┌───────────────────────────────────┐  │
│  │      Cilium Agent (DaemonSet)     │  │
│  │  ┌─────────────────────────────┐  │  │
│  │  │  eBPF Programs              │  │  │
│  │  │  - Packet filtering         │  │  │
│  │  │  - Load balancing           │  │  │
│  │  │  - Network policies         │  │  │
│  │  └─────────────────────────────┘  │  │
│  │  ┌─────────────────────────────┐  │  │
│  │  │  Hubble                     │  │  │
│  │  │  - Flow monitoring          │  │  │
│  │  │  - Network observability    │  │  │
│  │  └─────────────────────────────┘  │  │
│  └───────────────────────────────────┘  │
└─────────────────────────────────────────┘
```

**Features**:
- eBPF-based networking for high performance
- ENI mode for AWS integration
- Network policy enforcement
- Hubble for observability
- Host firewall protection

### 2. Service Mesh Layer

#### Istio Architecture
```
┌─────────────────────────────────────────────────────────┐
│                  Istio Service Mesh                     │
├─────────────────────────────────────────────────────────┤
│                                                         │
│  ┌───────────────────────────────────────────────────┐  │
│  │              Control Plane (istiod)               │  │
│  │  ┌─────────────┐  ┌─────────────┐  ┌──────────┐  │  │
│  │  │   Pilot     │  │  Citadel    │  │  Galley  │  │  │
│  │  │ (Discovery) │  │   (CA)      │  │ (Config) │  │  │
│  │  └─────────────┘  └─────────────┘  └──────────┘  │  │
│  └───────────────────────────────────────────────────┘  │
│                          │                              │
│                          ▼                              │
│  ┌───────────────────────────────────────────────────┐  │
│  │              Data Plane (Envoy Proxies)           │  │
│  │                                                   │  │
│  │  ┌──────────────┐      ┌──────────────┐          │  │
│  │  │ Application  │      │ Application  │          │  │
│  │  │    Pod       │      │    Pod       │          │  │
│  │  │ ┌──────────┐ │      │ ┌──────────┐ │          │  │
│  │  │ │   App    │ │      │ │   App    │ │          │  │
│  │  │ └──────────┘ │      │ └──────────┘ │          │  │
│  │  │ ┌──────────┐ │      │ ┌──────────┐ │          │  │
│  │  │ │  Envoy   │◄├──────┤►│  Envoy   │ │          │  │
│  │  │ │  Proxy   │ │ mTLS │ │  Proxy   │ │          │  │
│  │  │ └──────────┘ │      │ └──────────┘ │          │  │
│  │  └──────────────┘      └──────────────┘          │  │
│  └───────────────────────────────────────────────────┘  │
│                                                         │
│  ┌───────────────────────────────────────────────────┐  │
│  │                   Gateways                        │  │
│  │  ┌──────────────┐      ┌──────────────┐          │  │
│  │  │   Ingress    │      │   Egress     │          │  │
│  │  │   Gateway    │      │   Gateway    │          │  │
│  │  └──────────────┘      └──────────────┘          │  │
│  └───────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────┘
```

**Features**:
- Automatic mTLS between services
- Traffic management (routing, retries, timeouts)
- Observability (metrics, traces, logs)
- Security policies
- Circuit breaking and fault injection

### 3. Policy Enforcement Layer

#### OPA Gatekeeper
```
┌─────────────────────────────────────────┐
│        OPA Gatekeeper Architecture      │
├─────────────────────────────────────────┤
│                                         │
│  ┌───────────────────────────────────┐  │
│  │   Admission Controller            │  │
│  │   (Validating Webhook)            │  │
│  └───────────────────────────────────┘  │
│                │                        │
│                ▼                        │
│  ┌───────────────────────────────────┐  │
│  │   Constraint Framework            │  │
│  │  ┌─────────────────────────────┐  │  │
│  │  │  Constraint Templates       │  │  │
│  │  │  (Rego Policies)            │  │  │
│  │  └─────────────────────────────┘  │  │
│  │  ┌─────────────────────────────┐  │  │
│  │  │  Constraints                │  │  │
│  │  │  (Policy Instances)         │  │  │
│  │  └─────────────────────────────┘  │  │
│  └───────────────────────────────────┘  │
│                │                        │
│                ▼                        │
│  ┌───────────────────────────────────┐  │
│  │   Audit Controller                │  │
│  │   (Continuous Compliance)         │  │
│  └───────────────────────────────────┘  │
└─────────────────────────────────────────┘
```

**Policies Implemented**:
- Required labels on resources
- Container resource limits enforcement
- Block NodePort services
- Image registry restrictions
- Security context requirements

### 4. Storage Layer

#### EBS CSI Driver
```
┌─────────────────────────────────────────┐
│         EBS CSI Driver                  │
├─────────────────────────────────────────┤
│                                         │
│  ┌───────────────────────────────────┐  │
│  │   CSI Controller                  │  │
│  │   - Volume provisioning           │  │
│  │   - Volume attachment             │  │
│  │   - Snapshot management           │  │
│  └───────────────────────────────────┘  │
│                │                        │
│                ▼                        │
│  ┌───────────────────────────────────┐  │
│  │   CSI Node (DaemonSet)            │  │
│  │   - Volume mounting               │  │
│  │   - Volume resizing               │  │
│  └───────────────────────────────────┘  │
│                │                        │
│                ▼                        │
│  ┌───────────────────────────────────┐  │
│  │   AWS EBS Volumes                 │  │
│  │   - gp3 (default)                 │  │
│  │   - Encrypted                     │  │
│  │   - Snapshots enabled             │  │
│  └───────────────────────────────────┘  │
└─────────────────────────────────────────┘
```

### 5. Identity and Access Management

#### IRSA (IAM Roles for Service Accounts)
```
┌─────────────────────────────────────────────────────────┐
│                    IRSA Flow                            │
├─────────────────────────────────────────────────────────┤
│                                                         │
│  ┌──────────────┐                                       │
│  │ Kubernetes   │                                       │
│  │ Service      │                                       │
│  │ Account      │                                       │
│  └──────┬───────┘                                       │
│         │                                               │
│         │ 1. Pod requests AWS credentials               │
│         ▼                                               │
│  ┌──────────────┐                                       │
│  │ EKS OIDC     │                                       │
│  │ Provider     │                                       │
│  └──────┬───────┘                                       │
│         │                                               │
│         │ 2. Validates JWT token                        │
│         ▼                                               │
│  ┌──────────────┐                                       │
│  │ AWS STS      │                                       │
│  └──────┬───────┘                                       │
│         │                                               │
│         │ 3. Returns temporary credentials              │
│         ▼                                               │
│  ┌──────────────┐                                       │
│  │ IAM Role     │                                       │
│  │ (Scoped      │                                       │
│  │  Permissions)│                                       │
│  └──────────────┘                                       │
└─────────────────────────────────────────────────────────┘
```

**Service Accounts Configured**:
- EBS CSI Driver
- Cluster Autoscaler
- Sample Operator
- External DNS

## Security Architecture

### Defense in Depth

```
┌─────────────────────────────────────────────────────────┐
│              Security Layers                            │
├─────────────────────────────────────────────────────────┤
│                                                         │
│  Layer 7: Application Security                         │
│  ┌───────────────────────────────────────────────────┐  │
│  │ - OPA Gatekeeper policies                         │  │
│  │ - Pod Security Standards                          │  │
│  │ - Container image scanning                        │  │
│  └───────────────────────────────────────────────────┘  │
│                                                         │
│  Layer 6: Service Mesh Security                        │
│  ┌───────────────────────────────────────────────────┐  │
│  │ - Istio mTLS (pod-to-pod encryption)              │  │
│  │ - Authorization policies                          │  │
│  │ - JWT validation                                  │  │
│  └───────────────────────────────────────────────────┘  │
│                                                         │
│  Layer 5: Network Security                             │
│  ┌───────────────────────────────────────────────────┐  │
│  │ - Cilium network policies                         │  │
│  │ - Security groups                                 │  │
│  │ - Private subnets                                 │  │
│  └───────────────────────────────────────────────────┘  │
│                                                         │
│  Layer 4: Identity & Access                            │
│  ┌───────────────────────────────────────────────────┐  │
│  │ - IRSA (no static credentials)                    │  │
│  │ - RBAC                                            │  │
│  │ - IAM policies (least privilege)                  │  │
│  └───────────────────────────────────────────────────┘  │
│                                                         │
│  Layer 3: Data Security                                │
│  ┌───────────────────────────────────────────────────┐  │
│  │ - KMS encryption (secrets at rest)                │  │
│  │ - EBS encryption                                  │  │
│  │ - TLS in transit                                  │  │
│  └───────────────────────────────────────────────────┘  │
│                                                         │
│  Layer 2: Infrastructure Security                      │
│  ┌───────────────────────────────────────────────────┐  │
│  │ - Private EKS endpoint                            │  │
│  │ - VPC isolation                                   │  │
│  │ - IMDSv2 required                                 │  │
│  └───────────────────────────────────────────────────┘  │
│                                                         │
│  Layer 1: Monitoring & Audit                           │
│  ┌───────────────────────────────────────────────────┐  │
│  │ - CloudWatch logs                                 │  │
│  │ - CloudTrail                                      │  │
│  │ - VPC Flow Logs                                   │  │
│  └───────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────┘
```

## Traffic Flow

### Ingress Traffic Flow
```
Internet
   │
   ▼
AWS NLB (Istio Ingress Gateway)
   │
   ▼
Istio Ingress Gateway Pod
   │
   ├─ mTLS encryption
   ├─ Authorization check
   ├─ Rate limiting
   │
   ▼
Application Pod (with Envoy sidecar)
   │
   ├─ Cilium network policy check
   ├─ OPA Gatekeeper validation
   │
   ▼
Application Container
```

### Egress Traffic Flow
```
Application Container
   │
   ▼
Envoy Sidecar
   │
   ├─ Service discovery
   ├─ Load balancing
   ├─ Circuit breaking
   │
   ▼
Istio Egress Gateway (optional)
   │
   ▼
NAT Gateway
   │
   ▼
Internet / AWS Services
```

### Pod-to-Pod Communication
```
Pod A                          Pod B
  │                              │
  ▼                              ▼
Envoy Sidecar                Envoy Sidecar
  │                              │
  ├─ mTLS handshake ────────────►│
  │◄──────────────────────────────┤
  │                              │
  ├─ Encrypted traffic ─────────►│
  │◄──────────────────────────────┤
  │                              │
  ▼                              ▼
Cilium eBPF                  Cilium eBPF
(Network policy enforcement)
```

## Scaling Architecture

### Horizontal Scaling
- Cluster Autoscaler: Adds/removes nodes based on pod resource requests
- HPA: Scales pods based on CPU/memory metrics
- Istio: Automatically load balances across pod replicas

### Vertical Scaling
- VPA (optional): Adjusts pod resource requests/limits
- Node instance type selection based on workload

## High Availability

### Control Plane
- Managed by AWS across multiple AZs
- Automatic failover and recovery

### Data Plane
- Nodes distributed across multiple AZs
- Pod anti-affinity rules
- Pod disruption budgets
- Multiple replicas for critical components

### Storage
- EBS volumes with snapshots
- Cross-AZ volume attachment (with limitations)

## Observability Stack

```
┌─────────────────────────────────────────┐
│         Observability                   │
├─────────────────────────────────────────┤
│                                         │
│  Metrics                                │
│  ┌───────────────────────────────────┐  │
│  │ - Prometheus (Cilium, Istio)      │  │
│  │ - CloudWatch Container Insights   │  │
│  └───────────────────────────────────┘  │
│                                         │
│  Logs                                   │
│  ┌───────────────────────────────────┐  │
│  │ - CloudWatch Logs                 │  │
│  │ - EKS control plane logs          │  │
│  │ - Application logs                │  │
│  └───────────────────────────────────┘  │
│                                         │
│  Traces                                 │
│  ┌───────────────────────────────────┐  │
│  │ - Istio distributed tracing       │  │
│  │ - X-Ray (optional)                │  │
│  └───────────────────────────────────┘  │
│                                         │
│  Network                                │
│  ┌───────────────────────────────────┐  │
│  │ - Hubble (Cilium)                 │  │
│  │ - VPC Flow Logs                   │  │
│  └───────────────────────────────────┘  │
│                                         │
│  Visualization                          │
│  ┌───────────────────────────────────┐  │
│  │ - Kiali (Istio)                   │  │
│  │ - Hubble UI (Cilium)              │  │
│  │ - CloudWatch Dashboards           │  │
│  └───────────────────────────────────┘  │
└─────────────────────────────────────────┘
```

## Design Decisions

### Why Cilium?
- eBPF-based for superior performance
- Native AWS ENI integration
- Advanced network policies
- Built-in observability with Hubble
- Future-proof technology

### Why Istio?
- Industry-standard service mesh
- Comprehensive feature set
- Strong security (mTLS)
- Excellent observability
- Large community

### Why OPA Gatekeeper?
- Declarative policy enforcement
- Kubernetes-native
- Flexible Rego policy language
- Audit capabilities
- GitOps friendly

### Why Managed Node Groups?
- Simplified operations
- Automatic updates
- AWS-managed lifecycle
- Integration with Auto Scaling

## Future Enhancements

- Multi-cluster setup with Cilium Cluster Mesh
- GitOps with ArgoCD
- Service mesh federation
- Advanced observability (Prometheus Operator, Grafana)
- Cost optimization with Karpenter
- Backup automation with Velero
