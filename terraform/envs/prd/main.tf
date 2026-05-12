module "symphony_environment" {
  source = "../../modules/symphony_environment"

  agent_concurrency   = 4
  environment         = "prd"
  retention_days      = 30
  service_name        = "symphony"
  workspace_root_name = "symphony-prd"

  labels = {
    tier = "production"
  }
}
