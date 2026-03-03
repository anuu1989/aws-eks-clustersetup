# Sample Kubernetes Operator

A production-ready Kubernetes operator written in Go using the Operator SDK and controller-runtime framework.

## Overview

This operator manages `SampleResource` custom resources, automatically creating and managing Kubernetes Deployments and Services based on the CR specifications.

## Features

- ✅ Custom Resource Definition (CRD) for SampleResource
- ✅ Automatic Deployment creation and management
- ✅ Automatic Service creation
- ✅ Status reporting and conditions
- ✅ Finalizers for cleanup
- ✅ Leader election for high availability
- ✅ Health and readiness probes
- ✅ Prometheus metrics
- ✅ RBAC configuration
- ✅ Security best practices

## Architecture

```
┌─────────────────────────────────────────────────────────┐
│                  Sample Operator                        │
├─────────────────────────────────────────────────────────┤
│                                                         │
│  User creates SampleResource CR                         │
│           │                                             │
│           ▼                                             │
│  ┌─────────────────────────────────────────────────┐   │
│  │  Operator Controller                            │   │
│  │  - Watches SampleResource CRs                   │   │
│  │  - Reconciles desired state                     │   │
│  └─────────────────────────────────────────────────┘   │
│           │                                             │
│           ├──────────────┬──────────────┐               │
│           ▼              ▼              ▼               │
│  ┌──────────────┐ ┌──────────────┐ ┌──────────────┐   │
│  │ Deployment   │ │   Service    │ │   Status     │   │
│  │ (Created)    │ │  (Created)   │ │  (Updated)   │   │
│  └──────────────┘ └──────────────┘ └──────────────┘   │
└─────────────────────────────────────────────────────────┘
```

## Prerequisites

- Go 1.21+
- Docker
- kubectl
- Access to a Kubernetes cluster (EKS, minikube, kind, etc.)
- (Optional) kubebuilder for code generation

## Quick Start

### 1. Build the Operator

```bash
cd sample-operator

# Download dependencies
go mod download

# Build the binary
make build

# Run tests
make test
```

### 2. Build Docker Image

```bash
# Build image
make docker-build IMG=your-registry/sample-operator:v1.0.0

# Push to registry
make docker-push IMG=your-registry/sample-operator:v1.0.0
```

### 3. Deploy to Kubernetes

```bash
# Install CRDs
kubectl apply -f config/crd/bases/

# Create namespace
kubectl create namespace sample-operator-system

# Deploy RBAC
kubectl apply -f config/rbac/

# Deploy operator
kubectl apply -f config/manager/manager.yaml

# Verify deployment
kubectl get pods -n sample-operator-system
```

### 4. Create a Sample Resource

```bash
kubectl apply -f config/samples/sample_v1alpha1_sampleresource.yaml
```

## Project Structure

```
sample-operator/
├── api/
│   └── v1alpha1/
│       ├── groupversion_info.go      # API group version info
│       └── sampleresource_types.go   # CRD type definitions
├── controllers/
│   └── sampleresource_controller.go  # Reconciliation logic
├── config/
│   ├── crd/                          # CRD manifests
│   ├── rbac/                         # RBAC manifests
│   ├── manager/                      # Operator deployment
│   └── samples/                      # Example CRs
├── main.go                           # Entry point
├── Dockerfile                        # Container image
├── Makefile                          # Build automation
└── go.mod                            # Go dependencies
```

## Custom Resource Definition

### SampleResource Spec

```yaml
apiVersion: sample.example.com/v1alpha1
kind: SampleResource
metadata:
  name: example-app
spec:
  replicas: 3                    # Number of replicas (1-10)
  image: nginx:1.25-alpine       # Container image
  port: 80                       # Container port (optional, default: 8080)
  resources:                     # Resource requirements (optional)
    requests:
      cpu: "100m"
      memory: "128Mi"
    limits:
      cpu: "500m"
      memory: "512Mi"
  env:                           # Environment variables (optional)
    - name: ENVIRONMENT
      value: "production"
```

### SampleResource Status

```yaml
status:
  availableReplicas: 3           # Number of available replicas
  readyReplicas: 3               # Number of ready replicas
  phase: Running                 # Current phase
  conditions:                    # Detailed conditions
    - type: Ready
      status: "True"
      reason: Running
      message: "All replicas are available"
      lastTransitionTime: "2024-01-01T00:00:00Z"
```

## Development

### Running Locally

```bash
# Run against your current kubeconfig context
make run
```

### Generating Code

```bash
# Generate DeepCopy methods
make generate

# Generate CRD manifests
make manifests
```

### Testing

```bash
# Run unit tests
make test

# Run with coverage
go test ./... -coverprofile=coverage.out
go tool cover -html=coverage.out
```

## Deployment Options

### Option 1: Direct Deployment

```bash
# Apply all manifests
kubectl apply -f config/crd/bases/
kubectl apply -f config/rbac/
kubectl apply -f config/manager/manager.yaml
```

### Option 2: Using Kustomize

```bash
# Deploy with kustomize
kubectl apply -k config/default/
```

### Option 3: Using Helm (if chart is created)

```bash
helm install sample-operator ./charts/sample-operator
```

## Configuration

### Environment Variables

- `METRICS_BIND_ADDRESS`: Metrics server address (default: `:8080`)
- `HEALTH_PROBE_BIND_ADDRESS`: Health probe address (default: `:8081`)
- `LEADER_ELECT`: Enable leader election (default: `false`)

### Command Line Flags

```bash
./manager \
  --metrics-bind-address=:8080 \
  --health-probe-bind-address=:8081 \
  --leader-elect=true
```

## Monitoring

### Metrics

The operator exposes Prometheus metrics on port 8080:

```bash
# Port forward to access metrics
kubectl port-forward -n sample-operator-system \
  deployment/sample-operator-controller-manager 8080:8080

# View metrics
curl http://localhost:8080/metrics
```

### Health Checks

```bash
# Liveness probe
curl http://localhost:8081/healthz

# Readiness probe
curl http://localhost:8081/readyz
```

## Troubleshooting

### Operator Not Starting

```bash
# Check operator logs
kubectl logs -n sample-operator-system \
  deployment/sample-operator-controller-manager

# Check events
kubectl get events -n sample-operator-system
```

### CRD Not Found

```bash
# Verify CRD is installed
kubectl get crd sampleresources.sample.example.com

# Reinstall CRD
kubectl apply -f config/crd/bases/
```

### RBAC Issues

```bash
# Check service account
kubectl get sa -n sample-operator-system

# Check role binding
kubectl get clusterrolebinding sample-operator-manager-rolebinding

# Verify permissions
kubectl auth can-i create deployments \
  --as=system:serviceaccount:sample-operator-system:sample-operator-controller-manager
```

### Resource Not Reconciling

```bash
# Check resource status
kubectl get sampleresource example-app -o yaml

# Check controller logs
kubectl logs -n sample-operator-system \
  -l control-plane=controller-manager \
  --tail=100 -f
```

## Security

### RBAC

The operator uses least-privilege RBAC:
- ClusterRole for CRD and resource management
- ServiceAccount for operator identity
- ClusterRoleBinding to link them

### Pod Security

- Runs as non-root user (UID 65532)
- Read-only root filesystem
- Drops all capabilities
- No privilege escalation

### Network Policies

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: sample-operator-netpol
  namespace: sample-operator-system
spec:
  podSelector:
    matchLabels:
      control-plane: controller-manager
  policyTypes:
  - Ingress
  - Egress
  ingress:
  - from:
    - namespaceSelector: {}
    ports:
    - protocol: TCP
      port: 8080  # Metrics
    - protocol: TCP
      port: 8081  # Health
  egress:
  - to:
    - namespaceSelector: {}
  - to:
    - podSelector: {}
```

## Best Practices

### High Availability

- Run multiple replicas (2+)
- Enable leader election
- Use pod anti-affinity
- Set pod disruption budgets

### Resource Management

- Set resource requests and limits
- Use horizontal pod autoscaling
- Monitor resource usage

### Observability

- Enable structured logging
- Export Prometheus metrics
- Set up alerts
- Use distributed tracing

## Examples

### Basic Example

```yaml
apiVersion: sample.example.com/v1alpha1
kind: SampleResource
metadata:
  name: nginx-app
spec:
  replicas: 3
  image: nginx:1.25-alpine
  port: 80
```

### Advanced Example

```yaml
apiVersion: sample.example.com/v1alpha1
kind: SampleResource
metadata:
  name: webapp
spec:
  replicas: 5
  image: myapp:v1.0.0
  port: 8080
  resources:
    requests:
      cpu: "200m"
      memory: "256Mi"
    limits:
      cpu: "1000m"
      memory: "1Gi"
  env:
    - name: DATABASE_URL
      value: "postgres://db:5432/myapp"
    - name: LOG_LEVEL
      value: "info"
    - name: ENVIRONMENT
      value: "production"
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Run `make test`
6. Submit a pull request

## License

MIT License

## Support

- GitHub Issues: [Report bugs](https://github.com/example/sample-operator/issues)
- Documentation: [Full docs](https://github.com/example/sample-operator/docs)
- Slack: [Join community](https://slack.example.com)
