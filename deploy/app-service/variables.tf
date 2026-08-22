# Inputs, mirroring the params in main.bicep. Terraform creates the resource
# group too (Bicep deploys into one you make first), so it also takes a group
# name — the one extra input over the Bicep.

variable "name_prefix" {
  type        = string
  description = "Short prefix for resource names, e.g. \"campuxretail\". Lowercase, no spaces."
  validation {
    condition     = can(regex("^[a-z0-9]{3,20}$", var.name_prefix))
    error_message = "name_prefix must be 3-20 lowercase letters or digits."
  }
}

variable "resource_group_name" {
  type        = string
  description = "Resource group to create and hold everything."
  default     = "campux-retail-rg"
}

variable "location" {
  type        = string
  description = "Region for all resources."
  default     = "eastus"
}

variable "container_image" {
  type        = string
  description = "Image and tag the Web App runs, e.g. \"campux-retail:v1\" (from the registry this creates). Defaults to a placeholder for the first apply."
  default     = "mcr.microsoft.com/appsvc/staticsite:latest"
}

variable "pg_admin_login" {
  type        = string
  description = "Postgres administrator login."
  default     = "retailadmin"
}

variable "pg_admin_password" {
  type        = string
  description = "Postgres administrator password."
  sensitive   = true
}

variable "tags" {
  type        = map(string)
  description = "Tags applied to every resource. env/owner/costCenter are required if you land on a Keel landing zone — its policy denies untagged resources."
  default = {
    env        = "dev"
    owner      = "cloud-team"
    costCenter = "training"
  }
}
