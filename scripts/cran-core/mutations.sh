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

(
  mkdir -p anchors/vignettes
  cd anchors
  sed 's/^A rare outcome/Changed anchor/' ../../dev/vignettes/cookbook.qmd > vignettes/cookbook.qmd
  if Rscript --vanilla ../../pack/scripts/cran-core/docs.R > anchor.log 2>&1 ||
     ! grep -Fq "Missing documentation anchor: ^A rare outcome" anchor.log; then
    cat anchor.log >&2
    exit 1
  fi
  echo "PASS mutation missing cookbook anchor"
)

# Perturb one bootstrap draw without changing the estimate or interval.
(
  mkdir parity
  cd parity
  ln -s ../../lib lib
  Rscript --vanilla -e '
    expected <- readRDS("../../expected.rds")
    stopifnot(length(expected) > 3L, is.finite(expected[4L]))
    expected[4L] <- expected[4L] + 1
    saveRDS(expected, "expected.rds")'
  export R_LIBS_SITE="$PWD/lib" R_LIBS_USER="$PWD/lib" R_LIBS="$PWD/lib"
  reject installed "seeded bootstrap parity" "estimates differ"
)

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
cp probmed/man/probmed-package.Rd original
echo 'In Press' >> probmed/man/probmed-package.Rd
reject archive "citation status" probmed/man/probmed-package.Rd
mv original probmed/man/probmed-package.Rd
mv probmed/README.md original
sed '/medfit 0.21.3 and S7 0.2.1 on R 4.1.3/d' original > probmed/README.md
reject archive "compatibility evidence" probmed/README.md
mv original probmed/README.md
plant_link archive vignettes probmed/vignettes/introduction.Rmd
plant_link archive documentation probmed/inst/doc/cookbook.html
plant_link archive help probmed/man/pmed.Rd
plant_link archive documentation probmed/inst/WORDLIST
plant_link delivery documentation lib/probmed/doc/introduction.html
plant_link delivery "installed metadata" lib/probmed/INDEX
touch lib/probmed/unexpected.csv
reject delivery "installed inventory" lib/probmed/unexpected.csv
mv lib/probmed/unexpected.csv .

# Build a real help database with a contaminated topic, leaving the clean
# installation and the archive contract untouched.
mkdir -p altered/lib
cp -R probmed altered/
printf '\\section{Example}{WaSsErStEiN}\n' >> altered/probmed/man/pmed.Rd
R CMD INSTALL --library="$PWD/altered/lib" --no-test-load --no-byte-compile altered/probmed > install.log 2>&1 ||
  { tail install.log; exit 1; }
mv lib/probmed/help clean-help
mv altered/lib/probmed/help lib/probmed/
reject delivery "installed help" pmed.Rd
mv lib/probmed/help altered/lib/probmed/
mv clean-help lib/probmed/help

Rscript --vanilla -e '
path <- "lib/probmed/Meta/vignette.rds"
index <- readRDS(path)
index[["Title"]][1] <- "SoBoL"
saveRDS(index, path)'
reject delivery "vignette index" Meta/vignette.rds

sed 's/^VignetteBuilder: knitr$/VignetteBuilder: quarto/' ../probmed/DESCRIPTION > probmed/DESCRIPTION
reject archive "vignette builder" probmed/DESCRIPTION
sed 's/knitr (>= [0-9.-]*)/knitr (>= 1.41)/' ../probmed/DESCRIPTION > probmed/DESCRIPTION
reject archive "knitr minimum" probmed/DESCRIPTION
cp ../probmed/DESCRIPTION probmed/DESCRIPTION

touch probmed/.unexpected
reject archive "archive top level" probmed/.unexpected
mv probmed/.unexpected .
mkdir probmed/results
reject archive "archive top level" probmed/results
mv probmed/results .
mv probmed/LICENSE .
reject archive "archive top level" probmed/LICENSE
mv LICENSE probmed/
sed -e 's/ nloptr,//' -e 's/^Suggests: /Suggests: nloptr, /' ../probmed/DESCRIPTION > probmed/DESCRIPTION
reject archive "optimizer import" probmed/DESCRIPTION
cp ../probmed/DESCRIPTION probmed/DESCRIPTION

sed 's/(>= 2[.]25)/(>= 2.11)/' ../probmed/DESCRIPTION > probmed/DESCRIPTION
reject archive "rmarkdown minimum" probmed/DESCRIPTION
sed 's/(>= 3[.]2[.]2)/(>= 3.0.0)/' ../probmed/DESCRIPTION > probmed/DESCRIPTION
reject archive "testthat minimum" probmed/DESCRIPTION
cp ../probmed/DESCRIPTION probmed/DESCRIPTION
