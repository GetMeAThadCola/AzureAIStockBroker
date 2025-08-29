# Azure AI Broker – Terraform/Bicep Starter (manual copy)

## Quick start
1. Copy `terraform.tfvars.example` → `terraform.tfvars` and edit:
   - `project_name = "aibroker"`
   - `environment  = "dev"`
   - `location     = "westus3"`
   - leave `postgres_admin_password = ""` to auto-generate and store in Key Vault.

2. Deploy:
```bash
cd infra/terraform
terraform init
terraform apply -auto-approve
