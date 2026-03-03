# Deployment Checklist

Use this checklist to ensure a successful deployment of your EKS cluster.

## Pre-Deployment

### Prerequisites
- [ ] AWS CLI installed and configured (v2.x+)
- [ ] Terraform installed (v1.5.0+)
- [ ] kubectl installed (v1.28+)
- [ ] helm installed (v3.12+)
- [ ] istioctl installed (v1.20+)
- [ ] AWS credentials configured with appropriate permissions
- [ ] S3 bucket created for Terraform state (optional but recommended)
- [ ] DynamoDB table created for state locking (optional but recommended)

### Planning
- [ ] Reviewed and customized `terraform.tfvars`
- [ ] Selected appropriate AWS region
- [ ] Chosen cluster name (must be unique)
- [ ] Determined node group sizes and instance types
- [ ] Reviewed cost estimates
- [ ] Identified required CIDR ranges (no conflicts with existing VPCs)
- [ ] Determined public vs private endpoint access requirements
- [ ] Reviewed security requirements

### Configuration
- [ ] Updated `cluster_name` in tfvars
- [ ] Updated `region` in tfvars
- [ ] Configured VPC CIDR blocks
- [ ] Configured node group specifications
- [ ] Set appropriate tags for cost tracking
- [ ] Configured backend for Terraform state (if using)
- [ ] Reviewed and adjusted feature flags (Cilium, Istio, OPA, etc.)

## Deployment Phase

### Infrastructure Deployment
- [ ] Run `terraform init` successfully
- [ ] Run `terraform validate` with no errors
- [ ] Run `terraform plan` and review output
- [ ] Verify estimated costs are acceptable
- [ ] Run `terraform apply` and confirm
- [ ] Wait for deployment to complete (~20-30 minutes)
- [ ] Save Terraform outputs for reference

### Cluster Access
- [ ] Update kubeconfig: `aws eks update-kubeconfig --region <region> --name <cluster-name>`
- [ ] Verify cluster access: `kubectl get nodes`
- [ ] Verify all nodes are Ready
- [ ] Check system pods: `kubectl get pods -n kube-system`

### Component Verification

#### Cilium
- [ ] Cilium pods are running: `kubectl get pods -n kube-system -l k8s-app=cilium`
- [ ] Cilium status is healthy: `kubectl -n kube-system exec -it ds/cilium -- cilium status`
- [ ] Hubble is accessible: `kubectl port-forward -n kube-system svc/hubble-ui 12000:80`
- [ ] Connectivity test passes: `kubectl -n kube-system exec -it ds/cilium -- cilium connectivity test`

#### Istio
- [ ] Istio system pods running: `kubectl get pods -n istio-system`
- [ ] Istio ingress gateway running: `kubectl get pods -n istio-ingress`
- [ ] Istio egress gateway running: `kubectl get pods -n istio-egress`
- [ ] Istio installation verified: `istioctl verify-install`
- [ ] Kiali accessible: `kubectl port-forward -n istio-system svc/kiali-server 20001:20001`
- [ ] Ingress gateway has external IP/hostname

#### OPA Gatekeeper
- [ ] Gatekeeper pods running: `kubectl get pods -n gatekeeper-system`
- [ ] Constraint templates created: `kubectl get constrainttemplates`
- [ ] Webhook configuration exists: `kubectl get validatingwebhookconfigurations`

#### EBS CSI Driver
- [ ] CSI driver pods running: `kubectl get pods -n kube-system -l app.kubernetes.io/name=aws-ebs-csi-driver`
- [ ] Storage classes available: `kubectl get storageclass`
- [ ] Test PVC can be created and bound

#### Cluster Autoscaler
- [ ] Cluster autoscaler pod running: `kubectl get pods -n kube-system -l app.kubernetes.io/name=aws-cluster-autoscaler`
- [ ] Autoscaler logs show no errors

#### Sample Operator
- [ ] Sample operator namespace created: `kubectl get namespace sample-operator`
- [ ] Sample operator pods running: `kubectl get pods -n sample-operator`
- [ ] Service account has IRSA annotation

## Post-Deployment Configuration

### Security Policies

#### OPA Policies
- [ ] Apply constraint templates: `kubectl apply -f manifests/opa-policies/constraint-template-*.yaml`
- [ ] Apply constraints: `kubectl apply -f manifests/opa-policies/constraint-*.yaml`
- [ ] Verify constraints are enforced: `kubectl get constraints`
- [ ] Test policy enforcement with sample resources

#### Network Policies
- [ ] Apply network policies: `kubectl apply -f manifests/network-policies/`
- [ ] Verify policies exist: `kubectl get networkpolicies`
- [ ] Test network connectivity between pods

#### Istio Security
- [ ] Verify mTLS is enabled: `kubectl get peerauthentication --all-namespaces`
- [ ] Configure authorization policies as needed
- [ ] Test service-to-service communication

### Sample Application

#### Deploy Sample Operator
- [ ] Apply CRD: `kubectl apply -f manifests/sample-operator/crd.yaml`
- [ ] Verify CRD created: `kubectl get crd sampleresources.sample.example.com`
- [ ] Apply example CR: `kubectl apply -f manifests/sample-operator/example-cr.yaml`
- [ ] Verify CR created: `kubectl get sampleresources`
- [ ] Check operator logs for any errors

### Monitoring Setup
- [ ] CloudWatch Container Insights enabled
- [ ] Control plane logs flowing to CloudWatch
- [ ] VPC Flow Logs enabled
- [ ] Set up CloudWatch alarms for critical metrics
- [ ] Configure SNS topics for alerts

### Backup Configuration
- [ ] Document backup strategy
- [ ] Configure automated EBS snapshots
- [ ] Set up Velero for cluster backups (optional)
- [ ] Test backup and restore procedures

## Validation Tests

### Connectivity Tests
- [ ] Pod-to-pod communication works
- [ ] Pod-to-service communication works
- [ ] DNS resolution works: `kubectl run -it --rm debug --image=busybox --restart=Never -- nslookup kubernetes.default`
- [ ] External connectivity works (if required)
- [ ] Ingress gateway accessible from internet (if public)

### Security Tests
- [ ] Pods without resource limits are rejected
- [ ] Namespaces without required labels are rejected
- [ ] NodePort services are blocked
- [ ] Network policies are enforced
- [ ] IRSA works for service accounts
- [ ] Secrets are encrypted at rest

### Performance Tests
- [ ] Node resource utilization is acceptable
- [ ] Pod startup times are reasonable
- [ ] Network latency is acceptable
- [ ] Storage I/O performance meets requirements

### High Availability Tests
- [ ] Pods are distributed across AZs
- [ ] Pod disruption budgets are configured
- [ ] Simulate node failure and verify recovery
- [ ] Verify cluster autoscaler responds to load

## Documentation

- [ ] Document cluster configuration
- [ ] Document custom policies and rules
- [ ] Document IRSA roles and permissions
- [ ] Create runbooks for common operations
- [ ] Document disaster recovery procedures
- [ ] Create architecture diagrams
- [ ] Document monitoring and alerting setup

## Handover

### Knowledge Transfer
- [ ] Train team on cluster operations
- [ ] Review security policies and procedures
- [ ] Demonstrate monitoring and troubleshooting
- [ ] Review backup and disaster recovery
- [ ] Share access credentials securely

### Access Management
- [ ] Configure IAM users/roles for team members
- [ ] Update aws-auth ConfigMap with team access
- [ ] Set up RBAC roles and bindings
- [ ] Document access procedures
- [ ] Enable MFA for privileged access

### Operational Readiness
- [ ] On-call procedures documented
- [ ] Escalation paths defined
- [ ] Monitoring dashboards created
- [ ] Alert thresholds configured
- [ ] Incident response plan documented

## Production Readiness (Additional for Production)

### Security Hardening
- [ ] Private EKS endpoint only (no public access)
- [ ] Restrict public endpoint CIDR blocks (if public access needed)
- [ ] Enable AWS GuardDuty
- [ ] Enable AWS Security Hub
- [ ] Configure AWS Config rules
- [ ] Implement pod security standards
- [ ] Enable audit logging
- [ ] Configure log retention policies

### Compliance
- [ ] Review compliance requirements (SOC2, HIPAA, PCI-DSS, etc.)
- [ ] Implement required controls
- [ ] Document compliance measures
- [ ] Schedule compliance audits

### Performance Optimization
- [ ] Right-size node instances
- [ ] Configure resource quotas per namespace
- [ ] Implement horizontal pod autoscaling
- [ ] Configure cluster autoscaler properly
- [ ] Optimize container images
- [ ] Implement caching strategies

### Cost Optimization
- [ ] Review and optimize instance types
- [ ] Consider Spot instances for non-critical workloads
- [ ] Implement resource quotas
- [ ] Set up cost allocation tags
- [ ] Configure budget alerts
- [ ] Review and optimize storage usage

### Disaster Recovery
- [ ] Document RTO and RPO requirements
- [ ] Test backup restoration
- [ ] Document failover procedures
- [ ] Test disaster recovery plan
- [ ] Configure cross-region replication (if required)

## Sign-Off

### Technical Sign-Off
- [ ] Infrastructure team approval
- [ ] Security team approval
- [ ] Network team approval
- [ ] Application team approval

### Management Sign-Off
- [ ] Budget approved
- [ ] Timeline approved
- [ ] Risk assessment completed
- [ ] Go-live approval obtained

## Post-Production

### Day 1
- [ ] Monitor cluster health closely
- [ ] Watch for any errors or warnings
- [ ] Verify all applications are functioning
- [ ] Check performance metrics
- [ ] Review logs for issues

### Week 1
- [ ] Review resource utilization
- [ ] Optimize based on actual usage
- [ ] Address any issues that arose
- [ ] Gather feedback from users
- [ ] Update documentation as needed

### Month 1
- [ ] Review security posture
- [ ] Analyze costs and optimize
- [ ] Review and update policies
- [ ] Plan for upgrades and improvements
- [ ] Conduct lessons learned session

## Maintenance Schedule

### Weekly
- [ ] Review cluster health
- [ ] Check for security updates
- [ ] Review cost reports
- [ ] Check backup status

### Monthly
- [ ] Review and update policies
- [ ] Analyze performance trends
- [ ] Review capacity planning
- [ ] Update documentation
- [ ] Test disaster recovery

### Quarterly
- [ ] Plan cluster upgrades
- [ ] Review security posture
- [ ] Conduct security audit
- [ ] Review and optimize costs
- [ ] Update runbooks

## Notes

Use this section to track deployment-specific notes, issues encountered, and resolutions:

```
Date: ___________
Deployed by: ___________
Cluster Name: ___________
Region: ___________
Environment: ___________

Issues Encountered:
1. 
2. 
3. 

Resolutions:
1. 
2. 
3. 

Additional Notes:


```
