#!/bin/bash
# Local stand-in for qe-gpu-bind. The shared one at $QE76_ROOT/bin/qe-gpu-bind was replaced by a no-op
# (`exec "$@"`) on 2026-11-20, which leaves all ranks off the GPUs (~70x slower SCF, UCX rocm_ipc errors).
# Behaviour per _qe-step-lux.sh: ROCR_VISIBLE_DEVICES = local_rank mod QE76_GPUS_PER_NODE.
unset HIP_VISIBLE_DEVICES CUDA_VISIBLE_DEVICES ROCR_VISIBLE_DEVICES GPU_DEVICE_ORDINAL
lr="${SLURM_LOCALID:-${OMPI_COMM_WORLD_LOCAL_RANK:-0}}"
export ROCR_VISIBLE_DEVICES=$(( lr % ${QE76_GPUS_PER_NODE:-8} ))
exec "$@"
