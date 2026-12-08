terraform {
  required_version = ">= 1.5.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }

    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.0"
    }
  }
}

provider "azurerm" {
  features {}
}

provider "azapi" {}

# ---------------------------------------------------------------------------
# Variables
# ---------------------------------------------------------------------------

variable "resource_group_name" {
  description = "Resource group that holds the SQL server."
  type        = string
  default     = "Decemberth"
}

variable "location" {
  description = "Azure region, e.g. eastus2."
  type        = string
}

variable "sql_server_name" {
  description = "Logical SQL server name (becomes <name>.database.windows.net)."
  type        = string
  default     = "thirtyonene"
}

variable "database_name" {
  description = "Warehouse database that Fivetran loads and dbt builds in."
  type        = string
  default     = "frames_progress"
}

variable "sql_admin_login" {
  description = "SQL admin login for the server."
  type        = string
}

variable "sql_admin_password" {
  description = "SQL admin password. Pass via TF_VAR_sql_admin_password, never commit it."
  type        = string
  sensitive   = true
}

variable "firewall_ips" {
  description = "Public IPs allowed to connect: your machine plus the Fivetran IPs for your region."
  type        = map(string)
  default     = {}
  # Example:
  # firewall_ips = {
  #   my_laptop  = "203.0.113.10"
  #   fivetran_1 = "35.234.176.144"
  # }
}

# ---------------------------------------------------------------------------
# Resources
# ---------------------------------------------------------------------------

resource "azurerm_resource_group" "this" {
  name     = var.resource_group_name
  location = var.location
}

resource "azurerm_mssql_server" "this" {
  name                         = var.sql_server_name
  resource_group_name          = azurerm_resource_group.this.name
  location                     = azurerm_resource_group.this.location
  version                      = "12.0"
  administrator_login          = var.sql_admin_login
  administrator_login_password = var.sql_admin_password
  minimum_tls_version          = "1.2"
}

# Serverless GP_S_Gen5_2 on the Azure SQL free offer (32 GB, free vCore allowance).
# azurerm has no argument for the free offer, so the database goes through azapi.
resource "azapi_resource" "database" {
  type      = "Microsoft.Sql/servers/databases@2023-08-01-preview"
  name      = var.database_name
  parent_id = azurerm_mssql_server.this.id
  location  = azurerm_resource_group.this.location

  body = {
    sku = {
      name     = "GP_S_Gen5"
      tier     = "GeneralPurpose"
      family   = "Gen5"
      capacity = 2
    }
    properties = {
      useFreeLimit                = true
      freeLimitExhaustionBehavior = "AutoPause" # pause instead of billing when the free allowance runs out
      autoPauseDelay              = 60
      minCapacity                 = 0.5
      maxSizeBytes                = 34359738368 # 32 GB
      collation                   = "SQL_Latin1_General_CP1_CI_AS"
    }
  }
}

resource "azurerm_mssql_firewall_rule" "allowed" {
  for_each = var.firewall_ips

  name             = each.key
  server_id        = azurerm_mssql_server.this.id
  start_ip_address = each.value
  end_ip_address   = each.value
}

# ---------------------------------------------------------------------------
# Outputs
# ---------------------------------------------------------------------------

output "sql_server_fqdn" {
  description = "Host for Fivetran's destination and dbt's profiles.yml."
  value       = azurerm_mssql_server.this.fully_qualified_domain_name
}

output "database_name" {
  value = azapi_resource.database.name
}
