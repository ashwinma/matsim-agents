#!/bin/bash
# Account is NOT hardcoded: pass it at submit time, e.g. ACCOUNT=ven136 (or csc709); sbatch -A "$ACCOUNT" examples/active_learning/env-lux/pilot-launch/sbatch_pilot.sh ...
#SBATCH -p batch
#SBATCH -N 8
#SBATCH --gpus-per-node=8
#SBATCH --exclusive
#SBATCH -t 04:00:00
#SBATCH -J e3qe-phos-pilot
#SBATCH -o /lustre/orion/ven136/proj-shared/ashwinaji/ai4science/matsim-eval/pilot-phos-logs/pilot-%j.out
# Driver runs here (compute node 0) inside the ROCm image; geometry/LLM/QE all run from the driver.
D=/lustre/orion/ven136/proj-shared/ashwinaji/ai4science/matsim-eval/pilot-phos
source $D/env.sh
export MATSIM_E3_MLIP_WORKER_PYTHON=$D/worker-python.sh
# Direct POST from compute nodes to the login-node proxy works (tested 2026-11-19); no handoff needed.
export MATSIM_VLLM_BASE_URL=http://login1:18181/v1 MATSIM_VLLM_API_KEY="${MATSIM_VLLM_API_KEY:-$(cat "${MATSIM_VLLM_KEY_FILE:-$HOME/.ignite_key}")}"
echo "llm key length ${#MATSIM_VLLM_API_KEY} MODULEPATH length ${#MODULEPATH}"
echo "job=$SLURM_JOB_ID nodes=$SLURM_JOB_NODELIST start=$(date)"
cd $PROJ_ROOT
# Lux multi-rank pw.x regression (since ~2026-11-20): run each QE label as ONE MPI rank x 16 OMP threads, no bind wrapper.
export QE_SINGLE_RANK=1
# pw.x health gate (Lux pw.x slowdown / UCX ipc errors seen since 2026-11-25): one reference frame, ~20 s when healthy.
T=$D/qetest-$SLURM_JOB_ID; mkdir -p $T; cp $D/../e3-qe-lux-inputs/validation/phosphorene/frames/f0000/pw.in $T/
timeout 300 $D/ctr.sh bash $PROJ_ROOT/deployments/lux/launchers/_qe-step-lux.sh $T $PW_BIN $T/pw.in 1 8 16 > $T/pw.out 2> $T/err.log
WALL=$(grep "PWSCF.*WALL" $T/pw.out | tail -1 | sed -E 's/.*CPU +//; s/ WALL//')
echo "QE smoke: $WALL ; JOB DONE count $(grep -c 'JOB DONE' $T/pw.out) ; UCX errors $(grep -c 'UCX ERROR' $T/pw.out $T/err.log | paste -sd' ')"
if ! grep -q "JOB DONE" $T/pw.out || grep -q "UCX ERROR" $T/pw.out $T/err.log || ! grep -q -E "CPU +[0-9]+\.[0-9]+s WALL" $T/pw.out || ! grep -q -E "^!.*-55\.9747" $T/pw.out; then echo "ABORT: pw.x unhealthy (needs JOB DONE, no UCX ERROR, WALL under 60 s, energy -55.9747 Ry)"; exit 3; fi
# Guarded clean start: a run dir left by failed pre-label attempts blocks resume (check_resume). Move it aside
# (never delete) only if it holds no completed DFT labels and no completed iteration.
RUN=$E3_QE_RUN_DIR
if [ -d "$RUN" ]; then
  echo "run dir contents:"; ls -R "$RUN" 2>/dev/null | head -40
  DONE_LABELS=$(find "$RUN" -name pw.out 2>/dev/null | xargs -r grep -l "JOB DONE" 2>/dev/null | wc -l)
  DONE_ITERS=$(grep -l '"status": *"complete"' "$RUN"/iteration_*/state.json 2>/dev/null | wc -l)
  echo "completed DFT labels=$DONE_LABELS completed iterations=$DONE_ITERS"
  if [ "$DONE_LABELS" = 0 ] && [ "$DONE_ITERS" = 0 ]; then
    mv "$RUN" "${RUN}-failed-$(date +%Y%m%d-%H%M%S)" && echo "moved stale run dir aside"
  else
    echo "ABORT: run dir holds completed work; reconcile manually"; exit 4
  fi
fi
$D/ctr.sh python3 -u -m benchmarks.e3.qe_active_learning run --material phosphorene \
  --config examples/active_learning/e3_qe_mace_lux.yaml --approve-compute
RC=$?
echo "DRIVER_EXIT=$RC end=$(date)"
exit $RC
