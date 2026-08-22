# The Terraform mirror of main.bicep. Same resources, same secure defaults, so
# you can deploy Campux Retail to App Service with whichever tool your team uses
# and compare them line for line. azurerm is pinned to the 4.x line; the backend
# is left to you (wire remote state in your own root config).

terraform {
  required_version = ">= 1.6.0"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}
}
