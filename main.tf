resource "azurerm_user_assigned_identity" "this" {
  name                = var.name
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags
}

# Lets something outside Azure sign in as the identity with its own token, and no secret: a GitHub
# Actions workflow, or a Kubernetes service account using workload identity
resource "azurerm_federated_identity_credential" "this" {
  for_each = var.federated_credentials

  name                      = each.key
  user_assigned_identity_id = azurerm_user_assigned_identity.this.id
  issuer                    = each.value.issuer
  subject                   = each.value.subject
  audience                  = each.value.audiences
}

# Roles on the identity itself, such as letting a team attach it to their own app
resource "azurerm_role_assignment" "this" {
  for_each = var.role_assignments

  scope                = azurerm_user_assigned_identity.this.id
  role_definition_name = each.value.role
  principal_id         = each.value.principal_id
  principal_type       = each.value.principal_type
}
