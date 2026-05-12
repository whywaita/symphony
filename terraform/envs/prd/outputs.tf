output "environment_contract" {
  description = "Resolved Symphony production environment contract."
  value = {
    agent_concurrency   = module.symphony_environment.agent_concurrency
    environment         = module.symphony_environment.environment
    labels              = module.symphony_environment.labels
    name_prefix         = module.symphony_environment.name_prefix
    retention_days      = module.symphony_environment.retention_days
    workspace_root_name = module.symphony_environment.workspace_root_name
  }
}
