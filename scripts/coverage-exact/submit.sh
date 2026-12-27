#!/bin/bash
#SBATCH --job-name=exact-cov
#SBATCH --partition=general
#SBATCH --account=2016507
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=2G
#SBATCH --time=06:00:00
#SBATCH --output=logs/%x_%A_%a.out
# Array job of the coverage study of the exact P_med intervals. Submit from this folder on Hopper, after `mkdir -p logs parts`:
#   pilot:  EXACT_COMMIT=<commit> sbatch --array=<tasks of the pilot> submit.sh, then check-pilot.R ... pilot
#   all:    EXACT_COMMIT=<commit> sbatch --array=1-442%150 submit.sh       (only after the author's go-ahead)
# A finished task is skipped, so the same command repeats only what is missing.
# `module` is not defined in the shell that Slurm starts: load it explicitly, and fail loudly.
source /etc/profile.d/modules.sh
module load r/4.4.0-ytj2
command -v Rscript >/dev/null || { echo "FATAL: no Rscript after module load"; exit 127; }
export R_LIBS=${EXACT_R_LIBS:-$HOME/Rlib/4.4-exact090} R_LIBS_USER=
export EXACT_COMMIT=${EXACT_COMMIT:?set EXACT_COMMIT to the commit of the installed probmed}
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 MKL_NUM_THREADS=1
cd "${SLURM_SUBMIT_DIR:?}"
Rscript worker.R "$SLURM_ARRAY_TASK_ID" parts
