# Campux Retail on Azure App Service — the Terraform mirror of main.bicep.
#
# Same shape, same secure defaults: a registry pulled with managed identity, a
# Postgres database, a Key Vault holding the connection string, and a Web App for
# Containers that reads its config from the environment. Self-contained: no
# landing zone required.

locals {
  acr_name    = lower("${var.name_prefix}acr")
  pg_name     = lower("${var.name_prefix}-pg")
  kv_name     = lower("${var.name_prefix}-kv")
  db_name     = "retail"
  conn_string = "postgresql://${var.pg_admin_login}:${var.pg_admin_password}@${local.pg_name}.postgres.database.azure.com:5432/${local.db_name}?sslmode=require"
  image_name  = var.container_image
}

data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "rg" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

# --- observability --------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "logs" {
  name                = "${var.name_prefix}-logs"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = var.tags
}

resource "azurerm_application_insights" "ai" {
  name                = "${var.name_prefix}-ai"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  workspace_id        = azurerm_log_analytics_workspace.logs.id
  application_type    = "web"
  tags                = var.tags
}

# --- container registry ---------------------------------------------------------

resource "azurerm_container_registry" "acr" {
  name                = local.acr_name
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "Basic"
  admin_enabled       = false # pull with managed identity, not a shared password
  tags                = var.tags
}

# --- database -------------------------------------------------------------------

resource "azurerm_postgresql_flexible_server" "pg" {
  name                          = local.pg_name
  location                      = azurerm_resource_group.rg.location
  resource_group_name           = azurerm_resource_group.rg.name
  version                       = "16"
  administrator_login           = var.pg_admin_login
  administrator_password        = var.pg_admin_password
  sku_name                      = "B_Standard_B1ms"
  storage_mb                    = 32768
  backup_retention_days         = 7
  public_network_access_enabled = true # first-run simplicity; private endpoint is the upgrade
  zone                          = "1"
  tags                          = var.tags
}

resource "azurerm_postgresql_flexible_server_database" "db" {
  name      = local.db_name
  server_id = azurerm_postgresql_flexible_server.pg.id
}

# Let other Azure services (the Web App) reach the server. Remove this and add a
# private endpoint for the secure posture — see docs/DEPLOY.md.
resource "azurerm_postgresql_flexible_server_firewall_rule" "allow_azure" {
  name             = "AllowAzureServices"
  server_id        = azurerm_postgresql_flexible_server.pg.id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}

# --- secrets --------------------------------------------------------------------

resource "azurerm_key_vault" "kv" {
  name                       = local.kv_name
  location                   = azurerm_resource_group.rg.location
  resource_group_name        = azurerm_resource_group.rg.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true # grant access with roles, not access policies
  tags                       = var.tags
}

# The principal running Terraform needs to write this secret. With RBAC on the
# vault, that means it holds "Key Vault Secrets Officer" on the vault.
resource "azurerm_key_vault_secret" "db_url" {
  name         = "database-url"
  value        = local.conn_string
  key_vault_id = azurerm_key_vault.kv.id
}

# --- web app --------------------------------------------------------------------

resource "azurerm_service_plan" "plan" {
  name                = "${var.name_prefix}-plan"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  os_type             = "Linux"
  sku_name            = "B1"
  tags                = var.tags
}

resource "azurerm_linux_web_app" "web" {
  name                = "${var.name_prefix}-web"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  service_plan_id     = azurerm_service_plan.plan.id
  https_only          = true
  tags                = var.tags

  identity {
    type = "SystemAssigned"
  }

  site_config {
    always_on                               = true
    health_check_path                       = "/healthz"
    container_registry_use_managed_identity = true

    application_stack {
      docker_image_name   = local.image_name
      docker_registry_url = "https://${azurerm_container_registry.acr.login_server}"
    }
  }

  app_settings = {
    # The platform sets the port; the image reads it — same PORT as AKS and local.
    WEBSITES_PORT = "8000"
    PORT          = "8000"
    # Connection string resolved from Key Vault at runtime, never stored here.
    DATABASE_URL                          = "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault_secret.db_url.versionless_id})"
    APPLICATIONINSIGHTS_CONNECTION_STRING = azurerm_application_insights.ai.connection_string
  }
}

# --- access the app's identity needs --------------------------------------------

resource "azurerm_role_assignment" "kv_secrets_user" {
  scope                = azurerm_key_vault.kv.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_linux_web_app.web.identity[0].principal_id
}

resource "azurerm_role_assignment" "acr_pull" {
  scope                = azurerm_container_registry.acr.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_linux_web_app.web.identity[0].principal_id
}
