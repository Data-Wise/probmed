<!--
DRAFT, 2026-11-30. Not for submission: no CRAN submission is authorized (see
.STATUS and tasks/plan-cran-prep.md). Fill the bracketed [P6] results from the
final full build; do not claim a status that has not been run on the final tarball.
-->

## Release summary

probmed 0.4.2 is a new submission. It computes P_med, a scale-free probabilistic
effect size for causal mediation, for Gaussian and binary outcomes, with
parametric and nonparametric bootstrap intervals and a deterministic
likelihood-ratio (MBCO) interval for the Gaussian single-mediator model. Model
extraction uses the CRAN package medfit.

## Test environments

Evidence recorded so far (all with medfit installed from GitHub tag v0.20.0, so
these do not yet cover the CRAN-only dependency path):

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

[P6] Final results on the submission tarball (built with vignettes), to fill:
`R CMD check --as-cran` status line, platforms, and any NOTEs with explanations.

## R CMD check results

[P6] Replace with the final status line. Known so far:

* NOTE, "CRAN incoming feasibility": new submission.
* Two README URLs that returned HTTP 503 in the scratch run were removed in
  46b1297; confirm the URL check is clean in the final run.

## Downstream dependencies

None. This is a new submission.
