.PHONY: help init plan apply destroy validate fmt clean setup-backend update-backend-config backup-state restore-state

# Variables
ENV ?= dev
REGION ?= ap-southeast-2
TFVARS_FILE = environments/$(ENV).tfvars
BACKEND_CONFIG = backend-config/$(ENV).hcl

# Get AWS Account ID
AWS_ACCOUNT_ID := $(shell aws sts get-caller-identity --query Account --output text 2>/dev/null)
BUCKET_NAME = eks-terraform-state-$(AWS_ACCOUNT_ID)-$(ENV)

help: ## Show this help message
	@echo '╔════════════════════════════════════════════════════════════════╗'
	@echo '║          EKS Cluster Infrastructure - Makefile Help           ║'
	@echo '╚════════════════════════════════════════════════════════════════╝'
	@echo ''
	@echo 'Usage: make [target] ENV=[dev|staging|prod] REGION=[aws-region]'
	@echo ''
	@echo 'Available targets:'
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-30s\033[0m %s\n", $$1, $$2}'
	@echo ''
	@echo 'Quick Start:'
	@echo '  1. make update-backend-config'
	@echo '  2. make setup-backend ENV=dev REGION=ap-southeast-2'
	@echo '  3. make init-backend ENV=dev'
	@echo '  4. make plan ENV=dev'
	@echo '  5. make apply ENV=dev'
	@echo ''
	@echo 'Current Configuration:'
	@echo '  Environment: $(ENV)'
	@echo '  Region:      $(REGION)'
	@echo '  AWS Account: $(AWS_ACCOUNT_ID)'
	@echo '  Bucket:      $(BUCKET_NAME)'
	@echo ''

# ============================================================================
# Backend Setup
# ============================================================================

update-backend-config: ## Update backend config files with AWS Account ID
	@echo "Updating backend configuration files..."
	./scripts/update-backend-config.sh

setup-backend: ## Set up S3 backend infrastructure (S3 + KMS, no DynamoDB)
	@echo "Setting up S3 backend for $(ENV) in $(REGION)..."
	@echo "Using S3 Native Locking (Terraform 1.9+) - No DynamoDB needed!"
	./scripts/setup-backend-s3-native.sh $(ENV) $(REGION)

setup-backend-all: ## Set up backend for all environments
	@echo "Setting up backends for all environments..."
	./scripts/update-backend-config.sh
	./scripts/setup-backend-s3-native.sh dev $(REGION)
	./scripts/setup-backend-s3-native.sh staging $(REGION)
	./scripts/setup-backend-s3-native.sh prod $(REGION)
	@echo "✓ All backends created successfully!"

check-backend: ## Check backend resources status
	@echo "Checking backend resources for $(ENV)..."
	@echo ""
	@echo "=== S3 Bucket ==="
	@aws s3 ls s3://$(BUCKET_NAME)/ --region $(REGION) 2>/dev/null && echo "✓ Bucket exists" || echo "✗ Bucket not found"
	@echo ""
	@echo "=== Bucket Versioning ==="
	@aws s3api get-bucket-versioning --bucket $(BUCKET_NAME) --region $(REGION) 2>/dev/null || echo "✗ Cannot check versioning"
	@echo ""
	@echo "=== KMS Key ==="
	@aws kms describe-key --key-id alias/terraform-state-key-$(ENV) --region $(REGION) --query 'KeyMetadata.[KeyId,KeyState,Enabled]' --output table 2>/dev/null || echo "✗ Key not found"
	@echo ""
	@echo "=== State File ==="
	@aws s3 ls s3://$(BUCKET_NAME)/eks-cluster/$(ENV)/ --region $(REGION) 2>/dev/null || echo "✗ No state file yet"

list-state-versions: ## List all state file versions in S3
	@echo "Listing state versions for $(ENV)..."
	@aws s3api list-object-versions \
		--bucket $(BUCKET_NAME) \
		--prefix eks-cluster/$(ENV)/terraform.tfstate \
		--region $(REGION) \
		--query 'Versions[*].[VersionId,LastModified,Size,IsLatest]' \
		--output table 2>/dev/null || echo "No versions found"

# ============================================================================
# Terraform Initialization
# ============================================================================

init: ## Initialize Terraform (without backend)
	@echo "Initializing Terraform without backend..."
	terraform init

init-backend: ## Initialize Terraform with backend
	@echo "Initializing Terraform with backend for $(ENV)..."
	@if [ ! -f $(BACKEND_CONFIG) ]; then \
		echo "Error: Backend config file not found: $(BACKEND_CONFIG)"; \
		exit 1; \
	fi
	terraform init -backend-config=$(BACKEND_CONFIG)

init-migrate: ## Initialize and migrate state to backend
	@echo "Migrating state to backend for $(ENV)..."
	terraform init -migrate-state -backend-config=$(BACKEND_CONFIG)

reconfigure: ## Reconfigure backend
	@echo "Reconfiguring backend for $(ENV)..."
	terraform init -reconfigure -backend-config=$(BACKEND_CONFIG)

# ============================================================================
# Terraform Operations
# ============================================================================

validate: ## Validate Terraform configuration
	@echo "Validating Terraform configuration..."
	terraform validate
	terraform fmt -check -recursive

fmt: ## Format Terraform files
	@echo "Formatting Terraform files..."
	terraform fmt -recursive

plan: ## Create Terraform plan
	@echo "Creating Terraform plan for $(ENV)..."
	terraform plan -var-file="$(TFVARS_FILE)" -out=tfplan

apply: ## Apply Terraform configuration
	@echo "Applying Terraform configuration for $(ENV)..."
	terraform apply -var-file="$(TFVARS_FILE)"

apply-auto: ## Apply Terraform configuration without confirmation
	@echo "Auto-applying Terraform configuration for $(ENV)..."
	terraform apply -var-file="$(TFVARS_FILE)" -auto-approve

destroy: ## Destroy infrastructure
	@echo "Destroying infrastructure for $(ENV)..."
	terraform destroy -var-file="$(TFVARS_FILE)"

destroy-auto: ## Destroy infrastructure without confirmation
	@echo "Auto-destroying infrastructure for $(ENV)..."
	terraform destroy -var-file="$(TFVARS_FILE)" -auto-approve

clean: ## Clean Terraform files
	@echo "Cleaning Terraform files..."
	rm -rf .terraform/
	rm -f .terraform.lock.hcl
	rm -f tfplan
	rm -f terraform.tfstate*
	@echo "✓ Cleaned"

# ============================================================================
# State Management
# ============================================================================

backup-state: ## Backup Terraform state
	@echo "Creating backup of $(ENV) state..."
	@./scripts/backup-state.sh $(ENV) $(REGION)

restore-state: ## Restore Terraform state (requires SOURCE variable)
	@if [ -z "$(SOURCE)" ]; then \
		echo "Error: SOURCE variable is required"; \
		echo "Usage: make restore-state ENV=dev SOURCE=<file-or-version-id>"; \
		exit 1; \
	fi
	@./scripts/restore-state.sh $(ENV) $(REGION) $(SOURCE)

show-state: ## Show current Terraform state
	terraform state list

pull-state: ## Pull remote state to local
	terraform state pull > terraform.tfstate.backup

# ============================================================================
# Kubernetes Operations
# ============================================================================

kubeconfig: ## Update kubeconfig
	@CLUSTER_NAME=$$(terraform output -raw cluster_name 2>/dev/null || echo "eks-$(ENV)-cluster"); \
	REGION=$$(terraform output -raw region 2>/dev/null || echo "$(REGION)"); \
	echo "Updating kubeconfig for cluster: $$CLUSTER_NAME in $$REGION"; \
	aws eks update-kubeconfig --region $$REGION --name $$CLUSTER_NAME

cluster-info: ## Show cluster information
	@echo "=== Cluster Info ==="
	kubectl cluster-info
	@echo ""
	@echo "=== Nodes ==="
	kubectl get nodes -o wide
	@echo ""
	@echo "=== Namespaces ==="
	kubectl get namespaces
	@echo ""
	@echo "=== System Pods ==="
	kubectl get pods -n kube-system

get-outputs: ## Show Terraform outputs
	terraform output

# ============================================================================
# Component Verification
# ============================================================================

verify-cilium: ## Verify Cilium installation
	@echo "Verifying Cilium..."
	kubectl -n kube-system exec -it ds/cilium -- cilium status

verify-istio: ## Verify Istio installation
	@echo "Verifying Istio..."
	istioctl verify-install
	kubectl get pods -n istio-system

verify-opa: ## Verify OPA Gatekeeper installation
	@echo "Verifying OPA Gatekeeper..."
	kubectl get pods -n gatekeeper-system
	kubectl get constrainttemplates

verify-all: ## Verify all components
	@echo "Verifying all components..."
	@echo ""
	@echo "=== Cilium ==="
	@kubectl get pods -n kube-system -l k8s-app=cilium
	@echo ""
	@echo "=== Istio ==="
	@kubectl get pods -n istio-system
	@echo ""
	@echo "=== OPA Gatekeeper ==="
	@kubectl get pods -n gatekeeper-system
	@echo ""
	@echo "=== Prometheus ==="
	@kubectl get pods -n monitoring
	@echo ""
	@echo "=== ArgoCD ==="
	@kubectl get pods -n argocd

# ============================================================================
# Policy Management
# ============================================================================

apply-policies: ## Apply OPA policies
	@echo "Applying OPA policies..."
	kubectl apply -f manifests/opa-policies/

apply-network-policies: ## Apply network policies
	@echo "Applying network policies..."
	kubectl apply -f manifests/network-policies/

apply-sample-operator: ## Apply sample operator CRD and example
	@echo "Applying sample operator..."
	kubectl apply -f manifests/sample-operator/crd.yaml
	kubectl apply -f manifests/sample-operator/example-cr.yaml

# ============================================================================
# Logs and Debugging
# ============================================================================

logs-cilium: ## Show Cilium logs
	kubectl logs -n kube-system -l k8s-app=cilium --tail=100

logs-istio: ## Show Istio logs
	kubectl logs -n istio-system -l app=istiod --tail=100

logs-opa: ## Show OPA Gatekeeper logs
	kubectl logs -n gatekeeper-system -l control-plane=controller-manager --tail=100

test-connectivity: ## Test cluster connectivity
	kubectl run -it --rm debug --image=busybox --restart=Never -- sh -c "nslookup kubernetes.default && echo 'DNS works!'"

# ============================================================================
# Dashboard Access
# ============================================================================

hubble-ui: ## Port forward Hubble UI
	@echo "Access Hubble UI at http://localhost:12000"
	kubectl port-forward -n kube-system svc/hubble-ui 12000:80

kiali-ui: ## Port forward Kiali UI
	@echo "Access Kiali at http://localhost:20001"
	kubectl port-forward -n istio-system svc/kiali-server 20001:20001

grafana: ## Port forward Grafana
	@echo "Access Grafana at http://localhost:3000"
	@echo "Default credentials: admin / changeme"
	kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80

argocd: ## Port forward ArgoCD
	@echo "Access ArgoCD at https://localhost:8080"
	@echo "Get password with: kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d"
	kubectl port-forward -n argocd svc/argocd-server 8080:443

kubecost: ## Port forward Kubecost
	@echo "Access Kubecost at http://localhost:9090"
	kubectl port-forward -n kubecost svc/kubecost-cost-analyzer 9090:9090

# ============================================================================
# Utilities
# ============================================================================

cost-estimate: ## Estimate infrastructure costs (requires infracost)
	@command -v infracost >/dev/null 2>&1 || { echo "infracost not installed. Visit https://www.infracost.io/docs/"; exit 1; }
	infracost breakdown --path . --terraform-var-file=$(TFVARS_FILE)

docs: ## Generate Terraform documentation (requires terraform-docs)
	@command -v terraform-docs >/dev/null 2>&1 || { echo "terraform-docs not installed. Visit https://terraform-docs.io/"; exit 1; }
	terraform-docs markdown table --output-file TERRAFORM.md .

security-scan: ## Run security scan (requires tfsec)
	@command -v tfsec >/dev/null 2>&1 || { echo "tfsec not installed. Visit https://github.com/aquasecurity/tfsec"; exit 1; }
	tfsec .

upgrade-cluster: ## Upgrade cluster (update version in tfvars first)
	@echo "WARNING: This will upgrade the cluster. Make sure you've updated cluster_version in $(TFVARS_FILE)"
	@read -p "Continue? [y/N] " -n 1 -r; \
	echo; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		terraform apply -var-file="$(TFVARS_FILE)"; \
	fi

# ============================================================================
# Complete Workflows
# ============================================================================

deploy-new: ## Complete deployment workflow for new cluster
	@echo "Starting complete deployment workflow..."
	@echo ""
	@echo "Step 1: Updating backend configuration..."
	@make update-backend-config
	@echo ""
	@echo "Step 2: Setting up backend..."
	@make setup-backend ENV=$(ENV) REGION=$(REGION)
	@echo ""
	@echo "Step 3: Initializing Terraform..."
	@make init-backend ENV=$(ENV)
	@echo ""
	@echo "Step 4: Planning deployment..."
	@make plan ENV=$(ENV)
	@echo ""
	@echo "Ready to apply! Run: make apply ENV=$(ENV)"

deploy-complete: ## Deploy everything (use with caution)
	@echo "Deploying complete infrastructure for $(ENV)..."
	@make update-backend-config
	@make setup-backend ENV=$(ENV) REGION=$(REGION)
	@make init-backend ENV=$(ENV)
	@make apply-auto ENV=$(ENV)
	@make kubeconfig ENV=$(ENV)
	@echo ""
	@echo "✓ Deployment complete!"
	@echo ""
	@echo "Next steps:"
	@echo "  1. Verify components: make verify-all"
	@echo "  2. Access Grafana: make grafana"
	@echo "  3. Access ArgoCD: make argocd"

destroy-complete: ## Destroy everything (use with extreme caution)
	@echo "WARNING: This will destroy all infrastructure for $(ENV)!"
	@read -p "Are you absolutely sure? Type 'yes' to continue: " confirm; \
	if [ "$$confirm" = "yes" ]; then \
		make destroy-auto ENV=$(ENV); \
		echo "Infrastructure destroyed. Backend bucket still exists."; \
		echo "To delete backend: aws s3 rb s3://$(BUCKET_NAME) --force"; \
	else \
		echo "Cancelled."; \
	fi
