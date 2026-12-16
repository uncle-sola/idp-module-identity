# Every feature: federated credentials for a GitHub Actions environment, a branch and a Kubernetes
# service account, and a role on the identity for the person running it. Several credentials at once
# checks that Azure accepts them being created together.

terraform {
  required_version = ">= 1.9.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.12.0, < 6.0.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "azurerm" {
  features {}
}

variable "principal_type" {
  description = "What kind of identity is running the example: User or ServicePrincipal."
  type        = string
  default     = "User"
}

data "azurerm_client_config" "current" {}

resource "random_string" "suffix" {
  length  = 6
  special = false
  upper   = false
}

resource "azurerm_resource_group" "example" {
  name     = "rg-identity-complete-${random_string.suffix.result}"
  location = "uksouth"
}

module "identity" {
  source = "../../"

  name                = "id-complete-${random_string.suffix.result}"
  resource_group_name = azurerm_resource_group.example.name
  location            = azurerm_resource_group.example.location

  # Made-up repo and cluster: these let nothing real sign in
  federated_credentials = {
    github-environment = {
      issuer  = "https://token.actions.githubusercontent.com"
      subject = "repo:example-org/example-repo:environment:dev"
    }
    github-branch = {
      issuer  = "https://token.actions.githubusercontent.com"
      subject = "repo:example-org/example-repo:ref:refs/heads/main"
    }
    kubernetes = {
      issuer  = "https://uksouth.oic.prod-aks.azure.com/00000000-0000-0000-0000-000000000000/00000000-0000-0000-0000-000000000000/"
      subject = "system:serviceaccount:example:example-app"
    }
  }

  role_assignments = {
    me = {
      role           = "Managed Identity Operator"
      principal_id   = data.azurerm_client_config.current.object_id
      principal_type = var.principal_type
    }
  }

  tags = {
    example = "complete"
  }
}

output "principal_id" {
  description = "Object ID of the example identity."
  value       = module.identity.principal_id
}

output "client_id" {
  description = "Client ID of the example identity."
  value       = module.identity.client_id
}
