output "cluster_name" {
  value = azurerm_kubernetes_cluster.aks.name
}

output "resource_group" {
  value = azurerm_resource_group.rg.name
}

output "acr_login_server" {
  value = azurerm_container_registry.acr.login_server
}

output "key_vault_name" {
  value = azurerm_key_vault.kv.name
}

# The database connection, for the simple-path Kubernetes Secret. Read it with:
#   terraform output -raw database_url
output "database_url" {
  value     = local.conn_string
  sensitive = true
}

# Get kubectl credentials with:
#   az aks get-credentials -g <resource_group> -n <cluster_name>
output "get_credentials_command" {
  value = "az aks get-credentials -g ${azurerm_resource_group.rg.name} -n ${azurerm_kubernetes_cluster.aks.name}"
}
