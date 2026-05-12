variable "agent_concurrency" {
  description = "Maximum number of concurrent agents for this environment."
  type        = number

  validation {
    condition     = var.agent_concurrency >= 1 && var.agent_concurrency <= 100
    error_message = "agent_concurrency must be between 1 and 100."
  }
}

variable "environment" {
  description = "Short environment name."
  type        = string

  validation {
    condition     = contains(["stg", "prd"], var.environment)
    error_message = "environment must be one of: stg, prd."
  }
}

variable "labels" {
  description = "Additional labels to merge with the module defaults."
  type        = map(string)
  default     = {}

  validation {
    condition = alltrue([
      for key, value in var.labels : length(trimspace(key)) > 0 && length(trimspace(value)) > 0
    ])
    error_message = "labels must not contain empty keys or values."
  }
}

variable "retention_days" {
  description = "Default retention period for environment-scoped operational data."
  type        = number

  validation {
    condition     = var.retention_days >= 1
    error_message = "retention_days must be greater than or equal to 1."
  }
}

variable "service_name" {
  description = "Service name used in environment-scoped resource names and labels."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]*$", var.service_name))
    error_message = "service_name must use lowercase letters, numbers, and hyphens, starting with a letter."
  }
}

variable "workspace_root_name" {
  description = "Workspace root name for this environment."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]*$", var.workspace_root_name))
    error_message = "workspace_root_name must use lowercase letters, numbers, and hyphens, starting with a letter."
  }
}
