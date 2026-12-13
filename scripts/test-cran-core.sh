#!/usr/bin/env bash
# Run from the packaging worktree. Only disposable archives are transformed.
# Usage: bash scripts/test-cran-core.sh [trusted local dev revision] [--baseline]
# --baseline checks the committed core without regenerating it.
set -euo pipefail
root="$(git rev-parse --show-toplevel)"
cd "$root"
rev="$(git rev-parse --verify "${1:-origin/dev}^{commit}")"
echo "Core input $rev, packaging worktree $(git rev-parse HEAD)"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/probmed-contract.XXXXXXXX")"
trap 'rm -rf "$scratch"' EXIT
mkdir "$scratch"/{dev,core,lib}
git archive "$rev" | tar -xf - -C "$scratch/dev"
if [ "${2:-}" = "--baseline" ]; then
  git archive HEAD | tar -xf - -C "$scratch/core"
  cd "$scratch"
else
  cp -R "$scratch/dev/." "$scratch/core/"
  # Keep git branch detection confined to this fixture.
  git init -q -b fixture "$scratch/core"
  cp scripts/make-cran-core.sh "$scratch/core/scripts/"
  cp -R scripts/cran-core "$scratch/core/scripts/"
  cp tests/testthat/test-core-only.R "$scratch/core/tests/testthat/"
  cd "$scratch/core"
  bash scripts/make-cran-core.sh > ../generate.log 2>&1 || { tail ../generate.log; exit 1; }
  cd "$scratch"
  cp -R core first
  (cd core && bash scripts/make-cran-core.sh > ../repeat.log 2>&1) || { tail repeat.log; exit 1; }
fi
export NOT_CRAN=true
Rscript --vanilla "$root/scripts/cran-core/contract.R" fixtures
R CMD build --no-manual core
set -- probmed_*.tar.gz
test "$#" = 1

tar -xzf "$1"
status=0
Rscript --vanilla "$root/scripts/cran-core/contract.R" archive || status=1
Rscript --vanilla "$root/scripts/cran-core/contract.R" dependencies
R_LIBS_SITE="$scratch/lib" R_LIBS_USER="$scratch/lib" R_LIBS="$scratch/lib" R CMD INSTALL --library="$scratch/lib" "$1"
Rscript --vanilla "$root/scripts/cran-core/contract.R" dev
R_LIBS_SITE="$scratch/lib" R_LIBS_USER="$scratch/lib" R_LIBS="$scratch/lib" \
  Rscript --vanilla "$root/scripts/cran-core/contract.R" installed
exit "$status"
