# ---------- Required ----------

variable "name" {
  description = "Name of the identity. It must be unique in its resource group."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9][A-Za-z0-9_-]{2,127}$", var.name))
    error_message = "name must be 3-128 characters: letters, digits, hyphens and underscores, starting with a letter or digit."
  }
}

variable "resource_group_name" {
  description = "Name of the existing resource group to create the identity in."
  type        = string
  nullable    = false
}

variable "location" {
  description = "Azure region, e.g. uksouth."
  type        = string
  nullable    = false
}

variable "tags" {
  description = "Tags for the identity."
  type        = map(string)
  default     = {}
}

# ---------- Who can sign in as it ----------

variable "federated_credentials" {
  description = <<-EOT
    Outside workloads that can sign in as the identity with their own tokens, and no secret. The map key
    is the credential's name, and must not change later. An identity can have at most 20.

    - `issuer` - the token issuer's URL, e.g. https://token.actions.githubusercontent.com for GitHub
      Actions, or an AKS cluster's OIDC issuer URL.
    - `subject` - who the token must be for, e.g. `repo:my-org/my-repo:environment:dev` for GitHub, or
      `system:serviceaccount:<namespace>:<service account>` for Kubernetes.
    - `audiences` - the audiences the token must have. Defaults to api://AzureADTokenExchange.
  EOT
  type = map(object({
    issuer    = string
    subject   = string
    audiences = optional(list(string), ["api://AzureADTokenExchange"])
  }))
  default  = {}
  nullable = false

  validation {
    condition     = length(var.federated_credentials) <= 20
    error_message = "An identity can have at most 20 federated credentials."
  }

  validation {
    condition     = alltrue([for name in keys(var.federated_credentials) : can(regex("^[A-Za-z0-9][A-Za-z0-9_-]{2,119}$", name))])
    error_message = "Federated credential names (the map keys) must be 3-120 characters: letters, digits, hyphens and underscores, starting with a letter or digit."
  }

  validation {
    condition     = alltrue([for credential in values(var.federated_credentials) : can(regex("^https://[^\\s]+$", credential.issuer))])
    error_message = "issuer must be an https:// URL."
  }

  validation {
    condition     = alltrue([for credential in values(var.federated_credentials) : length(trimspace(credential.subject)) > 0 && length(credential.subject) <= 600])
    error_message = "subject must be 1-600 characters."
  }

  validation {
    condition     = length(distinct([for credential in values(var.federated_credentials) : "${credential.issuer} ${credential.subject}"])) == length(var.federated_credentials)
    error_message = "Two federated credentials have the same issuer and subject. Entra refuses that."
  }

  validation {
    condition     = alltrue([for credential in values(var.federated_credentials) : length(credential.audiences) == 1])
    error_message = "audiences must have exactly one entry. Entra allows only one."
  }
}

# ---------- Access to the identity itself ----------

variable "role_assignments" {
  description = <<-EOT
    Who can manage or use the identity itself. This isn't what the identity can reach: give it roles on
    other resources for that. The map key is a name you choose and must not change later, because it
    identifies the assignment.

    - `role` - Managed Identity Operator (can attach the identity to an app, function or VM) or Managed
      Identity Contributor (can also change and delete it).
    - `principal_id` - object ID of the user, group or service principal in Entra ID.
    - `principal_type` - User, Group or ServicePrincipal.
  EOT
  type = map(object({
    role           = string
    principal_id   = string
    principal_type = string
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for assignment in values(var.role_assignments) : contains(["Managed Identity Operator", "Managed Identity Contributor"], assignment.role)])
    error_message = "role must be Managed Identity Operator or Managed Identity Contributor."
  }

  validation {
    condition = alltrue([
      for assignment in values(var.role_assignments) :
      can(regex("^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$", assignment.principal_id))
    ])
    error_message = "principal_id must be an Entra object ID (a GUID)."
  }

  validation {
    condition     = alltrue([for assignment in values(var.role_assignments) : contains(["User", "Group", "ServicePrincipal"], assignment.principal_type)])
    error_message = "principal_type must be User, Group or ServicePrincipal."
  }
}
