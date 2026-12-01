<!--
DRAFT, 2026-11-30. Not for submission: no CRAN submission is authorized. Every result below was
measured on commit 2693357 of the `production` branch unless stated; regenerate the tarball and
re-verify each claim after any later change (commits after 2693357 that touch only this file do not change the tarball). Not yet run on the final tarball: win-builder (release
fails only because CRAN's Windows binary of medfit 0.21.3 does not exist yet; see below).
-->

## Release summary

probmed 0.5.0 is a new submission. It computes P_med, a scale-free probabilistic effect size for
causal mediation, for Gaussian and binary mediators and outcomes, with bootstrap intervals and a
deterministic likelihood-ratio (MBCO) interval for the Gaussian single-mediator model. Model
extraction uses the CRAN package medfit (>= 0.21.3).

## Test environments

* Local, macOS, R 4.6.2, CRAN medfit 0.21.3: `R CMD check --as-cran` on the tarball built with
  vignettes (SHA-256 a2e0a54df5e508f60285d3d70f5ece4acd7c011a6d20369f0b6a31a454c58bb8), run with
  `NOT_CRAN=true`.
* GitHub Actions R-CMD-check, run 46555587055 on commit 2693357: macOS (R release), Windows (R
  release), Ubuntu (R release, R devel, R oldrel-1). All five jobs passed.
* win-builder, R-devel (R 4.6.x under development), earlier tarball from commit f0e222a: Status 1
  NOTE; tests and vignette rebuild passed.
* win-builder, R-release, same earlier tarball: 1 ERROR, "Package required and available but
  unsuitable version: 'medfit'". CRAN's Windows binary index for R 4.6 still listed medfit 0.3.2
  when this was run (medfit 0.21.3 was published on 2026-11-28). To be re-run once the binary is
  available.

## R CMD check results

Local: 0 errors, 0 warnings, 1 NOTE.

* NOTE, "CRAN incoming feasibility": new submission.

The win-builder NOTE additionally listed two invalid relative links in `inst/doc/cookbook.html` and
the maintainer's surname as a possibly misspelled word. The links are fixed in the tarball above; the
surname is a name.

The five vignettes use the quarto engine. `R CMD check` rebuilds them when quarto is available and
skips the rebuild otherwise, using the prebuilt `inst/doc` shipped in the tarball.

## Downstream dependencies

None. This is a new submission.
