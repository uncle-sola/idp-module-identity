# Plan tests: what the module would create, and which inputs it refuses. The provider is mocked, so
# they need no Azure access and create nothing.

mock_provider "azurerm" {}

variables {
  name                = "id-plan-test"
  resource_group_name = "rg-plan-test"
  location            = "uksouth"
}

# ---------- Defaults ----------

run "defaults_create_only_the_identity" {
  command = plan

  assert {
    condition     = azurerm_user_assigned_identity.this.name == "id-plan-test" && azurerm_user_assigned_identity.this.location == "uksouth"
    error_message = "The identity must have the given name and location."
  }
  assert {
    condition     = length(azurerm_federated_identity_credential.this) == 0 && length(azurerm_role_assignment.this) == 0
    error_message = "Nothing may be able to sign in as the identity, or manage it, unless asked for."
  }
}

# ---------- Federated credentials ----------

run "federated_credentials_are_created_with_the_default_audience" {
  command = plan

  variables {
    federated_credentials = {
      github-dev = {
        issuer  = "https://token.actions.githubusercontent.com"
        subject = "repo:my-org/my-repo:environment:dev"
      }
      aks-orders = {
        issuer    = "https://uksouth.oic.prod-aks.azure.com/tenant/issuer/"
        subject   = "system:serviceaccount:orders:orders-api"
        audiences = ["api://AzureADTokenExchange"]
      }
    }
  }

  assert {
    condition     = length(azurerm_federated_identity_credential.this) == 2
    error_message = "There must be one credential for each entry."
  }
  assert {
    condition = (
      azurerm_federated_identity_credential.this["github-dev"].subject == "repo:my-org/my-repo:environment:dev" &&
      azurerm_federated_identity_credential.this["github-dev"].issuer == "https://token.actions.githubusercontent.com" &&
      azurerm_federated_identity_credential.this["github-dev"].audience == tolist(["api://AzureADTokenExchange"])
    )
    error_message = "A credential must have its issuer and subject, and the token exchange audience by default."
  }
}

run "an_identity_can_have_at_most_20_credentials" {
  command = plan

  variables {
    federated_credentials = {
      for number in range(21) : "github-${number}" => {
        issuer  = "https://token.actions.githubusercontent.com"
        subject = "repo:my-org/repo-${number}:ref:refs/heads/main"
      }
    }
  }

  expect_failures = [var.federated_credentials]
}

run "the_same_issuer_and_subject_twice_is_refused" {
  command = plan

  variables {
    federated_credentials = {
      first  = { issuer = "https://token.actions.githubusercontent.com", subject = "repo:my-org/my-repo:environment:dev" }
      second = { issuer = "https://token.actions.githubusercontent.com", subject = "repo:my-org/my-repo:environment:dev" }
    }
  }

  expect_failures = [var.federated_credentials]
}

run "an_issuer_must_be_https" {
  command = plan

  variables {
    federated_credentials = {
      github = { issuer = "http://token.actions.githubusercontent.com", subject = "repo:my-org/my-repo:environment:dev" }
    }
  }

  expect_failures = [var.federated_credentials]
}

run "an_empty_subject_is_refused" {
  command = plan

  variables {
    federated_credentials = {
      github = { issuer = "https://token.actions.githubusercontent.com", subject = " " }
    }
  }

  expect_failures = [var.federated_credentials]
}

run "only_one_audience_is_allowed" {
  command = plan

  variables {
    federated_credentials = {
      github = { issuer = "https://token.actions.githubusercontent.com", subject = "repo:a/b:environment:dev", audiences = ["one", "two"] }
    }
  }

  expect_failures = [var.federated_credentials]
}

run "a_bad_credential_name_is_refused" {
  command = plan

  variables {
    federated_credentials = {
      "no spaces" = { issuer = "https://token.actions.githubusercontent.com", subject = "repo:a/b:environment:dev" }
    }
  }

  expect_failures = [var.federated_credentials]
}

# ---------- Roles on the identity ----------

run "roles_are_assigned_on_the_identity" {
  command = plan

  variables {
    role_assignments = {
      team = {
        role           = "Managed Identity Operator"
        principal_id   = "00000000-0000-0000-0000-000000000001"
        principal_type = "Group"
      }
    }
  }

  assert {
    condition     = azurerm_role_assignment.this["team"].role_definition_name == "Managed Identity Operator" && azurerm_role_assignment.this["team"].principal_type == "Group"
    error_message = "The role must be assigned as asked."
  }
}

run "other_roles_are_refused" {
  command = plan

  variables {
    role_assignments = {
      team = { role = "Owner", principal_id = "00000000-0000-0000-0000-000000000001", principal_type = "Group" }
    }
  }

  expect_failures = [var.role_assignments]
}

run "a_principal_id_must_be_a_guid" {
  command = plan

  variables {
    role_assignments = {
      team = { role = "Managed Identity Operator", principal_id = "payments-team", principal_type = "Group" }
    }
  }

  expect_failures = [var.role_assignments]
}

run "a_principal_type_must_be_known" {
  command = plan

  variables {
    role_assignments = {
      team = { role = "Managed Identity Operator", principal_id = "00000000-0000-0000-0000-000000000001", principal_type = "Robot" }
    }
  }

  expect_failures = [var.role_assignments]
}

# ---------- Name ----------

run "a_bad_name_is_refused" {
  command = plan

  variables {
    name = "-starts-with-a-hyphen"
  }

  expect_failures = [var.name]
}
