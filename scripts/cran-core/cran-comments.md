<!--
DRAFT, 2026-11-30. Not for submission: no CRAN submission is authorized. Every result below was
measured on commit 76633b0 of the `production` branch; regenerate the tarball and re-verify each
claim after any later change. Not yet run: win-builder (release, devel).
-->

## Release summary

probmed 0.5.0 is a new submission. It computes P_med, a scale-free probabilistic effect size for
causal mediation, for Gaussian and binary mediators and outcomes, with bootstrap intervals and a
deterministic likelihood-ratio (MBCO) interval for the Gaussian single-mediator model. Model
extraction uses the CRAN package medfit (>= 0.21.3).

## Test environments

* Local, macOS, R 4.6.2, CRAN medfit 0.21.3: `R CMD check --as-cran` on the tarball built with
  vignettes, run with `NOT_CRAN=true`.
* GitHub Actions R-CMD-check, run 46531101019 on commit 76633b0: macOS (R release), Windows (R
  release), Ubuntu (R release, R devel, R oldrel-1). All five jobs passed.

## R CMD check results

Local: 0 errors, 0 warnings, 1 NOTE.

* NOTE, "CRAN incoming feasibility": new submission.

The five vignettes use the quarto engine. `R CMD check` rebuilds them when quarto is available and
skips the rebuild otherwise, using the prebuilt `inst/doc` shipped in the tarball.

## Downstream dependencies

None. This is a new submission.
