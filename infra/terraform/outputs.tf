output "resource_group" { value = azurerm_resource_group.rg.name }
output "key_vault_uri" { value = azurerm_key_vault.kv.vault_uri }
output "function_app_name" { value = azurerm_linux_function_app.func.name }
output "event_hubs_namespace" { value = azurerm_eventhub_namespace.ehns.name }
output "web_pubsub_endpoint" { value = azurerm_web_pubsub.wps.hostname }
output "postgres_fqdn" { value = azurerm_postgresql_flexible_server.pg.fqdn }
output "redis_hostname" { value = azurerm_redis_cache.redis.hostname }
output "static_website_url" { value = azurerm_storage_account.sa.primary_web_endpoint }

