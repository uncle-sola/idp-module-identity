output "id" {
  description = "Resource ID of the identity. Use it to attach the identity to an app, function or VM."
  value       = azurerm_user_assigned_identity.this.id
}

output "name" {
  description = "Name of the identity."
  value       = azurerm_user_assigned_identity.this.name
}

output "principal_id" {
  description = "Object ID of the identity's service principal. Use it to give the identity roles."
  value       = azurerm_user_assigned_identity.this.principal_id
}

output "client_id" {
  description = "Client ID (application ID) of the identity. Code signing in as it needs this."
  value       = azurerm_user_assigned_identity.this.client_id
}

output "tenant_id" {
  description = "Entra tenant the identity belongs to."
  value       = azurerm_user_assigned_identity.this.tenant_id
}
