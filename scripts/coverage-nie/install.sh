#!/bin/bash
# Installs the packages of the study into their own library. Run on Hopper's login node, from this folder, with the
# source package of the commit under test:   bash install.sh probmed_<version>.tar.gz
source /etc/profile.d/modules.sh
module load r/4.4.0-ytj2
set -euo pipefail # after the module scripts, which use unset variables
export R_LIBS=${NIE_R_LIBS:-$HOME/Rlib/4.4-nie080} R_LIBS_USER=
mkdir -p "$R_LIBS"
Rscript -e 'p <- c("S7", "MASS", "lpSolve", "nloptr", "medfit"); lib <- Sys.getenv("R_LIBS")
  p <- setdiff(p, rownames(installed.packages(lib)))
  if (length(p)) install.packages(p, lib = lib, repos = "https://cloud.r-project.org", Ncpus = 4)'
R CMD INSTALL --no-docs -l "$R_LIBS" "$1"
Rscript -e 'for (p in c("probmed", "medfit", "S7", "nloptr", "lpSolve", "MASS")) cat(p, as.character(packageVersion(p)), dirname(find.package(p)), "\n")'
