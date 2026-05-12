locals {
  default_labels = {
    environment = var.environment
    managed_by  = "terraform"
    service     = var.service_name
  }

  labels      = merge(local.default_labels, var.labels)
  name_prefix = "${var.service_name}-${var.environment}"
}
