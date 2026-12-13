#!/usr/bin/env bash
# Run from the harness scratch directory after both clean contracts pass.
set -euo pipefail
contract="$PWD/pack/scripts/cran-core/contract.R"
mkdir mutations
cd mutations
mkdir lib
cp -R ../probmed .
cp -R ../lib/probmed lib/
ln -s ../core core

reject() {
  local mode=$1 label=$2 path=$3 code=0
  Rscript --vanilla "$contract" "$mode" > result.log 2>&1 || code=$?
  sed 's/ *$//' result.log > normalized.log
  if [[ $code != 1 ]] || ! grep -Fxq "FAIL $label 1 $path" normalized.log ||
     ! grep -Eq '^Failed contracts: 1 *$' result.log; then
    cat result.log >&2
    echo "Expected only $label to reject $path" >&2
    exit 1
  fi
  echo "PASS mutation $path"
}

mkdir probmed/inst/results
touch probmed/inst/results/synthetic.csv
reject archive "archive assets" probmed/inst/results/synthetic.csv
mv probmed/inst/results/synthetic.csv .
touch probmed/vignettes/technical-note-validation.qmd
reject archive "article inventory" probmed/vignettes/technical-note-validation.qmd
mv probmed/vignettes/technical-note-validation.qmd .

plant_link() {
  local path=$3
  cp "$path" original
  printf '\n<a href="WaSsErStEiN.html">example</a>\n' >> "$path"
  reject "$@"
  mv original "$path"
}
plant_link archive vignettes probmed/vignettes/introduction.qmd
plant_link archive documentation probmed/inst/doc/cookbook.html
plant_link archive help probmed/man/pmed.Rd
plant_link archive documentation probmed/inst/WORDLIST
plant_link delivery documentation lib/probmed/doc/introduction.html

Rscript --vanilla -e '
path <- "lib/probmed/Meta/vignette.rds"
index <- readRDS(path)
index[["Title"]][1] <- "SoBoL"
saveRDS(index, path)'
reject delivery "vignette index" Meta/vignette.rds
