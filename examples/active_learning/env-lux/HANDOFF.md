# E3-QE on Lux: handoff branch (`feature/e3-qe-lux-handoff`)

One ref that carries all E3-QE Lux work, based on `feature/lux-qe-preset` (161ec01). The W-alloy Lux campaign
(`wip/w-alloy-lux`, `deployments/lux/campaigns/`, `campaign-lux.yaml`) is a different campaign and is deliberately NOT included.

## What is merged (source branch: content)

| Branch | Content |
|---|---|
| `wip/qe-pilot-phosphorene` | parent-leakage diagnostic for external validation sets, `MATSIM_E3_GPUS_PER_NODE`, container-mode QE step wrapper, `MATSIM_E3_MLIP_WORKER_PYTHON`, pilot launch helpers (`pilot-launch/`), `max_concurrent 8` DFT pool. Supersedes `wip/qe-leakage-gpus` (same change, different SHA). |
| `wip/qe-pilot-reporting` | `scripts/e3_qe_pilot_report.py`: attempted/qualified/cost report, final magnetic moments, optional AFM spin configs (`spin_configuration`), PBE vs PBE+U tagging |
| `wip/qe-kmesh-density` | constant-density k-mesh (`kpoint_spacing_inv_A`, `kmesh_from_spacing`), per-material spacings (`kdensity.sh`), phosphorene k-mesh scan (`KMESH-PHOSPHORENE.md`) |
| `wip/qe-label-qualification` | label qualification harness and results (`LABEL-QUALIFICATION.md`) |
| `wip/qe-convergence-tests` | cutoff +20% / vacuum convergence driver and results (`CONVERGENCE-TESTS.md`), including the blocked follow-ups |

Lux files that ship with the branch: `deployments/lux/launchers/` (`_qe-step-lux.sh`, `_qe-host-step-lux.sh`,
`qe-gpu-bind-local.sh`), `examples/active_learning/env-lux/` (docs, per-material env scripts, `kdensity.sh`),
`examples/active_learning/env-lux/pilot-launch/` (sbatch, env, container wrapper, worker python), `scripts/sbatch_e3_qe_*.sh`.

## Lux platform lessons that are encoded here

- The shared `qe-gpu-bind` was replaced by a no-op `exec "$@"` on 2026-11-20 (ranks stay off the GPUs, about 70x slower SCF,
  UCX `rocm_ipc` errors). `_qe-host-step-lux.sh` falls back to `qe-gpu-bind-local.sh` (ROCR_VISIBLE_DEVICES = local rank mod
  GPUs per node) when the shared wrapper is smaller than 100 bytes. Results labelled after that date should be rechecked
  once the real wrapper is restored.
- `QE_SINGLE_RANK=1` (container mode): one MPI rank x 16 threads per label, no bind wrapper. `pilot-launch/sbatch_pilot.sh`
  sets it and runs a one-frame pw.x health gate (phosphorene f0000, expects `JOB DONE`, no `UCX ERROR`, E = -55.9747 Ry)
  before starting the driver; it also moves aside (never deletes) a stale run dir that has no completed labels.

## Slurm account and pilot k-mesh

- No `#SBATCH -A` is hardcoded in any launcher: choose the account (`ven136` or `csc709`) per job,
  `ACCOUNT=ven136; sbatch -A "$ACCOUNT" examples/active_learning/env-lux/pilot-launch/sbatch_pilot.sh`.
  (`/lustre/orion/ven136/...` paths are storage locations, not the account, and are unchanged.)
- The phosphorene pilot keeps the fixed 7x5x1 mesh (`E3_QE_KPTS`, via `pilot-launch/env.sh` -> `phosphorene.sh`) for workflow
  verification; it does not source `kdensity.sh`. 0.07 1/A stays the recommended production setting, pending relabel.

## Secrets

`pilot-launch/sbatch_pilot.sh` needs the vLLM key but never contains it. Provide it as `MATSIM_VLLM_API_KEY`, or as a file
path in `MATSIM_VLLM_KEY_FILE` (default `$HOME/.ignite_key`, mode 600, outside any repo). Do not echo it; the script only prints its length.

## Method-signature and manifest implications (not regenerated)

`dft_method_signature` hashes the scientific QE settings: `ecutwfc_ry`, `ecutrho_ry`, `kpts`, `koffset`, smearing, pseudos,
`extra_*`, Hubbard settings, and, only when set, `kpoint_spacing_inv_A` and `spin_configuration`. Consequences:

- Setups that keep a fixed `E3_QE_KPTS` and no spin configuration keep their old signature (the new keys are only added when used).
- Sourcing `env-lux/kdensity.sh` (unsets `E3_QE_KPTS`, sets `E3_QE_KPOINT_SPACING`) changes the signature, so existing
  validation sets (`validation-<material>.extxyz` + manifest) and per-material elemental-reference manifests
  (`elemental/manifests/<material>/elemental-references.json`) built with fixed meshes no longer match. This affects lifepo4,
  fcc_cantor and bcc_refractory (and nb_ta_o, zn_formate_mof, phosphorene if the spacing is used). The phosphorene pilot
  is fixed at 7x5x1 (`env.sh`/`phosphorene.sh`) on purpose, to stay consistent with its validation set; the converged
  spacing 0.07 1/A (not 7x5x1 = 0.272) is the recommendation in `KMESH-PHOSPHORENE.md`.
- Any change to cutoffs (for example the +20% convergence runs) likewise changes the signature. The convergence tests are
  diagnostic and write to their own run dirs; do not mix their labels with production labels.
- Manifests were NOT regenerated in this branch. Regenerate (`scripts/e3_qe_reference_inputs.py`, `scripts/e3_qe_kdens_prepare.py`)
  before any production run that adopts the density-based mesh.
- Do not mix PBE and PBE+U labels in one matched accuracy assessment (see `PILOT-STATUS.md`).

## Offline checks

`PYTHONPATH=src pytest tests/test_kmesh_density.py tests/test_qe_pilot_reporting.py tests/test_qe_runner.py
tests/test_qe_outputs.py tests/test_e3_qe_active_learning.py tests/test_dft_protocol_hubbard.py tests/test_dft_allocation.py
tests/test_dft_process.py`
