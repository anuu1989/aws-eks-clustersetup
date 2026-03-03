# ArgoCD Access Guide

ArgoCD is deployed in the `argocd` namespace with a Network Load Balancer for team access.

## Configuration

- **Namespace**: `argocd`
- **Service Type**: LoadBalancer (AWS NLB)
- **Replicas**: 2 (with autoscaling 2-5)
- **High Availability**: Enabled

## Access Methods

### Method 1: LoadBalancer URL (Recommended for Team Access)

Once deployed, get the LoadBalancer URL:

```bash
# Get the LoadBalancer hostname
kubectl get svc argocd-server -n argocd -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'

# Example output:
# a1234567890abcdef-1234567890.ap-southeast-2.elb.amazonaws.com
```

Access ArgoCD at:
```
https://<loadbalancer-hostname>
```

**Note**: The LoadBalancer URL will be available 2-3 minutes after deployment.

### Method 2: Port Forward (Local Development)

For local access without LoadBalancer:

```bash
# Using Makefile
make argocd

# Or manually
kubectl port-forward -n argocd svc/argocd-server 8080:443

# Access at: https://localhost:8080
```

## Login Credentials

### Get Initial Admin Password

```bash
# Get the auto-generated admin password
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 -d
echo
```

### Default Credentials

- **Username**: `admin`
- **Password**: (from command above)

## First-Time Setup

### 1. Access ArgoCD UI

```bash
# Get LoadBalancer URL
export ARGOCD_URL=$(kubectl get svc argocd-server -n argocd \
  -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')

echo "ArgoCD URL: https://$ARGOCD_URL"
```

### 2. Login and Change Password

```bash
# Install ArgoCD CLI (optional but recommended)
brew install argocd

# Login via CLI
argocd login $ARGOCD_URL

# Change admin password
argocd account update-password
```

### 3. Add Git Repository

```bash
# Add your Git repository
argocd repo add https://github.com/your-org/your-repo \
  --username your-username \
  --password your-token

# Or via UI: Settings → Repositories → Connect Repo
```

### 4. Create First Application

```bash
# Create application via CLI
argocd app create my-app \
  --repo https://github.com/your-org/your-repo \
  --path kubernetes/manifests \
  --dest-server https://kubernetes.default.svc \
  --dest-namespace default

# Or via UI: Applications → New App
```

## Team Access Setup

### Option 1: Share LoadBalancer URL

Share the LoadBalancer URL with your team:

```bash
# Get URL
kubectl get svc argocd-server -n argocd

# Share with team
echo "ArgoCD: https://$(kubectl get svc argocd-server -n argocd \
  -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')"
```

### Option 2: Custom Domain (Recommended)

Set up a custom domain for easier access:

1. **Create Route53 Record**:
   ```bash
   # Get LoadBalancer hostname
   LB_HOST=$(kubectl get svc argocd-server -n argocd \
     -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
   
   # Create CNAME record in Route53
   # argocd.yourdomain.com → $LB_HOST
   ```

2. **Update ArgoCD Configuration**:
   ```bash
   # Update the domain in Terraform
   # Edit helm-gitops.tf:
   # domain = "argocd.yourdomain.com"
   ```

3. **Add SSL Certificate** (Optional):
   ```bash
   # Use cert-manager to get Let's Encrypt certificate
   # Or use ACM certificate with ALB
   ```

## User Management

### Create Additional Users

Edit ArgoCD ConfigMap:

```bash
kubectl edit configmap argocd-cm -n argocd
```

Add users:
```yaml
data:
  accounts.developer: apiKey, login
  accounts.viewer: login
```

### Set User Passwords

```bash
# Set password for new user
argocd account update-password \
  --account developer \
  --new-password <password>
```

### Configure RBAC

Edit RBAC ConfigMap:

```bash
kubectl edit configmap argocd-rbac-cm -n argocd
```

Add policies:
```yaml
data:
  policy.csv: |
    p, role:developer, applications, *, */*, allow
    p, role:viewer, applications, get, */*, allow
    g, developer, role:developer
    g, viewer, role:viewer
```

## SSO Integration (Optional)

### GitHub SSO

```yaml
# Add to argocd-cm ConfigMap
data:
  url: https://argocd.yourdomain.com
  dex.config: |
    connectors:
    - type: github
      id: github
      name: GitHub
      config:
        clientID: $GITHUB_CLIENT_ID
        clientSecret: $GITHUB_CLIENT_SECRET
        orgs:
        - name: your-org
```

### Google SSO

```yaml
# Add to argocd-cm ConfigMap
data:
  dex.config: |
    connectors:
    - type: oidc
      id: google
      name: Google
      config:
        issuer: https://accounts.google.com
        clientID: $GOOGLE_CLIENT_ID
        clientSecret: $GOOGLE_CLIENT_SECRET
```

## Security Best Practices

### 1. Change Default Password Immediately

```bash
argocd account update-password
```

### 2. Enable HTTPS Only

Already configured with `server.insecure = true` for LoadBalancer termination.

### 3. Restrict Access by IP (Optional)

Add to LoadBalancer annotations:
```yaml
service.beta.kubernetes.io/aws-load-balancer-source-ranges: "1.2.3.4/32,5.6.7.8/32"
```

### 4. Enable Audit Logging

```bash
kubectl edit configmap argocd-cm -n argocd
```

Add:
```yaml
data:
  server.rbac.log.enforce.enable: "true"
```

### 5. Regular Backups

```bash
# Backup ArgoCD configuration
kubectl get all -n argocd -o yaml > argocd-backup.yaml

# Backup applications
argocd app list -o yaml > argocd-apps-backup.yaml
```

## Monitoring

### Check ArgoCD Status

```bash
# Check pods
kubectl get pods -n argocd

# Check service
kubectl get svc argocd-server -n argocd

# Check logs
kubectl logs -n argocd -l app.kubernetes.io/name=argocd-server
```

### Prometheus Metrics

ArgoCD metrics are automatically scraped by Prometheus (if enabled):

```bash
# Access Grafana
make grafana

# Import ArgoCD dashboard
# Dashboard ID: 14584
```

## Troubleshooting

### LoadBalancer Not Getting External IP

```bash
# Check service events
kubectl describe svc argocd-server -n argocd

# Check AWS Load Balancer Controller logs
kubectl logs -n kube-system -l app.kubernetes.io/name=aws-load-balancer-controller
```

### Can't Login

```bash
# Reset admin password
kubectl -n argocd patch secret argocd-secret \
  -p '{"stringData": {"admin.password": ""}}'

# Restart ArgoCD server
kubectl rollout restart deployment argocd-server -n argocd

# Get new password
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 -d
```

### Application Sync Issues

```bash
# Check application status
argocd app get <app-name>

# Force sync
argocd app sync <app-name> --force

# Check repo connection
argocd repo list
```

## Quick Reference

```bash
# Get LoadBalancer URL
kubectl get svc argocd-server -n argocd

# Get admin password
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 -d

# List applications
argocd app list

# Sync application
argocd app sync <app-name>

# View application details
argocd app get <app-name>

# Delete application
argocd app delete <app-name>
```

## Resources

- [ArgoCD Documentation](https://argo-cd.readthedocs.io/)
- [ArgoCD Best Practices](https://argo-cd.readthedocs.io/en/stable/user-guide/best_practices/)
- [ArgoCD RBAC](https://argo-cd.readthedocs.io/en/stable/operator-manual/rbac/)

---

**Namespace**: `argocd`  
**Service Type**: LoadBalancer (AWS NLB)  
**Default User**: `admin`  
**High Availability**: Enabled (2 replicas)
