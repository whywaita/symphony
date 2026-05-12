module "symphony_environment" {
  source = "../../modules/symphony_environment"

  agent_concurrency   = 2
  environment         = "stg"
  retention_days      = 14
  service_name        = "symphony"
  workspace_root_name = "symphony-stg"

  labels = {
    tier = "non-production"
  }
}
