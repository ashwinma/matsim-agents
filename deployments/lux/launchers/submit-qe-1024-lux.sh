#!/bin/bash
# Submit (or, by default, only PRINT) one full 1,024-atom SCF job on Lux.
# usage: ACCOUNT=<ven136|csc709> CALC_DIR=<dir with pw.in> [NODES=8] [WALLTIME=12:00:00] \
#        [QOS=<name>] [SUBMIT=1] submit-qe-1024-lux.sh
# Requires an approved node-hour budget; see docs/workflows/w-alloy-lux-runbook.md.
set -euo pipefail
SCRIPT_DIR="$(CDPATH= cd -P -- "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
PROJECT_ROOT="${PROJECT_ROOT:-$(CDPATH= cd -P -- "${SCRIPT_DIR}/../../.." && pwd -P)}"
ACCOUNT="${ACCOUNT:?set ACCOUNT (ven136 or csc709)}"
CALC_DIR="${CALC_DIR:?set CALC_DIR}"
NODES="${NODES:-8}"
WALLTIME="${WALLTIME:-12:00:00}"
QOS_ARGS=()
[[ -n "${QOS:-}" ]] && QOS_ARGS=(-q "${QOS}")
CMD=(sbatch --parsable -A "${ACCOUNT}" "${QOS_ARGS[@]}" -N "${NODES}" -t "${WALLTIME}"
     --export="ALL,PROJECT_ROOT=${PROJECT_ROOT},CALC_DIR=${CALC_DIR}"
     "${PROJECT_ROOT}/deployments/lux/campaigns/qe-1024/qe_1024_job.sbatch")
if [[ "${SUBMIT:-0}" == "1" ]]; then
  "${CMD[@]}"
else
  printf 'DRY RUN (set SUBMIT=1 to submit):\n  %q ' "${CMD[@]}"; echo
fi
