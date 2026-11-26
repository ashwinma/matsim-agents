#!/bin/bash
# Login-node preparation for the W-alloy campaign on Lux. Writes inputs only; submits nothing, runs no pw.x.
# usage: MATSIM_PY=<python with matsim_agents deps> MATSIM_PSEUDO_DIR=<pslibrary dir> \
#        prepare-walloy-lux.sh {kconv|full} OUT_DIR
#   kconv : 128-atom meshes k4/k6/k8 (equal k-spacing to 2x2x2/3x3x3/4x4x4 of the full cell),
#           then the lux-large-metal SCF overrides (beta 0.1, ndim 12, maxstep 150).
#   full  : the nine 1,024-atom calculations from prepare_campaign, then the same overrides on the
#           SCF directories (not on NEB endpoint inputs).
set -euo pipefail
SCRIPT_DIR="$(CDPATH= cd -P -- "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
PROJECT_ROOT="${PROJECT_ROOT:-$(CDPATH= cd -P -- "${SCRIPT_DIR}/../../.." && pwd -P)}"
MODE="${1:?mode: kconv|full}"
OUT="${2:?output directory}"
PY="${MATSIM_PY:?set MATSIM_PY}"
: "${MATSIM_PSEUDO_DIR:?set MATSIM_PSEUDO_DIR (see setup/stage-pseudopotentials-lux.sh)}"
CAMPAIGN="${CAMPAIGN:-${PROJECT_ROOT}/examples/fusion_bcc_1024/campaign-lux.yaml}"
export PYTHONPATH="${PROJECT_ROOT}/src${PYTHONPATH:+:${PYTHONPATH}}"
OVR="${PROJECT_ROOT}/deployments/lux/campaigns/qe-1024/apply_scf_overrides.py"

case "${MODE}" in
  kconv)
    "${PY}" "${PROJECT_ROOT}/scripts/qe_kpoint_convergence.py" prepare --campaign "${CAMPAIGN}" --out "${OUT}"
    "${PY}" "${OVR}" "${OUT}"
    ;;
  full)
    REV="$(git -C "${PROJECT_ROOT}" rev-parse HEAD)"
    CAMPAIGN="${CAMPAIGN}" OUT="${OUT}" REV="${REV}" "${PY}" - <<'PYEOF'
import os
from pathlib import Path
from matsim_agents.workflows.full_supercell_campaign import FullSupercellCampaign, prepare_campaign
cfg = FullSupercellCampaign.from_yaml(os.environ["CAMPAIGN"])
for e in prepare_campaign(cfg, Path(os.environ["OUT"]), git_revision=os.environ["REV"]):
    print(e["calc_id"], e["kind"], e["qe_atoms"], e["status"])
PYEOF
    for d in pristine_nonmagnetic vacancy interstitial frenkel_pair divacancy; do
      [[ -f "${OUT}/${d}/pw.in" ]] && "${PY}" "${OVR}" "${OUT}/${d}/pw.in"
    done
    ;;
  *) echo "mode must be kconv or full" >&2; exit 2 ;;
esac
echo "prepared ${MODE} in ${OUT}; nothing submitted"
