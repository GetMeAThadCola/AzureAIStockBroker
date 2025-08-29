project_name = "aibroker"
environment  = "dev"
location     = "westus3"
tags         = { owner = "hunter", costcenter = "lab" }

postgres_admin_login    = "pgadmin"
postgres_admin_password = "" # leave blank to auto-generate (stored in Key Vault)

redis_sku_name = "Standard"
redis_capacity = 1
