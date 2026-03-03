# Troubleshooting Guide

Common issues and their solutions for the EKS cluster.

## Table of Contents

- [Cluster Access Issues](#cluster-access-issues)
- [Node Issues](#node-issues)
- [Pod Issues](#pod-issues)
- [Networking Issues](#networking-issues)
- [Cilium Issues](#cilium-issues)
- [Istio Issues](#istio-issues)
- [OPA Gatekeeper Issues](#opa-gatekeeper-issues)
- [Storage Issues](#storage-issues)
- [Performance Issues](#performance-issues)

## Cluster Access Issues

### Cannot Connect to Cluster

**Symptoms**: `kubectl` commands fail with connection errors

**Diagnosis**:
```bash
# Check AWS credentials
aws sts get-caller-identity

# Verify cluster exists
aws eks describe-cluster --name <cluster-name> --region <region>

# Check kubeconfig
kubectl config current-context
kubectl config view
```

**Solutions**:

1. Update kubeconfig:
```bash
aws eks update-kubeconfig --region <region> --name <cluster-name>
```

2. Verify IAM permissions:
```bash
# Check if your IAM user/role is in aws-auth ConfigMap
kubectl get configmap aws-auth -n kube-system -o yaml
```

3. Check security group rules:
```bash
# Ensure your IP is allowed if using public endpoint
aws eks describe-cluster --name <cluster-name> \
  --query 'cluster.resourcesVpcConfig.publicAccessCidrs'
```

### Authentication Errors

**Symptoms**: `error: You must be logged in to the server (Unauthorized)`

**Solutions**:

1. Verify IAM role/user has access:
```bash
# Add user to aws-auth ConfigMap
kubectl edit configmap aws-auth -n kube-system
```

Add entry:
```yaml
mapUsers:
  - userarn: arn:aws:iam::ACCOUNT_ID:user/USERNAME
    username: USERNAME
    groups:
      - system:masters
```

2. Check OIDC provider:
```bash
aws eks describe-cluster --name <cluster-name> \
  --query 'cluster.identity.oidc.issuer'
```

## Node Issues

### Nodes Not Joining Cluster

**Symptoms**: Nodes show in EC2 but not in `kubectl get nodes`

**Diagnosis**:
```bash
# Check node group status
aws eks describe-nodegroup \
  --cluster-name <cluster-name> \
  --nodegroup-name <nodegroup-name>

# Check Auto Scaling Group
aws autoscaling describe-auto-scaling-groups \
  --auto-scaling-group-names <asg-name>

# SSH to node (if possible) and check logs
sudo journalctl -u kubelet
```

**Solutions**:

1. Verify IAM role has required policies:
   - AmazonEKSWorkerNodePolicy
   - AmazonEKS_CNI_Policy (if not using Cilium)
   - AmazonEC2ContainerRegistryReadOnly

2. Check security groups allow communication

3. Verify subnet tags:
```bash
# Private subnets need this tag
kubernetes.io/cluster/<cluster-name> = shared
```

### Node NotReady Status

**Symptoms**: `kubectl get nodes` shows NotReady

**Diagnosis**:
```bash
# Describe node
kubectl describe node <node-name>

# Check node conditions
kubectl get node <node-name> -o jsonpath='{.status.conditions}'

# Check kubelet logs
kubectl logs -n kube-system <node-name>
```

**Solutions**:

1. Check disk pressure:
```bash
# Clean up unused images
kubectl exec -it <node-name> -- crictl rmi --prune
```

2. Check memory pressure:
```bash
# Identify memory-hungry pods
kubectl top pods --all-namespaces --sort-by=memory
```

3. Restart kubelet:
```bash
# SSH to node
sudo systemctl restart kubelet
```

### Node High CPU/Memory

**Diagnosis**:
```bash
# Check node metrics
kubectl top nodes

# Identify resource-hungry pods
kubectl top pods --all-namespaces --sort-by=cpu
kubectl top pods --all-namespaces --sort-by=memory
```

**Solutions**:

1. Scale down or optimize pods
2. Add more nodes
3. Use larger instance types
4. Implement resource quotas

## Pod Issues

### Pod Stuck in Pending

**Symptoms**: Pod remains in Pending state

**Diagnosis**:
```bash
# Check pod events
kubectl describe pod <pod-name> -n <namespace>

# Check pod status
kubectl get pod <pod-name> -n <namespace> -o yaml
```

**Common Causes and Solutions**:

1. **Insufficient Resources**:
```bash
# Check node capacity
kubectl describe nodes | grep -A 5 "Allocated resources"

# Solution: Add nodes or reduce resource requests
```

2. **Node Selector Mismatch**:
```yaml
# Verify node labels match pod nodeSelector
kubectl get nodes --show-labels
```

3. **Taints and Tolerations**:
```bash
# Check node taints
kubectl describe node <node-name> | grep Taints

# Add toleration to pod
tolerations:
  - key: "spot"
    operator: "Equal"
    value: "true"
    effect: "NoSchedule"
```

4. **PVC Not Bound**:
```bash
# Check PVC status
kubectl get pvc -n <namespace>

# Check storage class
kubectl get storageclass
```

### Pod CrashLoopBackOff

**Symptoms**: Pod repeatedly crashes and restarts

**Diagnosis**:
```bash
# Check pod logs
kubectl logs <pod-name> -n <namespace>
kubectl logs <pod-name> -n <namespace> --previous

# Check pod events
kubectl describe pod <pod-name> -n <namespace>
```

**Solutions**:

1. Fix application errors (check logs)
2. Verify environment variables and secrets
3. Check resource limits (OOMKilled)
4. Verify liveness/readiness probes

### Pod ImagePullBackOff

**Symptoms**: Cannot pull container image

**Diagnosis**:
```bash
# Check pod events
kubectl describe pod <pod-name> -n <namespace>
```

**Solutions**:

1. **Image doesn't exist**:
```bash
# Verify image name and tag
docker pull <image-name>
```

2. **Authentication required**:
```bash
# Create image pull secret
kubectl create secret docker-registry regcred \
  --docker-server=<registry> \
  --docker-username=<username> \
  --docker-password=<password>

# Add to pod spec
imagePullSecrets:
  - name: regcred
```

3. **ECR authentication**:
```bash
# Verify node IAM role has ECR permissions
# AmazonEC2ContainerRegistryReadOnly policy
```

## Networking Issues

### Cannot Reach Service

**Symptoms**: Pods cannot communicate with services

**Diagnosis**:
```bash
# Test DNS resolution
kubectl run -it --rm debug --image=busybox --restart=Never -- nslookup <service-name>

# Test service connectivity
kubectl run -it --rm debug --image=busybox --restart=Never -- wget -O- http://<service-name>

# Check service endpoints
kubectl get endpoints <service-name> -n <namespace>
```

**Solutions**:

1. **Service has no endpoints**:
```bash
# Check if pods match service selector
kubectl get pods -n <namespace> --show-labels
kubectl get service <service-name> -n <namespace> -o yaml
```

2. **Network policy blocking traffic**:
```bash
# List network policies
kubectl get networkpolicies -n <namespace>

# Temporarily remove policy to test
kubectl delete networkpolicy <policy-name> -n <namespace>
```

3. **DNS issues**:
```bash
# Check CoreDNS pods
kubectl get pods -n kube-system -l k8s-app=kube-dns

# Check CoreDNS logs
kubectl logs -n kube-system -l k8s-app=kube-dns
```

### External Traffic Not Reaching Pods

**Symptoms**: LoadBalancer service not accessible

**Diagnosis**:
```bash
# Check service status
kubectl get svc <service-name> -n <namespace>

# Check load balancer in AWS
aws elbv2 describe-load-balancers

# Check target health
aws elbv2 describe-target-health --target-group-arn <arn>
```

**Solutions**:

1. **Security groups**:
```bash
# Verify security groups allow traffic
# Check node security group rules
```

2. **Health checks failing**:
```bash
# Verify pod readiness probe
kubectl describe pod <pod-name> -n <namespace>
```

## Cilium Issues

### Cilium Pods Not Running

**Diagnosis**:
```bash
# Check Cilium pods
kubectl get pods -n kube-system -l k8s-app=cilium

# Check Cilium logs
kubectl logs -n kube-system -l k8s-app=cilium

# Check Cilium status
kubectl -n kube-system exec -it ds/cilium -- cilium status
```

**Solutions**:

1. **Kernel version incompatible**:
```bash
# Check kernel version (requires 4.9+)
uname -r
```

2. **Missing kernel modules**:
```bash
# Load required modules
modprobe ip_tables
modprobe iptable_nat
```

3. **Reinstall Cilium**:
```bash
helm uninstall cilium -n kube-system
terraform apply -var-file="environments/dev.tfvars"
```

### Network Connectivity Issues with Cilium

**Diagnosis**:
```bash
# Run connectivity test
kubectl -n kube-system exec -it ds/cilium -- cilium connectivity test

# Check Cilium endpoints
kubectl -n kube-system exec -it ds/cilium -- cilium endpoint list

# Check policy enforcement
kubectl -n kube-system exec -it ds/cilium -- cilium policy get
```

**Solutions**:

1. **Restart Cilium pods**:
```bash
kubectl rollout restart ds/cilium -n kube-system
```

2. **Check Hubble for dropped packets**:
```bash
kubectl -n kube-system exec -it ds/cilium -- hubble observe --verdict DROPPED
```

## Istio Issues

### Istio Pods Not Running

**Diagnosis**:
```bash
# Check Istio pods
kubectl get pods -n istio-system

# Check Istiod logs
kubectl logs -n istio-system -l app=istiod

# Verify installation
istioctl verify-install
```

**Solutions**:

1. **Reinstall Istio**:
```bash
helm uninstall istiod -n istio-system
terraform apply -var-file="environments/dev.tfvars"
```

### Sidecar Not Injected

**Symptoms**: Pods don't have Istio sidecar

**Diagnosis**:
```bash
# Check namespace label
kubectl get namespace <namespace> --show-labels

# Check injection status
kubectl get namespace <namespace> -o jsonpath='{.metadata.labels.istio-injection}'
```

**Solutions**:

1. **Enable injection**:
```bash
kubectl label namespace <namespace> istio-injection=enabled
```

2. **Restart pods**:
```bash
kubectl rollout restart deployment/<deployment-name> -n <namespace>
```

### mTLS Issues

**Diagnosis**:
```bash
# Check peer authentication
kubectl get peerauthentication --all-namespaces

# Check destination rules
kubectl get destinationrules --all-namespaces

# Analyze configuration
istioctl analyze
```

**Solutions**:

1. **Set mTLS mode**:
```yaml
apiVersion: security.istio.io/v1beta1
kind: PeerAuthentication
metadata:
  name: default
  namespace: istio-system
spec:
  mtls:
    mode: PERMISSIVE  # or STRICT
```

## OPA Gatekeeper Issues

### Gatekeeper Pods Not Running

**Diagnosis**:
```bash
# Check Gatekeeper pods
kubectl get pods -n gatekeeper-system

# Check logs
kubectl logs -n gatekeeper-system -l control-plane=controller-manager
kubectl logs -n gatekeeper-system -l control-plane=audit-controller
```

**Solutions**:

1. **Reinstall Gatekeeper**:
```bash
helm uninstall gatekeeper -n gatekeeper-system
terraform apply -var-file="environments/dev.tfvars"
```

### Policies Not Enforcing

**Diagnosis**:
```bash
# Check constraint templates
kubectl get constrainttemplates

# Check constraints
kubectl get constraints

# Check constraint status
kubectl describe <constraint-kind> <constraint-name>
```

**Solutions**:

1. **Verify webhook configuration**:
```bash
kubectl get validatingwebhookconfigurations
```

2. **Check namespace exclusions**:
```yaml
spec:
  match:
    excludedNamespaces:
      - kube-system
      - gatekeeper-system
```

### Audit Violations

**Diagnosis**:
```bash
# Check violations
kubectl get <constraint-kind> <constraint-name> -o yaml

# View audit logs
kubectl logs -n gatekeeper-system -l control-plane=audit-controller
```

**Solutions**:

1. Fix non-compliant resources
2. Update constraint parameters
3. Add exemptions if needed

## Storage Issues

### PVC Stuck in Pending

**Diagnosis**:
```bash
# Check PVC status
kubectl describe pvc <pvc-name> -n <namespace>

# Check storage class
kubectl get storageclass

# Check CSI driver pods
kubectl get pods -n kube-system -l app.kubernetes.io/name=aws-ebs-csi-driver
```

**Solutions**:

1. **Storage class doesn't exist**:
```bash
# Create storage class
kubectl apply -f - <<EOF
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: gp3
provisioner: ebs.csi.aws.com
parameters:
  type: gp3
EOF
```

2. **CSI driver not running**:
```bash
# Check CSI driver logs
kubectl logs -n kube-system -l app=ebs-csi-controller
```

3. **IAM permissions missing**:
```bash
# Verify EBS CSI driver IAM role
aws iam get-role --role-name <cluster-name>-ebs-csi-driver
```

### Volume Mount Failures

**Diagnosis**:
```bash
# Check pod events
kubectl describe pod <pod-name> -n <namespace>

# Check volume attachment
kubectl get volumeattachment
```

**Solutions**:

1. **Volume already attached to another node**:
```bash
# Delete pod to trigger reattachment
kubectl delete pod <pod-name> -n <namespace>
```

2. **AZ mismatch**:
```bash
# Ensure pod and volume are in same AZ
# Use topology-aware scheduling
```

## Performance Issues

### High Latency

**Diagnosis**:
```bash
# Check Istio metrics
kubectl port-forward -n istio-system svc/istiod 15014:15014
curl http://localhost:15014/metrics

# Check Hubble for slow requests
kubectl -n kube-system exec -it ds/cilium -- hubble observe --protocol http
```

**Solutions**:

1. Optimize application code
2. Add caching layer
3. Scale horizontally
4. Use CDN for static content

### Resource Exhaustion

**Diagnosis**:
```bash
# Check resource usage
kubectl top nodes
kubectl top pods --all-namespaces

# Check resource quotas
kubectl get resourcequota --all-namespaces
```

**Solutions**:

1. Implement resource limits
2. Use HPA for auto-scaling
3. Add more nodes
4. Optimize resource requests

## Getting Help

### Collect Diagnostic Information

```bash
# Cluster info
kubectl cluster-info dump > cluster-info.txt

# Node info
kubectl get nodes -o wide > nodes.txt

# Pod info
kubectl get pods --all-namespaces -o wide > pods.txt

# Events
kubectl get events --all-namespaces --sort-by='.lastTimestamp' > events.txt

# Logs
kubectl logs -n kube-system --tail=100 -l k8s-app=cilium > cilium-logs.txt
kubectl logs -n istio-system --tail=100 -l app=istiod > istio-logs.txt
```

### Support Channels

- AWS Support (if you have support plan)
- GitHub Issues for specific components
- Community Slack channels
- Stack Overflow

### Useful Commands

```bash
# Debug pod
kubectl run -it --rm debug --image=busybox --restart=Never -- sh

# Port forward
kubectl port-forward <pod-name> <local-port>:<pod-port>

# Execute command in pod
kubectl exec -it <pod-name> -- /bin/bash

# Copy files
kubectl cp <pod-name>:/path/to/file ./local-file

# Watch resources
kubectl get pods -w
```
