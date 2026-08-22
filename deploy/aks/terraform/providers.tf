# Terraform for the AKS path. The manifests in ../ deploy the workload; this
# stands up the cluster infrastructure they land on — the AKS cluster itself, the
# registry it pulls from, and the database and vault the app needs. It is the
# IaC mirror of "click a cluster into existence", and it is self-contained so you
# can bring the whole AKS path up with one tool.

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
