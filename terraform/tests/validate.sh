#!/usr/bin/env bash
set -euo pipefail

TERRAFORM_BIN="${TERRAFORM_BIN:-terraform}"
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
TERRAFORM_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"

required_paths=(
  "${TERRAFORM_ROOT}/modules/symphony_environment"
  "${TERRAFORM_ROOT}/envs/stg"
  "${TERRAFORM_ROOT}/envs/prd"
)

for path in "${required_paths[@]}"; do
  if [[ ! -d "${path}" ]]; then
    echo "missing required Terraform path: ${path}" >&2
    exit 1
  fi
done

"${TERRAFORM_BIN}" fmt -check -recursive "${TERRAFORM_ROOT}"

for env in stg prd; do
  env_dir="${TERRAFORM_ROOT}/envs/${env}"
  "${TERRAFORM_BIN}" -chdir="${env_dir}" init -backend=false -input=false -no-color
  "${TERRAFORM_BIN}" -chdir="${env_dir}" validate -no-color
done
