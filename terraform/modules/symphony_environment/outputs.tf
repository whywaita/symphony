output "agent_concurrency" {
  description = "Maximum number of concurrent agents for this environment."
  value       = var.agent_concurrency
}

output "environment" {
  description = "Short environment name."
  value       = var.environment
}

output "labels" {
  description = "Merged labels for downstream resources."
  value       = local.labels
}

output "name_prefix" {
  description = "Stable prefix for environment-scoped resource names."
  value       = local.name_prefix
}

output "retention_days" {
  description = "Default retention period for environment-scoped operational data."
  value       = var.retention_days
}

output "workspace_root_name" {
  description = "Workspace root name for this environment."
  value       = var.workspace_root_name
}
