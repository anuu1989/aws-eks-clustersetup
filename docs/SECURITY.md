# Security Guide

This document outlines the security features and best practices implemented in this EKS cluster.

## Security Architecture

### Defense in Depth

The cluster implements multiple layers of security:

1. **Network Layer**: VPC isolation, security groups, network policies
2. **Identity Layer**: IAM roles, IRSA, RBAC
3. **Application Layer**: Istio mTLS, OPA policies
4. **Data Layer**: Encryption at rest and in transit

## Network Security

### VPC Configuration

- **Private Subnets**: Worker nodes run in private subnets with no direct internet access
- **NAT Gateways**: Outbound internet access through NAT gateways
- **VPC Endpoints**: Private connectivity to AWS services (S3, ECR, EC2, STS, CloudWatch)

### Security Groups

#### Cluster Security Group
- Allows communication between control plane and worker nodes
- Restricts access to specific ports and protocols

#### Node Security Group
- Allows node-to-node communication
- Permits Cilium VXLAN (UDP 8472)
- Permits Istio ports (15012, 15000)
- Blocks all other inbound traffic by default

#### VPC Endpoint Security Group
- Allows HTTPS (443) from VPC CIDR
- Enables private AWS service access

### Network Policies

Cilium enforces Kubernetes Network Policies:

```yaml
# Default deny all ingress
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-ingress
spec:
  podSelector: {}
  policyTypes:
    - Ingress
```

**Best Practices**:
- Start with deny-all policies
- Explicitly allow required traffic
- Use namespace selectors for cross-namespace communication
- Label pods for fine-grained control

### Cilium Network Security

Features enabled:
- **eBPF-based filtering**: High-performance packet filtering
- **Host Firewall**: Protects node-level services
- **Bandwidth Manager**: Prevents network saturation
- **Hubble**: Network observability and monitoring

## Identity and Access Management

### IAM Roles for Service Accounts (IRSA)

IRSA provides fine-grained AWS permissions without static credentials:

```hcl
# Example: EBS CSI Driver
resource "aws_iam_role" "ebs_csi_driver" {
  assume_role_policy = jsonencode({
    Statement = [{
      Effect = "Allow"
      Principal = {
        Federated = module.eks.oidc_provider_arn
      }
      Action = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "${module.eks.oidc_provider}:sub" = "system:serviceaccount:kube-system:ebs-csi-controller-sa"
        }
      }
    }]
  })
}
```

**Benefits**:
- No static credentials in pods
- Automatic credential rotation
- AWS CloudTrail audit logging
- Principle of least privilege

### RBAC Configuration

Kubernetes RBAC controls access to cluster resources:

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: sample-operator-role
rules:
  - apiGroups: [""]
    resources: ["pods", "services"]
    verbs: ["get", "list", "watch"]
```

**Best Practices**:
- Use ClusterRoles for cluster-wide permissions
- Use Roles for namespace-specific permissions
- Follow principle of least privilege
- Regularly audit RBAC permissions

### EKS Cluster Access

- **Private Endpoint**: Control plane accessible only from VPC
- **Public Endpoint**: Can be restricted to specific CIDR blocks
- **aws-auth ConfigMap**: Controls AWS IAM to Kubernetes RBAC mapping

## Application Security

### Istio Service Mesh

#### Mutual TLS (mTLS)

Istio automatically encrypts pod-to-pod traffic:

```yaml
apiVersion: security.istio.io/v1beta1
kind: PeerAuthentication
metadata:
  name: default
  namespace: istio-system
spec:
  mtls:
    mode: STRICT
```

**Features**:
- Automatic certificate generation and rotation
- Strong identity verification
- Encrypted communication between services

#### Authorization Policies

```yaml
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: allow-frontend-to-backend
  namespace: default
spec:
  selector:
    matchLabels:
      app: backend
  action: ALLOW
  rules:
    - from:
        - source:
            principals: ["cluster.local/ns/default/sa/frontend"]
```

### OPA Gatekeeper Policies

#### Policy Enforcement

Gatekeeper validates resources against policies before admission:

**Required Labels Policy**:
```yaml
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sRequiredLabels
metadata:
  name: namespace-must-have-labels
spec:
  match:
    kinds:
      - apiGroups: [""]
        kinds: ["Namespace"]
  parameters:
    labels: ["environment", "owner"]
```

**Container Resource Limits**:
```yaml
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sContainerLimits
metadata:
  name: container-must-have-limits
spec:
  match:
    kinds:
      - apiGroups: ["apps"]
        kinds: ["Deployment"]
```

**Block NodePort Services**:
```yaml
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sBlockNodePort
metadata:
  name: block-node-port
```

#### Audit Mode

Gatekeeper continuously audits existing resources:

```bash
# View violations
kubectl get constraints

# Detailed violation info
kubectl describe k8scontainerlimits container-must-have-limits
```

## Data Security

### Encryption at Rest

#### EKS Secrets Encryption

All Kubernetes secrets are encrypted using AWS KMS:

```hcl
cluster_encryption_config = {
  provider_key_arn = aws_kms_key.eks.arn
  resources        = ["secrets"]
}
```

**KMS Key Features**:
- Automatic key rotation enabled
- Separate key per cluster
- CloudTrail logging of key usage

#### EBS Volume Encryption

All EBS volumes are encrypted by default:

```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: encrypted-gp3
provisioner: ebs.csi.aws.com
parameters:
  type: gp3
  encrypted: "true"
  kmsKeyId: <kms-key-arn>
```

### Encryption in Transit

- **Istio mTLS**: Pod-to-pod encryption
- **TLS Termination**: At ingress gateway
- **AWS VPC Endpoints**: Private connectivity to AWS services

## Pod Security

### Security Context

All pods run with restricted security contexts:

```yaml
securityContext:
  runAsNonRoot: true
  runAsUser: 1000
  fsGroup: 1000
  capabilities:
    drop:
      - ALL
  readOnlyRootFilesystem: true
```

### Pod Security Standards

Enforce Pod Security Standards using OPA Gatekeeper:

- **Privileged**: Unrestricted (not recommended)
- **Baseline**: Minimally restrictive
- **Restricted**: Heavily restricted (recommended)

## Monitoring and Auditing

### CloudWatch Logs

EKS control plane logs are sent to CloudWatch:

- API server logs
- Audit logs
- Authenticator logs
- Controller manager logs
- Scheduler logs

### VPC Flow Logs

Network traffic is logged for analysis:

```bash
# Query flow logs
aws ec2 describe-flow-logs --filter "Name=resource-id,Values=<vpc-id>"
```

### CloudTrail

All AWS API calls are logged:

```bash
# Query CloudTrail events
aws cloudtrail lookup-events \
  --lookup-attributes AttributeKey=ResourceType,AttributeValue=AWS::EKS::Cluster
```

### Istio Access Logs

All service mesh traffic is logged:

```bash
# View access logs
kubectl logs -n istio-system -l app=istiod
```

## Security Best Practices

### 1. Regular Updates

- Keep EKS cluster version up to date
- Update node AMIs regularly
- Update Helm charts and container images

### 2. Least Privilege

- Minimize IAM permissions
- Use IRSA for AWS access
- Implement RBAC policies
- Apply network policies

### 3. Secrets Management

- Never commit secrets to Git
- Use AWS Secrets Manager or Parameter Store
- Rotate credentials regularly
- Use IRSA instead of static credentials

### 4. Image Security

- Scan images for vulnerabilities
- Use trusted base images
- Implement image signing
- Use private ECR repositories

### 5. Network Segmentation

- Use namespaces for isolation
- Apply network policies
- Segment workloads by sensitivity
- Use Istio authorization policies

### 6. Monitoring and Alerting

- Enable CloudWatch Container Insights
- Set up alerts for security events
- Monitor OPA Gatekeeper violations
- Review audit logs regularly

## Compliance

### CIS Kubernetes Benchmark

This cluster implements many CIS Kubernetes Benchmark recommendations:

- Control plane isolation
- RBAC enabled
- Network policies enforced
- Audit logging enabled
- Secrets encryption
- Pod security policies

### SOC 2 / ISO 27001

Features supporting compliance:
- Encryption at rest and in transit
- Access control and authentication
- Audit logging and monitoring
- Network segmentation
- Incident response capabilities

## Incident Response

### Security Event Detection

1. **CloudWatch Alarms**: Alert on suspicious API calls
2. **GuardDuty**: Threat detection for AWS accounts
3. **Falco**: Runtime security monitoring (optional)

### Response Procedures

1. **Isolate**: Apply network policies to isolate compromised pods
2. **Investigate**: Review logs in CloudWatch and CloudTrail
3. **Remediate**: Update policies, rotate credentials, patch vulnerabilities
4. **Document**: Record incident details and lessons learned

## Security Checklist

- [ ] Private EKS endpoint enabled
- [ ] Public endpoint restricted to specific CIDRs
- [ ] Secrets encryption with KMS enabled
- [ ] IRSA configured for all service accounts
- [ ] Network policies applied
- [ ] OPA Gatekeeper policies enforced
- [ ] Istio mTLS enabled
- [ ] CloudWatch logging enabled
- [ ] VPC Flow Logs enabled
- [ ] Regular security updates scheduled
- [ ] Image scanning implemented
- [ ] Backup and disaster recovery tested

## Additional Resources

- [EKS Best Practices Guide](https://aws.github.io/aws-eks-best-practices/)
- [Kubernetes Security Documentation](https://kubernetes.io/docs/concepts/security/)
- [Istio Security](https://istio.io/latest/docs/concepts/security/)
- [OPA Gatekeeper](https://open-policy-agent.github.io/gatekeeper/)
- [Cilium Security](https://docs.cilium.io/en/stable/security/)
