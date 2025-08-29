variable "project_name" {
  description = "Short name"
  type        = string
}

variable "environment" {
  description = "env"
  type        = string
  default     = "dev"
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "westus3"
}

variable "tags" {
  description = "tags"
  type        = map(string)
  default     = {}
}

variable "subscription_id" {
  description = "Azure subscription ID (optional, derived from az login if empty)"
  type        = string
  default     = ""
}

variable "tenant_id" {
  description = "Azure tenant ID (optional, derived from az login if empty)"
  type        = string
  default     = ""
}

variable "postgres_admin_login" {
  type    = string
  default = "pgadmin"
}

variable "postgres_admin_password" {
  type      = string
  sensitive = true
}

variable "function_runtime_version" {
  type    = string
  default = "~4"
}

variable "redis_sku_name" {
  type    = string
  default = "Standard"
}

variable "redis_capacity" {
  type    = number
  default = 1
}

variable "client_ip" {
  description = "Client IPv4 to allow for Postgres (leave empty to skip)"
  type        = string
  default     = ""
}

variable "stripe_secret_key" {
  description = "Stripe secret key (optional). If set, enables payment Functions."
  type        = string
  default     = ""
  sensitive   = true
}

variable "stripe_webhook_secret" {
  description = "Stripe webhook signing secret (optional)"
  type        = string
  default     = ""
  sensitive   = true
}
