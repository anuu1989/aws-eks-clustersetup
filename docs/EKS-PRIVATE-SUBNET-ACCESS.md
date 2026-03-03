# EKS Private Subnet Access Troubleshooting

## Problem

kubectl cannot connect to the EKS cluster API when nodes are running in private subnets.

## Understanding EKS Endpoint Access

EKS clusters have two endpoint access modes:

### 1. Public Endpoint Access
- Cluster API is accessible from the internet
- kubectl connects via public endpoint
- Good for: Development, CI/CD pipelines, external access

### 2. Private Endpoint Access
- Cluster API only accessible from within VPC
- kubectl must be inside VPC or connected via VPN/Direct Connect
- Good for: Production security, internal-only access

### 3. Both (Recommended for Development)
- Public endpoint for external access (kubectl from laptop)
- Private endpoint for node-to-control-plane communication
- Best of both worlds

## Current Configuration

Your cluster is configured with **both** public and private access:

```hcl
cluster_endpoint_private_access      = true
cluster_endpoint_public_access       = true
cluster_endpoint_public_access_cidrs = ["0.0.0.0/0"]
```

## Troubleshooting Steps

### Step 1: Verify Cluster Endpoint Configuration

```bash
# Check cluster endpoint access
aws eks describe-cluster \
  --name eks-dev \
  --region ap-southeast-2 \
  --query 'cluster.resourcesVpcConfig.{PublicAccess:endpointPublicAccess,PrivateAccess:endpointPrivateAccess,PublicCIDRs:publicAccessCidrs,Endpoint:endpoint}' \
  --output table
```

Expected output:
```
---------------------------------------------------------
|                   DescribeCluster                     |
+----------------+--------------------------------------+
|    Endpoint    | https://XXXXX.gr7.ap-southeast-2... |
| PrivateAccess  |  True                                |
| PublicAccess   |  True                                |
+----------------+--------------------------------------+
||                    PublicCIDRs                      ||
|+----------------------------------------------------+|
||  0.0.0.0/0                                         ||
|+----------------------------------------------------+|
```

### Step 2: Test DNS Resolution

```bash
# Get cluster endpoint
CLUSTER_ENDPOINT=$(aws eks describe-cluster \
  --name eks-dev \
  --region ap-southeast-2 \
  --query 'cluster.endpoint' \
  --output text)

echo "Cluster Endpoint: $CLUSTER_ENDPOINT"

# Extract hostname
CLUSTER_HOST=$(echo $CLUSTER_ENDPOINT | sed 's|https://||' | sed 's|/.*||')

# Test DNS resolution
nslookup $CLUSTER_HOST

# Test connectivity
curl -k $CLUSTER_ENDPOINT/version
```

### Step 3: Check kubectl Configuration

```bash
# View current context
kubectl config current-context

# View cluster info
kubectl config view --minify

# Test connection
kubectl cluster-info

# Verbose connection test
kubectl get nodes -v=8
```

### Step 4: Update kubeconfig

```bash
# Remove old kubeconfig entry
kubectl config delete-context arn:aws:eks:ap-southeast-2:667114367509:cluster/eks-dev

# Re-add with correct endpoint
aws eks update-kubeconfig \
  --region ap-southeast-2 \
  --name eks-dev \
  --alias eks-dev

# Test connection
kubectl get nodes
```

## Common Issues and Solutions

### Issue 1: "Unable to connect to the server: dial tcp: lookup"

**Cause**: DNS resolution failing for cluster endpoint

**Solution**:
```bash
# Check DNS servers
cat /etc/resolv.conf

# Try using Google DNS temporarily
sudo networksetup -setdnsservers Wi-Fi 8.8.8.8 8.8.4.4

# Update kubeconfig
aws eks update-kubeconfig --region ap-southeast-2 --name eks-dev

# Test
kubectl get nodes
```

### Issue 2: "Unable to connect to the server: dial tcp: i/o timeout"

**Cause**: Firewall or security group blocking access

**Solution**:
```bash
# Check if public access is enabled
aws eks describe-cluster \
  --name eks-dev \
  --region ap-southeast-2 \
  --query 'cluster.resourcesVpcConfig.endpointPublicAccess'

# If false, enable it
aws eks update-cluster-config \
  --name eks-dev \
  --region ap-southeast-2 \
  --resources-vpc-config endpointPublicAccess=true

# Wait for update to complete (5-10 minutes)
aws eks describe-cluster \
  --name eks-dev \
  --region ap-southeast-2 \
  --query 'cluster.status'
```

### Issue 3: "Forbidden: User cannot list resource"

**Cause**: Authentication works but authorization fails

**Solution**: See `docs/EKS-ACCESS-TROUBLESHOOTING.md` for access entry configuration.

### Issue 4: kubectl Works from Some Networks but Not Others

**Cause**: Public access CIDR restrictions

**Solution**:
```bash
# Check current CIDR restrictions
aws eks describe-cluster \
  --name eks-dev \
  --region ap-southeast-2 \
  --query 'cluster.resourcesVpcConfig.publicAccessCidrs'

# Allow all (development only!)
aws eks update-cluster-config \
  --name eks-dev \
  --region ap-southeast-2 \
  --resources-vpc-config publicAccessCidrs=0.0.0.0/0

# Or restrict to your IP
MY_IP=$(curl -s ifconfig.me)
aws eks update-cluster-config \
  --name eks-dev \
  --region ap-southeast-2 \
  --resources-vpc-config publicAccessCidrs=${MY_IP}/32
```

## Accessing from Private Network

If you need to access the cluster from within the VPC (e.g., from a bastion host or VPN):

### Option 1: Bastion Host

```bash
# SSH to bastion host in public subnet
ssh -i key.pem ec2-user@bastion-ip

# Install kubectl on bastion
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
chmod +x kubectl
sudo mv kubectl /usr/local/bin/

# Install AWS CLI
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
sudo ./aws/install

# Configure AWS credentials
aws configure

# Update kubeconfig
aws eks update-kubeconfig --region ap-southeast-2 --name eks-dev

# Test
kubectl get nodes
```

### Option 2: VPN Connection

Set up AWS Client VPN or Site-to-Site VPN to access the VPC privately.

### Option 3: SSH Tunnel

```bash
# Create SSH tunnel through bastion
ssh -i key.pem -L 6443:CLUSTER_ENDPOINT:443 ec2-user@bastion-ip

# In another terminal, modify kubeconfig to use localhost:6443
kubectl config set-cluster eks-dev --server=https://localhost:6443

# Test
kubectl get nodes
```

## Terraform Configuration Options

### Option 1: Public Access Only (Development)

```hcl
cluster_endpoint_private_access      = false
cluster_endpoint_public_access       = true
cluster_endpoint_public_access_cidrs = ["0.0.0.0/0"]
```

**Pros**: Easy access from anywhere  
**Cons**: Less secure

### Option 2: Private Access Only (Production)

```hcl
cluster_endpoint_private_access      = true
cluster_endpoint_public_access       = false
```

**Pros**: Most secure  
**Cons**: Requires VPN/bastion for kubectl access

### Option 3: Both (Recommended)

```hcl
cluster_endpoint_private_access      = true
cluster_endpoint_public_access       = true
cluster_endpoint_public_access_cidrs = ["YOUR_OFFICE_IP/32"]
```

**Pros**: Secure + convenient  
**Cons**: Need to manage CIDR list

## Security Best Practices

### 1. Restrict Public Access CIDRs

```hcl
# In environments/dev.tfvars
cluster_endpoint_public_access_cidrs = [
  "1.2.3.4/32",      # Your office IP
  "5.6.7.8/32",      # VPN gateway
  "10.0.0.0/16"      # VPC CIDR (for internal access)
]
```

### 2. Use Private Access for Production

```hcl
# In environments/prod.tfvars
cluster_endpoint_private_access      = true
cluster_endpoint_public_access       = false  # Disable public access
```

### 3. Enable VPC Flow Logs

Monitor access to cluster endpoint:

```bash
# Create flow log
aws ec2 create-flow-logs \
  --resource-type VPC \
  --resource-ids vpc-xxxxx \
  --traffic-type ALL \
  --log-destination-type cloud-watch-logs \
  --log-group-name /aws/vpc/flowlogs
```

### 4. Use AWS PrivateLink

For accessing cluster from other VPCs or accounts:

```hcl
# Enable PrivateLink
cluster_endpoint_private_access = true

# Create VPC endpoint in other VPC
resource "aws_vpc_endpoint" "eks" {
  vpc_id            = var.other_vpc_id
  service_name      = "com.amazonaws.region.eks"
  vpc_endpoint_type = "Interface"
  # ...
}
```

## Verification Commands

```bash
# 1. Check cluster status
aws eks describe-cluster --name eks-dev --region ap-southeast-2 --query 'cluster.status'

# 2. Check endpoint configuration
aws eks describe-cluster --name eks-dev --region ap-southeast-2 \
  --query 'cluster.resourcesVpcConfig'

# 3. Test kubectl connection
kubectl cluster-info

# 4. Check nodes
kubectl get nodes

# 5. Check pods
kubectl get pods -A

# 6. Test DNS from within cluster
kubectl run -it --rm debug --image=busybox --restart=Never -- nslookup kubernetes.default

# 7. Check API server logs (if accessible)
kubectl logs -n kube-system -l component=kube-apiserver
```

## Quick Fix for Development

If you just need to get kubectl working quickly:

```bash
# 1. Ensure public access is enabled
aws eks update-cluster-config \
  --name eks-dev \
  --region ap-southeast-2 \
  --resources-vpc-config endpointPublicAccess=true,publicAccessCidrs=0.0.0.0/0

# 2. Wait for update (check status)
aws eks describe-cluster --name eks-dev --region ap-southeast-2 --query 'cluster.status'

# 3. Update kubeconfig
aws eks update-kubeconfig --region ap-southeast-2 --name eks-dev

# 4. Test
kubectl get nodes
```

## Monitoring and Logging

### Enable Control Plane Logging

```bash
# Enable all log types
aws eks update-cluster-config \
  --name eks-dev \
  --region ap-southeast-2 \
  --logging '{"clusterLogging":[{"types":["api","audit","authenticator","controllerManager","scheduler"],"enabled":true}]}'

# View logs in CloudWatch
aws logs tail /aws/eks/eks-dev/cluster --follow
```

### Check CloudTrail for API Calls

```bash
# Check recent EKS API calls
aws cloudtrail lookup-events \
  --lookup-attributes AttributeKey=ResourceType,AttributeValue=AWS::EKS::Cluster \
  --max-results 10
```

## Additional Resources

- [EKS Cluster Endpoint Access Control](https://docs.aws.amazon.com/eks/latest/userguide/cluster-endpoint.html)
- [EKS Security Best Practices](https://docs.aws.amazon.com/eks/latest/userguide/security-best-practices.html)
- [Troubleshooting EKS](https://docs.aws.amazon.com/eks/latest/userguide/troubleshooting.html)

---

**Current Configuration**: Public + Private Access  
**Recommended for Dev**: Keep both enabled  
**Recommended for Prod**: Private only with VPN/bastion access
