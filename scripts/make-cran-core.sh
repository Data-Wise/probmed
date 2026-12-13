#!/usr/bin/env bash
# Internal destructive transformation. Use scripts/test-cran-core.sh from
# a clean packaging checkout. Only a one-use disposable fixture may run it.
set -euo pipefail

VERSION="${1:-0.5.0}"
ROXY_LIB="${ROXY_LIB:-$HOME/.r-lib-roxy733}"
refuse() { echo "refusing core generation: $1" >&2; exit 1; }

here="$(pwd -P)"
temp="$(cd "${TMPDIR:-/tmp}" && pwd -P)"
[[ "$here" == "$temp"/probmed-contract.????????/core ]] || refuse "outside scratch core"
[[ ${PROBMED_CORE_FIXTURE:-} == "$here" ]] || refuse "fixture path mismatch"
[[ -d .git && ! -L .git ]] || refuse "requires a standalone fixture"
[[ "$(git rev-parse --show-toplevel)" == "$here" &&
   "$(git rev-parse --absolute-git-dir)" == "$here/.git" ]] || refuse "wrong git root"
[[ "$(git branch --show-current)" == fixture ]] || refuse "unexpected branch"
marker=.git/probmed-core-fixture
[[ -f "$marker" && ! -L "$marker" ]] || refuse "missing fixture marker"
head="$(git rev-parse --verify HEAD)"
[[ "$(< "$marker")" == "$head" ]] || refuse "stale fixture marker"
state="$(git status --porcelain --untracked-files=all --ignored)"
[[ -z "$state" ]] || refuse "dirty fixture"
links="$(find . -name .git -prune -o -type l -print)"
[[ -z "$links" ]] || refuse "symbolic link in fixture"
grep -qx 'Package: probmed' DESCRIPTION || refuse "wrong package"
[[ "$VERSION" =~ ^[0-9]+([.][0-9]+)+$ ]] || refuse "invalid version"
rm "$marker"

# 1. Files that are dropped outright.
rm -f R/sobol-pmed.R R/gauge-pmed.R R/wasserstein-pmed.R R/wasserstein-observed.R R/rg-flow.R \
      R/incremental-pmed.R R/incremental-sensitivity.R R/corner.R R/sensitivity.R \
      R/sensitivity-catalog.R R/sensitivity-probability.R \
      R/compute-parallel.R R/compute-parallel-mbco.R R/data.R data/multilevel_designs.rda
rmdir data 2>/dev/null || true
(cd tests/testthat && rm -f helper-parallel.R helper-rg.R test-data-multilevel-designs.R \
      test-gauge-pmed.R test-incremental-pmed.R test-incremental-sensitivity.R test-pmed-parallel.R \
      test-rg-flow.R test-sensitivity.R test-sobol-pmed.R test-wasserstein-observed.R \
      test-wasserstein-pmed.R test-docs-site.R test-sensitivity-catalog.R _sens_ids.txt \
      test-sensitivity-probability.R test-sensitivity-probability-oracle.R)
(cd vignettes && rm -f gauge-residual.qmd incremental-pmed.qmd modern-estimands.qmd \
      parallel-mediation.qmd sensitivity-analysis.qmd start-here.qmd package-comparison.qmd)
rm -f scripts/site-guards.R scripts/check-site-links.R scripts/add-article-meta.R

# 2. Remove the ParallelMediationData method (roxygen block through the closing brace).
Rscript --vanilla -e '
x <- readLines("R/methods-pmed.R")
start <- grep("Compute parallel (joint) P_med", x, fixed = TRUE)
if (length(start)) {
  open <- grep("S7::method(pmed, medfit::ParallelMediationData)", x, fixed = TRUE)
  end <- open + which(x[(open + 1):length(x)] == "}")[1]
  x <- x[-(start:end)]
  while (length(x) && x[length(x)] == "") x <- x[-length(x)]
  writeLines(x, "R/methods-pmed.R")
}'

# 3. The package-level doc claims parallel mediation.
sed -i.bak '/Multiple mediators/d' R/probmed-package.R && rm -f R/probmed-package.R.bak

# 3b. .onLoad registers GaugePmedResult with S4; the class is dropped, so rewrite the hook.
cat > R/zzz.R <<'EOF'
.onLoad <- function(libname, pkgname) {
  # Register S7 methods for proper dispatch
  S7::methods_register()
}
EOF

# 3c. Docs: core-only README and pkgdown config from templates; cookbook sections for dropped code.
HERE="$(cd "$(dirname "$0")" && pwd)"
rm -f README.qmd
cp "$HERE/cran-core/README.md" README.md
cp "$HERE/cran-core/_pkgdown.yml" _pkgdown.yml
cp "$HERE/cran-core/NEWS.md" NEWS.md
cp "$HERE/cran-core/cran-comments.md" cran-comments.md
Rscript --vanilla -e '
x <- readLines("vignettes/cookbook.qmd")
# Identify dropped sections by their contents, independent of heading text.
h2 <- grep("^## ", x)
ends <- c(h2[-1L], length(x) + 1L)
keep <- rep(TRUE, length(x))
for (i in seq_along(h2)) {
  section <- h2[i]:(ends[i] - 1L)
  if (any(grepl("parallel-mediation[.]html|ward_residual[(]|pmed_(probability_)?sensitivity[(]|sensitivity_catalog[(]", x[section]))) {
    keep[section] <- FALSE
  }
}
stopifnot(all(c("## Missing values", "## Reproducibility") %in% x[keep]))
writeLines(x[keep], "vignettes/cookbook.qmd")'

sed -i.bak 's/0\.5 meaning no mediation effect/0.5 as the neutral score/' vignettes/introduction.qmd
sed -i.bak 's|calibration harness (.inst/sim/calibration/calib_mbco_null[.]R.)|calibration harness|' R/compute-mbco.R
rm -f R/compute-mbco.R.bak

# 3d. Vignette text that points at dropped articles.
sed -i.bak 's#read \[Comparing probmed Workflows\](package-comparison.html)#read [Choosing a confidence interval](confidence-intervals.html)#' \
  vignettes/lavaan-integration.qmd vignettes/mediation-integration.qmd
Rscript --vanilla -e '
f <- "vignettes/technical-note-estimand.qmd"
x <- readLines(f)
x <- sub("not testable; use$", "not testable.", x)
i <- grep("[sensitivity analysis](sensitivity-analysis.html)", x, fixed = TRUE)
if (length(i)) x <- x[-i]
j <- grep("^## Relation to other estimands", x)
if (length(j)) x <- x[-(j:(j + 4L))]
writeLines(x, f)'
sed -i.bak -e 's#(lavaan-integration.html)#(https://data-wise.github.io/probmed/articles/lavaan-integration.html)#' \
  -e 's#(mediation-integration.html)#(https://data-wise.github.io/probmed/articles/mediation-integration.html)#' vignettes/cookbook.qmd
rm -f vignettes/*.bak

# 3e. Core plots use qualified base graphics calls. Restore core metadata.
sed -i.bak -e '/^    graphics,$/d' -e '/^    grDevices,$/d' DESCRIPTION
sed -i.bak -e '/^    alabama,$/d' -e '/^    EValue (>= 4.1.0),$/d' -e '/^    xml2,$/d' -e '/^    yaml$/d' DESCRIPTION
sed -i.bak -e 's/^    quarto,$/    quarto/' DESCRIPTION
rm -f DESCRIPTION.bak

# 3f. CRAN-style Description field (replaces everything up to the License field).
Rscript --vanilla -e '
x <- readLines("DESCRIPTION")
a <- grep("^Description:", x); b <- grep("^License:", x)
new <- c("Description: Computes P_med, a scale-free probabilistic effect size for causal mediation.",
  "    With treatment held at its treated level for both potential outcomes, P_med is the",
  "    probability that the outcome under the mediator\x27s treated level exceeds the outcome under",
  "    its control level, with ties counted as one half. The direct effect cancels, so P_med is",
  "    mediation-only, with 0.5 as the neutral score. Gaussian and binary mediators and outcomes with",
  "    covariates are supported, from formulas or from mediation structures extracted with",
  "    \x27medfit\x27. Intervals come from parametric and nonparametric bootstrap, a model-based",
  "    bootstrap, and a deterministic likelihood-ratio interval (model-based constrained",
  "    optimization; Tofighi and Kelley (2020) <doi:10.1037/met0000259>).")
writeLines(c(x[seq_len(a - 1L)], new, x[b:length(x)]), "DESCRIPTION")'

# 4. DESCRIPTION: version and build marker (line edits keep the file's formatting).
sed -i.bak -e "s/^Version: .*/Version: $VERSION/" DESCRIPTION
# The build marker is a root file excluded from the tarball, not a DESCRIPTION field (CRAN sees DESCRIPTION).
sed -i.bak -e '/^Config\/probmed\/build:/d' DESCRIPTION
printf 'cran-core\n' > .cran-core
grep -qxF '^\.cran-core$' .Rbuildignore || printf '^\.cran-core$\n' >> .Rbuildignore
rm -f DESCRIPTION.bak

# The two scorer tests run from source with their offline fixtures.
for rule in '^inst/sim$' '^tests/testthat/test-mbco-null-(score|t5-baseline)\.R$'; do
  grep -qxF "$rule" .Rbuildignore || printf '%s\n' "$rule" >> .Rbuildignore
done

# 5. Regenerate NAMESPACE and man/ with the pinned roxygen2.
rm -rf man/*.Rd NAMESPACE
Rscript --vanilla -e '
.libPaths(c(path.expand(commandArgs(TRUE)[1]), .libPaths()))
stopifnot(as.character(packageVersion("roxygen2")) == "7.3.3")
roxygen2::roxygenise()' "$ROXY_LIB"

echo "cran-core tree built (version $VERSION)"
