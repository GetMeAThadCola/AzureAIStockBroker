locals {
  suffix      = lower(replace(var.project_name, "/[^a-zA-Z0-9]/", ""))
  name_prefix = "${var.project_name}-${var.environment}"
  tags        = merge(var.tags, { project = var.project_name, env = var.environment })
}

data "azurerm_client_config" "me" {}

# ---------------------------
# Resource Group
# ---------------------------
resource "azurerm_resource_group" "rg" {
  name     = "${local.name_prefix}-rg"
  location = var.location
  tags     = local.tags
}

# ---------------------------
# Storage (Functions/artifacts)
# ---------------------------
resource "random_string" "sa" {
  length  = 6
  upper   = false
  numeric = true
  special = false
}

resource "azurerm_storage_account" "sa" {
  name                     = replace("${local.suffix}${random_string.sa.result}sa", "/[^a-z0-9]/", "")
  resource_group_name      = azurerm_resource_group.rg.name
  location                 = azurerm_resource_group.rg.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  tags                     = local.tags
}

resource "azurerm_storage_account_static_website" "website" {
  storage_account_id = azurerm_storage_account.sa.id
  index_document     = "index.html"
  error_404_document = "index.html"
}

# ---------------------------
# Logs & Tracing
# ---------------------------
resource "azurerm_log_analytics_workspace" "law" {
  name                = "${local.name_prefix}-log"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_application_insights" "appi" {
  name                = "${local.name_prefix}-appi"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  application_type    = "web"
  workspace_id        = azurerm_log_analytics_workspace.law.id
  tags                = local.tags
}

# ---------------------------
# Key Vault
# ---------------------------
resource "random_string" "kv" {
  length  = 6
  upper   = false
  numeric = true
  special = false
}

resource "azurerm_key_vault" "kv" {
  name                          = "${replace(local.suffix, "/[^a-z0-9]/", "")}${random_string.kv.result}kv"
  location                      = azurerm_resource_group.rg.location
  resource_group_name           = azurerm_resource_group.rg.name
  tenant_id                     = data.azurerm_client_config.me.tenant_id
  sku_name                      = "standard"
  purge_protection_enabled      = true
  soft_delete_retention_days    = 7
  public_network_access_enabled = true
  tags                          = local.tags

  access_policy {
    tenant_id = data.azurerm_client_config.me.tenant_id
    object_id = data.azurerm_client_config.me.object_id

    secret_permissions = [
      "Get", "List", "Set", "Delete", "Purge", "Recover", "Backup", "Restore"
    ]
  }
}

# ---------------------------
# Event Hubs (ticks / orders / fills)
# ---------------------------
resource "azurerm_eventhub_namespace" "ehns" {
  name                = "${local.name_prefix}-ehns"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  sku                 = "Standard"
  capacity            = 1
  auto_inflate_enabled       = true
  maximum_throughput_units   = 2
  tags                = local.tags
}

resource "azurerm_eventhub" "ticks" {
  name                = "ticks"
  namespace_id        = azurerm_eventhub_namespace.ehns.id
  partition_count     = 4
  message_retention   = 1
}

resource "azurerm_eventhub" "orders" {
  name                = "orders"
  namespace_id        = azurerm_eventhub_namespace.ehns.id
  partition_count     = 2
  message_retention   = 1
}

resource "azurerm_eventhub" "fills" {
  name                = "fills"
  namespace_id        = azurerm_eventhub_namespace.ehns.id
  partition_count     = 2
  message_retention   = 1
}

# ---------------------------
# Web PubSub (WebSockets to frontend)
# ---------------------------
resource "azurerm_web_pubsub" "wps" {
  name                = "${local.name_prefix}-wps"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "Standard_S1"
  capacity            = 1
  tags                = local.tags
}

# ---------------------------
# Redis (feature cache)
# ---------------------------
resource "azurerm_redis_cache" "redis" {
  name                 = "${local.name_prefix}-redis"
  location             = azurerm_resource_group.rg.location
  resource_group_name  = azurerm_resource_group.rg.name
  capacity             = var.redis_capacity
  family               = var.redis_sku_name == "Premium" ? "P" : "C"
  sku_name             = var.redis_sku_name
  non_ssl_port_enabled = false
  minimum_tls_version  = "1.2"
  tags                 = local.tags
}

# ---------------------------
# Postgres Flexible Server
# ---------------------------
resource "random_password" "pgpwd" {
  length           = 20
  special          = true
  override_special = "!@#%^*()-_=+[]{}"
}

resource "azurerm_postgresql_flexible_server" "pg" {
  name                = "${local.name_prefix}-pg"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  zone                = 1

  # NOTE: azurerm v4 uses this sku_name format for Burstable:
  #   "B_Standard_B1ms"
  # (General Purpose example would be "GP_Standard_D2s_v3")
  sku_name   = "B_Standard_B1ms"
  version    = "16"
  storage_mb = 32768

  administrator_login    = var.postgres_admin_login
  administrator_password = var.postgres_admin_password != "" ? var.postgres_admin_password : random_password.pgpwd.result

  # azurerm v4+: backup/network settings are top-level
  backup_retention_days        = 7
  geo_redundant_backup_enabled = false
  public_network_access_enabled = true

  # Omit high_availability block to keep HA disabled on v4

  tags = local.tags
}

resource "azurerm_postgresql_flexible_server_database" "db" {
  name      = "broker"
  server_id = azurerm_postgresql_flexible_server.pg.id
  collation = "en_US.utf8"
  charset   = "utf8"
}

# Dev-only: open firewall to all IPs for quick start
resource "azurerm_postgresql_flexible_server_firewall_rule" "dev_allow_all" {
  count     = var.environment == "dev" && var.client_ip == "" ? 1 : 0
  name      = "allow-all-dev"
  server_id = azurerm_postgresql_flexible_server.pg.id

  start_ip_address = "0.0.0.0"
  end_ip_address   = "255.255.255.255"
}

resource "azurerm_postgresql_flexible_server_firewall_rule" "client_ip" {
  count     = var.client_ip != "" ? 1 : 0
  name      = "allow-client-ip"
  server_id = azurerm_postgresql_flexible_server.pg.id

  start_ip_address = var.client_ip
  end_ip_address   = var.client_ip
}

# Store generated PG admin password in Key Vault
resource "azurerm_key_vault_secret" "pg_password" {
  name         = "postgres-admin-password"
  value        = azurerm_postgresql_flexible_server.pg.administrator_password
  key_vault_id = azurerm_key_vault.kv.id
}

resource "azurerm_key_vault_secret" "wps_connection" {
  name         = "webpubsub-connection-string"
  value        = azurerm_web_pubsub.wps.primary_connection_string
  key_vault_id = azurerm_key_vault.kv.id
}

resource "azurerm_key_vault_secret" "eventhub_connection" {
  name         = "eventhub-connection-string"
  value        = azurerm_eventhub_namespace.ehns.default_primary_connection_string
  key_vault_id = azurerm_key_vault.kv.id
}

resource "azurerm_key_vault_secret" "redis_primary_key" {
  name         = "redis-primary-key"
  value        = azurerm_redis_cache.redis.primary_access_key
  key_vault_id = azurerm_key_vault.kv.id
}

resource "azurerm_key_vault_secret" "stripe_secret_key" {
  count        = var.stripe_secret_key != "" ? 1 : 0
  name         = "stripe-secret-key"
  value        = var.stripe_secret_key
  key_vault_id = azurerm_key_vault.kv.id
}

resource "azurerm_key_vault_secret" "stripe_webhook_secret" {
  count        = var.stripe_webhook_secret != "" ? 1 : 0
  name         = "stripe-webhook-secret"
  value        = var.stripe_webhook_secret
  key_vault_id = azurerm_key_vault.kv.id
}

# ---------------------------
# Function App (Elastic Premium)
# ---------------------------
resource "azurerm_service_plan" "plan" {
  name                = "${local.name_prefix}-plan"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  os_type             = "Linux"
  sku_name            = "EP1"
  tags                = local.tags
}

resource "azurerm_linux_function_app" "func" {
  name                        = "${local.name_prefix}-func"
  resource_group_name         = azurerm_resource_group.rg.name
  location                    = azurerm_resource_group.rg.location
  service_plan_id             = azurerm_service_plan.plan.id
  storage_account_name        = azurerm_storage_account.sa.name
  storage_account_access_key  = azurerm_storage_account.sa.primary_access_key
  functions_extension_version = var.function_runtime_version

  app_settings = {
    "FUNCTIONS_WORKER_RUNTIME"              = "python"
    "AzureWebJobsStorage"                   = azurerm_storage_account.sa.primary_connection_string
    "APPINSIGHTS_INSTRUMENTATIONKEY"        = azurerm_application_insights.appi.instrumentation_key
    "APPLICATIONINSIGHTS_CONNECTION_STRING" = azurerm_application_insights.appi.connection_string

    "EVENTHUB_NAMESPACE" = azurerm_eventhub_namespace.ehns.name
    "EVENTHUB_CONNECTION_STRING" = "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault.kv.vault_uri}secrets/${azurerm_key_vault_secret.eventhub_connection.name})"
    "EVENTHUB_TICKS"     = azurerm_eventhub.ticks.name
    "EVENTHUB_ORDERS"    = azurerm_eventhub.orders.name
    "EVENTHUB_FILLS"     = azurerm_eventhub.fills.name

    "REDIS_HOSTNAME"    = azurerm_redis_cache.redis.hostname
    "REDIS_PRIMARY_KEY" = "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault.kv.vault_uri}secrets/${azurerm_key_vault_secret.redis_primary_key.name})"
    "REDIS_SSL_PORT"    = 6380

    "POSTGRES_HOST"                 = azurerm_postgresql_flexible_server.pg.fqdn
    "POSTGRES_DB"                   = azurerm_postgresql_flexible_server_database.db.name
    "POSTGRES_USER"                 = azurerm_postgresql_flexible_server.pg.administrator_login
    "POSTGRES_PASSWORD"             = "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault.kv.vault_uri}secrets/${azurerm_key_vault_secret.pg_password.name})"

    "KEY_VAULT_URI" = azurerm_key_vault.kv.vault_uri
    "WEBPUBSUB_CONNECTION_STRING" = "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault.kv.vault_uri}secrets/${azurerm_key_vault_secret.wps_connection.name})"
    "WEBPUBSUB_HUB"               = "live"

    "WEBSITES_ENABLE_APP_SERVICE_STORAGE" = "false"
    "WEBSITE_RUN_FROM_PACKAGE"            = "0"
    "SCM_DO_BUILD_DURING_DEPLOYMENT"      = "1"
    "ENABLE_ORYX_BUILD"                   = "true"

    # Optional Stripe settings (become active when secrets exist)
    "STRIPE_SECRET_KEY"      = var.stripe_secret_key != "" ? "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault.kv.vault_uri}secrets/stripe-secret-key)" : ""
    "STRIPE_WEBHOOK_SECRET"  = var.stripe_webhook_secret != "" ? "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault.kv.vault_uri}secrets/stripe-webhook-secret)" : ""
  }

  site_config {
    application_stack {
      python_version = "3.10"
    }
    health_check_path                   = "/api/health"
    health_check_eviction_time_in_min   = 10
    minimum_tls_version       = "1.2"
    ftps_state                = "Disabled"
  }

  identity {
    type = "SystemAssigned"
  }

  tags = local.tags
}

# Allow the Function App to read Key Vault secrets
resource "azurerm_key_vault_access_policy" "func_kv" {
  key_vault_id = azurerm_key_vault.kv.id
  tenant_id    = data.azurerm_client_config.me.tenant_id
  object_id    = azurerm_linux_function_app.func.identity[0].principal_id

  secret_permissions = ["Get", "List"]
}
