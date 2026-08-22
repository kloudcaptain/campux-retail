# Campux Retail — AKS cluster infrastructure.
#
# Stands up an AKS cluster, a registry it pulls from with the kubelet's managed
# identity, a Log Analytics workspace wired to the cluster, and the Postgres +
# Key Vault the app needs. After apply, get credentials and apply the manifests
# in the parent folder. See ../../../docs/DEPLOY.md.
#
# Every resource carries `var.tags`, so this lands cleanly on a Keel landing zone
# whose policy denies untagged resources. Keep var.location inside the allowed
# regions too.

locals {
  acr_name    = lower("${var.name_prefix}aksacr")
  pg_name     = lower("${var.name_prefix}-aks-pg")
  kv_name     = lower("${var.name_prefix}-akskv")
  db_name     = "retail"
  conn_string = "postgresql://${var.pg_admin_login}:${var.pg_admin_password}@${local.pg_name}.postgres.database.azure.com:5432/${local.db_name}?sslmode=require"
}

data "azurerm_client_config" "current" {}

resource "azurerm_resource_group" "rg" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

# --- observability --------------------------------------------------------------

resource "azurerm_log_analytics_workspace" "logs" {
  name                = "${var.name_prefix}-aks-logs"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = var.tags
}

# --- registry -------------------------------------------------------------------

resource "azurerm_container_registry" "acr" {
  name                = local.acr_name
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "Basic"
  admin_enabled       = false
  tags                = var.tags
}

# --- cluster --------------------------------------------------------------------

resource "azurerm_kubernetes_cluster" "aks" {
  name                = "${var.name_prefix}-aks"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  dns_prefix          = "${var.name_prefix}aks"
  tags                = var.tags

  default_node_pool {
    name       = "system"
    node_count = var.node_count
    vm_size    = var.node_vm_size
  }

  identity {
    type = "SystemAssigned"
  }

  network_profile {
    network_plugin = "azure"
  }

  oms_agent {
    log_analytics_workspace_id = azurerm_log_analytics_workspace.logs.id
  }
}

# Let the cluster's kubelet pull from the registry with its managed identity —
# no image-pull secret, no registry password.
resource "azurerm_role_assignment" "acr_pull" {
  scope                = azurerm_container_registry.acr.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_kubernetes_cluster.aks.kubelet_identity[0].object_id
}

# --- database + secret ----------------------------------------------------------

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

resource "azurerm_postgresql_flexible_server_firewall_rule" "allow_azure" {
  name             = "AllowAzureServices"
  server_id        = azurerm_postgresql_flexible_server.pg.id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}

resource "azurerm_key_vault" "kv" {
  name                       = local.kv_name
  location                   = azurerm_resource_group.rg.location
  resource_group_name        = azurerm_resource_group.rg.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  tags                       = var.tags
}

# The connection string, ready for the Key Vault CSI driver (the secure path).
# The simple path reads it from the output below into a Kubernetes Secret.
resource "azurerm_key_vault_secret" "db_url" {
  name         = "database-url"
  value        = local.conn_string
  key_vault_id = azurerm_key_vault.kv.id
}
