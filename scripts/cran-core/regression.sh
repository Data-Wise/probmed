#!/usr/bin/env bash
# Run from the packaging root.
set -euo pipefail
if [[ -n ${GIT_DIR:-}${GIT_WORK_TREE:-}${GIT_INDEX_FILE:-}${GIT_COMMON_DIR:-} ]]; then
  echo "refusing inherited Git workspace overrides" >&2
  exit 1
fi
case "${1:-all}" in safety|content|all) ;; *) exit 2 ;; esac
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
  git init -q
  git symbolic-ref HEAD refs/heads/fixture
  mkdir -p R scripts/cran-core tests/testthat
  echo 'Package: probmed' > DESCRIPTION
  echo original > R/sensitivity.R
  cp "$root/scripts/"{make,test}-cran-core.sh scripts/
  echo '# placeholder' > tests/testthat/test-core-only.R
  echo '# placeholder' > scripts/cran-core/contract.R
  echo '*.ignored' > .gitignore
  if [[ "$1" == symlink ]]; then ln -s ../sentinel link; fi
  if [[ "$1" == marked-input ]]; then echo cran-core > .cran-core; fi
  git add .
  git -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm fixture
  git rev-parse HEAD > .git/probmed-core-fixture
  export PROBMED_CORE_FIXTURE="$PWD"
  case "$1" in
    stale) echo outdated > .git/probmed-core-fixture ;;
    detached) git checkout -q --detach HEAD ;;
    feature) git branch -m feature ;;
    unmarked) rm .git/probmed-core-fixture ;;
    mismatch) export PROBMED_CORE_FIXTURE="$scratch/other" ;;
    modified) echo changed >> R/sensitivity.R ;;
    staged) echo changed >> R/sensitivity.R; git add R/sensitivity.R ;;
    untracked) echo new > README.md ;;
    ignored) echo new > backup.ignored ;;
    marked-input)
      if bash scripts/test-cran-core.sh HEAD > ../log 2>&1; then exit 1; fi
      grep -Fq "dev input contains .cran-core" ../log || { tail -4 ../log; exit 1; }
      exit 0 ;;
    dirty-tools)
      echo 'echo DIRTY-GENERATOR; exit 73' > scripts/make-cran-core.sh
      if bash scripts/test-cran-core.sh HEAD > ../log 2>&1; then exit 1; fi
      grep -q 'dirty packaging' ../log || { tail -4 ../log; exit 1; }
      exit 0 ;;
  esac
  cp R/sensitivity.R ../sentinel
  if bash scripts/make-cran-core.sh > ../log 2>&1; then exit 1; fi
  cmp -s R/sensitivity.R ../sentinel || { echo 'sentinel lost'; exit 1; }
  case "$1" in
    symlink) reason='symbolic link in fixture' ;;
    detached|feature) reason='unexpected branch' ;;
    stale) reason='stale fixture marker' ;;
    unmarked) reason='missing fixture marker' ;;
    mismatch) reason='fixture path mismatch' ;;
    *) reason='dirty fixture' ;;
  esac
  grep -Fq "refusing core generation: $reason" ../log || { tail -3 ../log; exit 1; }
)

if [[ ${1:-all} != content ]]; then
  for name in symlink stale detached feature unmarked mismatch modified staged untracked ignored dirty-tools marked-input; do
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
  Rscript --vanilla "$root/scripts/cran-core/probes.R"
fi
exit "$failures"
