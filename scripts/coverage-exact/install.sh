#!/bin/bash
# Installs the build under test into its own library. Run on Hopper's login node, from this folder:
#   bash install.sh probmed_<version>.tar.gz
# The other packages are copied from the library of S1, so that the paired comparison has the same ones.
source /etc/profile.d/modules.sh
module load r/4.4.0-ytj2
set -euo pipefail # after the module scripts, which use unset variables
from=$HOME/Rlib/4.4-nie080
to=${EXACT_R_LIBS:-$HOME/Rlib/4.4-exact090}
[ -e "$to" ] && { echo "$to exists already"; exit 1; }
cp -R "$from" "$to"
export R_LIBS=$to R_LIBS_USER=
R CMD INSTALL --no-docs -l "$to" "$1"
Rscript -e 'for (p in c("probmed", "medfit", "S7", "lpSolve", "MASS")) cat(p, as.character(packageVersion(p)), dirname(find.package(p)), "\n")
  stopifnot("evaluator" %in% names(formals(probmed:::.pmed_compute)))'
