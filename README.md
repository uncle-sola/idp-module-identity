# idp-module-identity

A reusable Terraform module that creates an Azure user-assigned managed identity. It is part of the IDP
self-service platform, and works on its own too.

An identity is something an app, pipeline or service can sign in to Azure as, with no password or
secret. The module creates the identity and, if you ask for them:

- **federated credentials**, so that a GitHub Actions workflow or a Kubernetes service account can sign
  in as it with its own token;
- **roles on the identity itself**, such as letting a team attach it to their own app.

It doesn't give the identity access to anything. Do that where the access is needed, for example in a
Key Vault's role assignments, using the `principal_id` output.

## Defaults

| Setting | Default | Can you change it? |
|---|---|---|
| Who can sign in as it | Nothing, until it's attached to an app or given federated credentials | Yes, with `federated_credentials` |
| Token audience for federated credentials | `api://AzureADTokenExchange` | Yes, one audience per credential |
| Who can manage it | Whoever has roles on its resource group | Add more with `role_assignments` |

## Usage

```hcl
module "identity" {
  source = "git::https://github.com/uncle-sola/idp-module-identity.git?ref=v1.0.0"

  name                = "dev-idp-uks-mid-payments"
  resource_group_name = "dev-idp-uks-rg-payments"
  location            = "uksouth"

  federated_credentials = {
    github-dev = {
      issuer  = "https://token.actions.githubusercontent.com"
      subject = "repo:my-org/payments-api:environment:dev"
    }
    aks-payments = {
      issuer  = var.aks_oidc_issuer_url
      subject = "system:serviceaccount:payments:payments-api"
    }
  }

  role_assignments = {
    payments_team = {
      role           = "Managed Identity Operator"
      principal_id   = var.payments_group_object_id
      principal_type = "Group"
    }
  }
}
```

Pin `ref` to a release. See [examples/default](examples/default) for the smallest configuration and
[examples/complete](examples/complete) for every feature.

### Federated credential subjects

| Who signs in | `issuer` | `subject` |
|---|---|---|
| A GitHub Actions job in an environment | `https://token.actions.githubusercontent.com` | `repo:<owner>/<repo>:environment:<environment>` |
| A GitHub Actions job on a branch | the same | `repo:<owner>/<repo>:ref:refs/heads/<branch>` |
| A GitHub Actions job on a tag | the same | `repo:<owner>/<repo>:ref:refs/tags/<tag>` |
| A GitHub Actions pull request job | the same | `repo:<owner>/<repo>:pull_request` |
| A Kubernetes service account (AKS workload identity) | the cluster's OIDC issuer URL (`az aks show --query oidcIssuerProfile.issuerUrl`) | `system:serviceaccount:<namespace>:<service account>` |

The subject has to match the token exactly, and it is case-sensitive. A workflow then signs in with
the identity's `client_id` and `tenant_id`, for example with `azure/login`, and needs
`id-token: write` permission.

### Good to know

- **Recreating an identity breaks everything that uses it.** A new identity has a new `principal_id`
  and `client_id`, even with the same name, so its roles elsewhere and the client ID in apps no
  longer match. Don't let Terraform replace it.
- **Anyone who matches a credential can act as the identity.** Keep subjects as narrow as you can: an
  environment with required reviewers is narrower than a branch, and a branch narrower than pull
  requests.
- **Permissions:** whoever runs Terraform needs to create identities and their federated credentials
  in the resource group, and to assign roles if you use `role_assignments`.
- **Limits:** at most 20 federated credentials per identity, each with a unique issuer and subject.

## Running it locally

`scripts/tf.sh` runs the examples and tests with your own `az login`:

```bash
./scripts/tf.sh validate                  # formatting, the module and both examples
./scripts/tf.sh test                      # plan tests, no Azure needed
EXAMPLE=complete ./scripts/tf.sh plan     # plan an example
EXAMPLE=complete ./scripts/tf.sh apply    # shows the saved plan and asks first
EXAMPLE=complete ./scripts/tf.sh destroy-non-protected   # keep the identity, destroy the rest
EXAMPLE=complete ./scripts/tf.sh destroy                 # destroy everything
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for how to change the module and how releases work.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9.0 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 5.12.0, < 6.0.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_azurerm"></a> [azurerm](#provider\_azurerm) | >= 5.12.0, < 6.0.0 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [azurerm_federated_identity_credential.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/federated_identity_credential) | resource |
| [azurerm_role_assignment.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_user_assigned_identity.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/user_assigned_identity) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_location"></a> [location](#input\_location) | Azure region, e.g. uksouth. | `string` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | Name of the identity. It must be unique in its resource group. | `string` | n/a | yes |
| <a name="input_resource_group_name"></a> [resource\_group\_name](#input\_resource\_group\_name) | Name of the existing resource group to create the identity in. | `string` | n/a | yes |
| <a name="input_federated_credentials"></a> [federated\_credentials](#input\_federated\_credentials) | Outside workloads that can sign in as the identity with their own tokens, and no secret. The map key<br/>is the credential's name, and must not change later. An identity can have at most 20.<br/><br/>- `issuer` - the token issuer's URL, e.g. https://token.actions.githubusercontent.com for GitHub<br/>  Actions, or an AKS cluster's OIDC issuer URL.<br/>- `subject` - who the token must be for, e.g. `repo:my-org/my-repo:environment:dev` for GitHub, or<br/>  `system:serviceaccount:<namespace>:<service account>` for Kubernetes.<br/>- `audiences` - the audiences the token must have. Defaults to api://AzureADTokenExchange. | <pre>map(object({<br/>    issuer    = string<br/>    subject   = string<br/>    audiences = optional(list(string), ["api://AzureADTokenExchange"])<br/>  }))</pre> | `{}` | no |
| <a name="input_role_assignments"></a> [role\_assignments](#input\_role\_assignments) | Who can manage or use the identity itself. This isn't what the identity can reach: give it roles on<br/>other resources for that. The map key is a name you choose and must not change later, because it<br/>identifies the assignment.<br/><br/>- `role` - Managed Identity Operator (can attach the identity to an app, function or VM) or Managed<br/>  Identity Contributor (can also change and delete it).<br/>- `principal_id` - object ID of the user, group or service principal in Entra ID.<br/>- `principal_type` - User, Group or ServicePrincipal. | <pre>map(object({<br/>    role           = string<br/>    principal_id   = string<br/>    principal_type = string<br/>  }))</pre> | `{}` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags for the identity. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_client_id"></a> [client\_id](#output\_client\_id) | Client ID (application ID) of the identity. Code signing in as it needs this. |
| <a name="output_id"></a> [id](#output\_id) | Resource ID of the identity. Use it to attach the identity to an app, function or VM. |
| <a name="output_name"></a> [name](#output\_name) | Name of the identity. |
| <a name="output_principal_id"></a> [principal\_id](#output\_principal\_id) | Object ID of the identity's service principal. Use it to give the identity roles. |
| <a name="output_tenant_id"></a> [tenant\_id](#output\_tenant\_id) | Entra tenant the identity belongs to. |
<!-- END_TF_DOCS -->
