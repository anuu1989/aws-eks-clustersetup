# Environment Configurations

This directory contains environment-specific variable files for different deployment environments.

## Available Environments

### Development (`dev.tfvars`)
- **Purpose:** Development and testing
- **Cost:** ~$250-400/month
- **Features:** Essential features only
- **Nodes:** 2-3 t3.medium/large (spot instances)
- **NAT:** Single NAT gateway
- **Access:** Public endpoint enabled

### Staging (`staging.tfvars`)
- **Purpose:** Pre-production testing
- **Cost:** ~$400-600/month
- **Features:** Production-like setup
- **Nodes:** 3-4 t3.large (mixed on-demand/spot)
- **NAT:** NAT gateway per AZ
- **Access:** Public endpoint with restrictions

### Production (`prod.tfvars`)
- **Purpose:** Production workloads
- **Cost:** ~$800-1500/month
- **Features:** All production features
- **Nodes:** 5+ t3.xlarge/c5.2xlarge (on-demand)
- **NAT:** NAT gateway per AZ
- **Access:** Private endpoint only

## Usage

### Initialize with Environment

```bash
# Development
terraform init -backend-config=backend-config/dev.hcl
terraform plan -var-file=environments/dev.tfvars

# Staging
terraform init -backend-config=backend-config/staging.hcl
terraform plan -var-file=environments/staging.tfvars

# Production
terraform init -backend-config=backend-config/prod.hcl
terraform plan -var-file=environments/prod.tfvars
```

### Deploy Environment

```bash
# Development
terraform apply -var-file=environments/dev.tfvars

# Staging
terraform apply -var-file=environments/staging.tfvars

# Production
terraform apply -var-file=environments/prod.tfvars
```

## Customization

Copy an environment file and modify as needed:

```bash
cp environments/dev.tfvars terraform.tfvars
# Edit terraform.tfvars with your values
terraform apply
```

## Environment Comparison

| Feature | Dev | Staging | Prod |
|---------|-----|---------|------|
| Nodes | 2-3 | 3-4 | 5+ |
| Instance Type | t3.medium | t3.large | t3.xlarge+ |
| Spot Instances | Yes | Mixed | Limited |
| NAT Gateways | 1 | 3 | 3 |
| Public Access | Yes | Yes (restricted) | No |
| Cost/Month | $250-400 | $400-600 | $800-1500 |
