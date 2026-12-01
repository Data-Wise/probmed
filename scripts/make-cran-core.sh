#!/usr/bin/env bash
# Reduce the current tree to the CRAN core: pmed() only, no modern estimands, no parallel
# mediation. Idempotent: running it twice leaves no diff. Plan: tasks/plan-cran-production.md.
#
# Usage (from the repo root, on the `production` branch): scripts/make-cran-core.sh [version]
# Needs roxygen2 7.3.3 in $ROXY_LIB (default ~/.r-lib-roxy733); 8.x rewrites unrelated Rd.
set -euo pipefail

VERSION="${1:-0.5.0}"
ROXY_LIB="${ROXY_LIB:-$HOME/.r-lib-roxy733}"

[ -f DESCRIPTION ] && grep -q '^Package: probmed' DESCRIPTION || { echo "run from the probmed root" >&2; exit 1; }
branch="$(git branch --show-current)"
case "$branch" in main|dev) echo "refusing to run on $branch" >&2; exit 1 ;; esac

# 1. Files that are dropped outright.
rm -f R/sobol-pmed.R R/gauge-pmed.R R/wasserstein-pmed.R R/wasserstein-observed.R R/rg-flow.R \
      R/incremental-pmed.R R/incremental-sensitivity.R R/corner.R R/sensitivity.R \
      R/compute-parallel.R R/compute-parallel-mbco.R R/data.R data/multilevel_designs.rda
rmdir data 2>/dev/null || true
(cd tests/testthat && rm -f helper-parallel.R helper-rg.R test-data-multilevel-designs.R \
      test-gauge-pmed.R test-incremental-pmed.R test-incremental-sensitivity.R test-pmed-parallel.R \
      test-rg-flow.R test-sensitivity.R test-sobol-pmed.R test-wasserstein-observed.R \
      test-wasserstein-pmed.R test-docs-site.R)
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
drop <- c("## Two mediators", "## Tipping point for unmeasured M-Y confounding (mean-based shares)",
          "## Weak identification check")
keep <- rep(TRUE, length(x))
h2 <- grep("^## ", x)
for (h in drop) {
  i <- which(x == h)
  if (length(i)) {
    nxt <- h2[h2 > i][1]
    keep[i:(nxt - 1L)] <- FALSE
  }
}
writeLines(x[keep], "vignettes/cookbook.qmd")'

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

# 3e. Suggests used only by dropped code.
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
  "    mediation-only and 0.5 means no mediation. Gaussian and binary mediators and outcomes with",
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

# 5. Regenerate NAMESPACE and man/ with the pinned roxygen2.
rm -rf man/*.Rd NAMESPACE
Rscript --vanilla -e '
.libPaths(c(path.expand(commandArgs(TRUE)[1]), .libPaths()))
stopifnot(as.character(packageVersion("roxygen2")) == "7.3.3")
roxygen2::roxygenise()' "$ROXY_LIB"

echo "cran-core tree built (version $VERSION)"
