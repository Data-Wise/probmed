#!/usr/bin/env bash
# Run from the packaging root. Content cases stay red through phase 2.
set -euo pipefail
root="$(git rev-parse --show-toplevel)"
cd "$root"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/probmed-contract.XXXXXXXX")"
scratch="$(cd "$scratch" && pwd -P)"
trap 'rm -rf "$scratch"' EXIT
failures=0
fail() { echo "FAIL $1"; failures=$((failures + 1)); }

# Tiny disposable repos. The old generator removes the sentinel before failing.
guard_case() (
  cd "$scratch"
  mkdir core
  cd core
  git init -q -b fixture
  mkdir -p R scripts/cran-core tests/testthat
  echo 'Package: probmed' > DESCRIPTION
  echo original > R/sensitivity.R
  cp "$root/scripts/"{make,test}-cran-core.sh scripts/
  echo '# placeholder' > tests/testthat/test-core-only.R
  echo '# placeholder' > scripts/cran-core/contract.R
  echo '*.ignored' > .gitignore
  git add .
  git -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm fixture
  git rev-parse HEAD > .git/probmed-core-fixture
  export PROBMED_CORE_FIXTURE="$PWD"
  case "$1" in
    detached) git switch -q --detach ;;
    feature) git branch -m feature ;;
    unmarked) rm .git/probmed-core-fixture ;;
    mismatch) export PROBMED_CORE_FIXTURE="$scratch/other" ;;
    modified) echo changed >> R/sensitivity.R ;;
    staged) echo changed >> R/sensitivity.R; git add R/sensitivity.R ;;
    untracked) echo new > README.md ;;
    ignored) echo new > backup.ignored ;;
    dirty-tools)
      echo 'echo DIRTY-GENERATOR; exit 73' > scripts/make-cran-core.sh
      if bash scripts/test-cran-core.sh HEAD > ../log 2>&1; then exit 1; fi
      grep -q 'dirty packaging' ../log || { tail -4 ../log; exit 1; }
      exit 0 ;;
  esac
  cp R/sensitivity.R ../sentinel
  if bash scripts/make-cran-core.sh > ../log 2>&1; then exit 1; fi
  cmp -s R/sensitivity.R ../sentinel || { echo 'sentinel lost'; exit 1; }
  grep -q 'refusing' ../log
)

if [[ ${1:-all} != content ]]; then
  for name in detached feature unmarked mismatch modified staged untracked ignored dirty-tools; do
    # Keep errexit active inside the fixture even when a failure is expected.
    set +e
    (set -e; guard_case "$name")
    code=$?
    set -e
    if ((code)); then fail "$name"; else echo "PASS $name"; fi
    mv "$scratch/core" "$scratch/$name"
  done
fi

if [[ ${1:-all} != safety ]]; then
  cd "$scratch"
  mkdir -p core/R probmed/{R,inst,man,vignettes,tests/testthat}
  echo 'Core package' > core/README.md
  printf 'Imports: S7\nSuggests: knitr\n' > probmed/DESCRIPTION
  printf 'export(%s)\n' pmed PmedResult extract_mediation > probmed/NAMESPACE
  touch probmed/tests/testthat/{test-mbco-null,test-pmed-mbco,test-core-only}.R
  printf '## Missing values\n## Reproducibility\n' > probmed/vignettes/cookbook.qmd
  contract() { Rscript --vanilla "$root/scripts/cran-core/contract.R" archive > log 2>&1; }
  contract || { cat log; exit 1; }
  echo 'PASS clean control'
  for name in retained prose relocated; do
    case "$name" in
      retained)
        path=probmed/vignettes/technical-note-validation.qmd
        git -C "$root" show HEAD:vignettes/technical-note-validation.qmd > "$path" ;;
      prose)
        path=probmed/vignettes/introduction.qmd
        echo 'Synthetic WaSsErStEiN marker' > "$path" ;;
      relocated)
        mkdir -p probmed/inst/results
        path=probmed/inst/results/synthetic.csv
        echo placeholder > "$path" ;;
    esac
    if contract || ! grep -Fq "$(basename "$path")" log; then
      fail "$name"
    else
      echo "PASS $name"
    fi
    rm "$path"
  done
fi
exit "$failures"
