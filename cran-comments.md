<!--
DRAFT, 2026-11-30; updated 2026-12-14 for the core-only 0.5.0. Not for submission: no CRAN submission is authorized (see
.STATUS and tasks/plan-cran-prep.md). Fill the bracketed [P6] results from the
final full build; do not claim a status that has not been run on the final tarball.
-->

## Release summary

probmed 0.5.0 is a new submission. It contains the core `pmed()` estimator only; the earlier GitHub-only releases (0.3.0 to 0.4.2) also carried experimental estimators that are not part of this package. It computes P_med, a scale-free probabilistic
effect size for causal mediation, for Gaussian and binary outcomes, with
parametric and nonparametric bootstrap intervals and a deterministic
likelihood-ratio (MBCO) interval for the Gaussian single-mediator model. Model
extraction uses the CRAN package medfit.

## Test environments

Evidence for 0.5.0 (core-only), recorded 2026-12-14:

* GitHub R-CMD-check run 49456389775 on the `dev` to `main` pull request (#130):
  all five jobs (macOS, Windows, Ubuntu release, devel and oldrel-1) passed.
* Local `R CMD check --as-cran --no-manual` on the merged `main` tree
  (5556edd), R 4.6.2, macOS: 0 errors, 0 warnings, 1 NOTE (new submission). The
  suite ran 171 tests with 615 expectations and no failures.
* Not yet run on 0.5.0: the CRAN-only dependency path, win-builder and the
  vignette rebuild on the final tarball. The win-builder and submission holds
  stay in force.

Evidence recorded earlier on the 0.4.2 tree, before the core-only cut. It is
kept for the record and is not evidence for 0.5.0 (all with medfit installed
from GitHub tag v0.20.0, so it does not cover the CRAN-only dependency path):

* GitHub R-CMD-check run 45694007920 on commit 898ffe1: R 4.6.2 on Ubuntu,
  macOS and Windows; Ubuntu also R 4.5.3 (oldrel-1) and R 4.7.0 (devel). Every
  job reported R CMD check status OK, with 914 passing test expectations,
  4 skips and no failures or warnings.

Evidence on the CRAN-only dependency path (medfit 0.21.3 from CRAN, S7 1.0.0,
`Remotes` removed), local scratch run, R 4.6.2, macOS:

* `R CMD check --as-cran --no-manual`: 0 errors; tests, examples (including
  `--run-donttest`) and the quarto vignette rebuild passed. That run was built
  with `--no-build-vignettes`, so its two vignette WARNINGs and the vignette
  index NOTE are build artifacts and are not claimed here.

Final local run on the tarball built with vignettes from commit f415a7c (no
`Remotes`, `medfit (>= 0.21.3)`), R 4.6.2, macOS, CRAN medfit 0.21.3, S7 1.0.0:
`R CMD check --as-cran --no-manual`, status: 1 NOTE. Examples (including
`--run-donttest`), tests (186 s) and the quarto vignette rebuild (28 s) passed.
Not yet run: the hosted multi-platform matrix on this commit (plan task P9).

## R CMD check results

Status: 1 NOTE.

* NOTE, "CRAN incoming feasibility": new submission. The two README URLs that
  returned HTTP 503 earlier were removed (46b1297); the URL check reported nothing
  further.

## Downstream dependencies

None. This is a new submission.
