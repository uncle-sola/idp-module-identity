# The smallest configuration: an identity that nothing can sign in as yet. Attach it to an app,
# function or VM, or add federated credentials, to use it.

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.12.0, < 6.0.0"
    }
  }
}

provider "azurerm" {
  features {}
}

resource "azurerm_resource_group" "example" {
  name     = "rg-identity-default"
  location = "uksouth"
}

module "identity" {
  source = "../../"

  name                = "id-default"
  resource_group_name = azurerm_resource_group.example.name
  location            = azurerm_resource_group.example.location
}

output "client_id" {
  description = "Client ID of the example identity."
  value       = module.identity.client_id
}
