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
  default     = "campux-retail-aks-rg"
}

variable "location" {
  type        = string
  description = "Region for all resources. Keep it inside your allowed regions if you land on a Keel landing zone."
  default     = "eastus"
}

variable "node_count" {
  type        = number
  description = "Number of nodes in the system node pool."
  default     = 2
}

variable "node_vm_size" {
  type        = string
  description = "VM size for the nodes."
  default     = "Standard_B2s"
}

variable "pg_admin_login" {
  type    = string
  default = "retailadmin"
}

variable "pg_admin_password" {
  type      = string
  sensitive = true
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
