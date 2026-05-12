# Terraform

This directory keeps environment-specific Terraform roots separate from reusable modules.

## Layout

- `envs/stg`: staging root module.
- `envs/prd`: production root module.
- `modules/symphony_environment`: shared environment module used by both roots.
- `tests/validate.sh`: formatting and validation wrapper for all Terraform roots.

Environment roots should hold backend configuration and environment-specific inputs. Shared
resource definitions should live under `modules/` so that `stg` and `prd` stay structurally aligned.

## Validation

```bash
bash terraform/tests/validate.sh
```

Set `TERRAFORM_BIN` when Terraform is installed somewhere outside `PATH`:

```bash
TERRAFORM_BIN=/tmp/terraform bash terraform/tests/validate.sh
```
