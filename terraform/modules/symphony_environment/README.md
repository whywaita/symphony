# symphony_environment

Shared Terraform module for Symphony environment configuration.

The module intentionally contains only environment contract inputs and derived outputs for now. Add
provider resources here when infrastructure targets are defined, while keeping `envs/stg` and
`envs/prd` as thin callers with environment-specific values.
