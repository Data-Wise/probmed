#!/usr/bin/env bash
# Usage: bash scripts/test-cran-core.sh <trusted local dev revision> [--baseline]
# --baseline compares the committed package to fresh output, then builds the commit.
# PROBMED_KEEP_ARTIFACTS=1 retains the checked archive and package inputs privately.
set -euo pipefail
if [[ -n ${GIT_DIR:-}${GIT_WORK_TREE:-}${GIT_INDEX_FILE:-}${GIT_COMMON_DIR:-} ]]; then
  echo "refusing inherited Git workspace overrides" >&2
  exit 1
fi
if [[ $# -lt 1 || $# -gt 2 || ( $# == 2 && $2 != --baseline ) ]]; then
  echo "usage: bash scripts/test-cran-core.sh <revision> [--baseline]" >&2
  exit 2
fi
launcher="${BASH_SOURCE[0]}"
[[ "$launcher" == /* ]] || launcher="$PWD/$launcher"
root="$(git rev-parse --show-toplevel)"
cd "$root"
[[ -n "$(git branch --show-current)" ]] || { echo "detached packaging checkout" >&2; exit 1; }
state="$(git status --porcelain --untracked-files=all)"
[[ -z "$state" ]] || { echo "dirty packaging checkout" >&2; exit 1; }
rev="$(git rev-parse --verify --end-of-options "${1}^{commit}")"
pack="$(git rev-parse --verify HEAD)"
echo "Core input $rev, packaging commit $pack"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/probmed-contract.XXXXXXXX")"
scratch="$(cd "$scratch" && pwd -P)"
trap 'rm -rf "$scratch"' EXIT
mkdir "$scratch"/{dev,pack,lib}
extract_commit() {
  local links
  links="$(git ls-tree -r "$1" | awk '$1 == "120000" {print}')"
  [[ -z "$links" ]] || { echo "symlink in input" >&2; exit 1; }
  git archive "$1" | tar -xf - -C "$2"
}
extract_commit "$pack" "$scratch/pack"
cmp "$scratch/pack/scripts/test-cran-core.sh" "$launcher"
extract_commit "$rev" "$scratch/dev"
if [[ -e "$scratch/dev/.cran-core" ]]; then
  echo "dev input contains .cran-core" >&2
  exit 1
fi
Rscript --vanilla -e 'cat(R.version.string, "medfit", as.character(packageVersion("medfit")), "\n")'
cd "$scratch"

# Create a new, clean fixture for each invocation, even for a second pass.
generate() (
  local source=$1 log=$2
  mkdir core
  tar -C "$source" --exclude=.git -cf - . | tar -xf - -C core
  if [[ "$source" == dev ]]; then
    mkdir -p core/scripts/cran-core
    cp pack/scripts/make-cran-core.sh core/scripts/
    cp -R pack/scripts/cran-core/. core/scripts/cran-core/
    cp pack/tests/testthat/test-core-only.R core/tests/testthat/
  fi
  cd core
  git init -q
  git symbolic-ref HEAD refs/heads/fixture
  git add -f .
  git -c user.name=Fixture -c user.email=fixture@example.invalid commit -qm fixture
  git rev-parse HEAD > .git/probmed-core-fixture
  PROBMED_CORE_FIXTURE="$PWD" bash ../pack/scripts/make-cran-core.sh > "../$log" 2>&1 ||
    { tail "../$log"; exit 1; }
  test ! -e .git/probmed-core-fixture
)
package_files=(.Rbuildignore .cran-core DESCRIPTION LICENSE NAMESPACE NEWS.md README.md
               _pkgdown.yml cran-comments.md R inst man tests vignettes)
if [[ ${2:-} == --baseline ]]; then
  generate dev comparison.log
  for path in "${package_files[@]}"; do
    diff -qr "core/$path" "pack/$path"
  done
  echo "PASS committed package matches fresh output"
  mv core comparison
  cp -R pack core
else
  generate dev first.log
  mv core first
  generate dev repeat.log
  diff -qr -x .git first core
  echo "PASS independent regeneration"
  mv core repeat
  generate first second.log
  diff -qr -x .git first core
  echo "PASS second-pass idempotence"
fi
if [[ ${PROBMED_KEEP_ARTIFACTS:-0} == 1 ]]; then
  mkdir snapshot
  (cd core && tar -cf - "${package_files[@]}") | tar -xf - -C snapshot
fi
export NOT_CRAN=true
Rscript --vanilla "$scratch/pack/scripts/cran-core/contract.R" fixtures
R CMD build --no-manual core
set -- probmed_*.tar.gz
test "$#" = 1

tar -xzf "$1"
status=0
Rscript --vanilla "$scratch/pack/scripts/cran-core/contract.R" archive || status=1
Rscript --vanilla "$scratch/pack/scripts/cran-core/contract.R" dependencies
R_LIBS_SITE="$scratch/lib" R_LIBS_USER="$scratch/lib" R_LIBS="$scratch/lib" R CMD INSTALL --library="$scratch/lib" "$1"
Rscript --vanilla "$scratch/pack/scripts/cran-core/contract.R" dev
R_LIBS_SITE="$scratch/lib" R_LIBS_USER="$scratch/lib" R_LIBS="$scratch/lib" \
  Rscript --vanilla "$scratch/pack/scripts/cran-core/contract.R" installed
Rscript --vanilla "$scratch/pack/scripts/cran-core/contract.R" delivery
if [[ $status == 0 ]]; then
  for article in confidence-intervals cookbook introduction technical-note-estimand; do
    Rscript --vanilla "$scratch/pack/scripts/cran-core/examples.R" lib "$article"
  done
  bash "$scratch/pack/scripts/cran-core/mutations.sh"
  if command -v sha256sum >/dev/null; then
    sha256sum "$1"
  else
    shasum -a 256 "$1"
  fi
  if [[ ${PROBMED_KEEP_ARTIFACTS:-0} == 1 ]]; then
    output="$(mktemp -d "${TMPDIR:-/tmp}/probmed-verified.XXXXXXXX")"
    mv snapshot "$1" "$output/"
    echo "Verified files: $output"
  fi
fi
exit "$status"
