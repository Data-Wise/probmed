# CRAN preparation checklist (2026-11-30)

**Status: preparation only. No CRAN submission is authorized.** The Phase 8, I7 and #47
holds stay in force; a clean check does not lift them (see `.STATUS`, `CLAUDE.md`).
CRAN is not required for the pmed manuscript, which cites the GitHub release.

Follow [ADR-003](../docs/decisions/ADR-003-core-and-experimental.md) and the [production plan](plan-cran-production.md) for the
core-only candidate. The checks below record earlier preparation. Rerun the
required checks on the exact candidate before author review. The archive
stays frozen. The win-builder and submission holds remain in effect.

## Historical evidence

Scratch `R CMD check --as-cran --no-manual` of `HEAD` (0.4.2) with `Remotes` stripped,
CRAN medfit 0.21.3, S7 1.0.0, R 4.6.2: 0 errors; tests OK (205 s); examples and
`--run-donttest` OK; quarto vignettes rebuild OK. The 2 WARNINGs and the vignette-index
NOTE came from building with `--no-build-vignettes`, so they are not package findings.
The remaining NOTE: new submission, plus two README URLs that returned 503.

Pooled and per-study empirical results reproduce on this stack (plug-in and bootstrap
identical at full precision; MBCO bounds within 8e-6 of the 2026-11-29 baseline).

## Tasks

- [x] **P1. Remove `Remotes`** from `DESCRIPTION` (`Data-Wise/medfit@v0.20.0`). CRAN rejects it.
      Verify: `R CMD check` with CRAN medfit passes (done once in scratch).
- [x] **P2. Set the medfit floor** (decided 2026-11-30; the `DESCRIPTION` edit goes with P1).
      CRAN has medfit 0.2.1, 0.3.2 (archive) and 0.21.3 (current). Under S7 1.0.0, 0.3.2 fails
      to install: "Class union has not been registered with S4; please call S4_register(...)"
      (scratch install, lazy loading failed; hosted run 45563290371 also failed). 0.21.3 installs
      and passed the full check and tests. So `medfit (>= 0.3.0)` admits a broken CRAN version.
      Recommended floor: `medfit (>= 0.21.3)`, the only CRAN version verified to install and pass.
      `>= 0.20.0` is verified only through the GitHub tag in hosted CI, not CRAN, so it is not
      the defensible CRAN floor. When applying: also update the README ecosystem table
      ("probmed requires medfit >= 0.3.0", README.qmd line 312) and the CLAUDE.md line.
- [~] **P3. Rewrite `cran-comments.md`.** It is the 0.3.0 "GitHub release, Remotes NOTE" text.
      Replace with the real 0.4.2 results, test environments and the new-submission note.
      Draft written 2026-11-30 with bracketed [P6] placeholders; final results wait for P6.
- [x] **P4. Fix README links** (`README.qmd`, regenerate `README.md`; do not edit `README.md`):
      line 318 (medfit `planning/ECOSYSTEM.md`) and line 331 (`tasks/PLAN-local-ci-transition-...md`).
      Internal planning pages should not be linked from a CRAN README.
- [x] **P5. Correct the stale CI paragraph** in `README.qmd` "Development notes" (line ~330). It
      says PR validation uses the full local gate with a required status. `CLAUDE.md` records
      the opposite (2026-10-21): hosted R-CMD-check is required; the local gates are optional.
- [x] **P6. Final full build.** `R CMD build` with vignettes, then `R CMD check --as-cran` on
      that tarball, in the tree the release ships from. Confirm the status line and counts.
      Done 2026-11-30 on f415a7c (local, macOS, R 4.6.2): Status 1 NOTE (new submission), 0 errors,
      0 warnings; tests 186 s, vignettes rebuilt. Hosted matrix still to run (P9).
- [ ] **P7. Quarto vignettes on CRAN.** `VignetteBuilder: knitr, quarto` needs quarto on the
      check machines. Not verified. Decide whether to keep it or move to knitr/rmarkdown.
- [ ] **P8. Description field.** Check it against CRAN style (it currently restates the title in
      one sentence; mention the method and references if available).
- [ ] **P9. Verify the exact candidate** in the hosted matrix through the authorized production validation route.

## Not in scope

Submission, release tagging, version bump and any lifting of the scientific holds need
separate explicit author authorization.

## Decision 2026-11-30: R 4.1.3 not pursued

Hopper has no R below 4.2.0, and a local R 4.1.3 extraction was blocked on a hardcoded gfortran path and an
nloptr build. The author decided to keep `Depends: R (>= 4.1)` and the README caveat that medfit 0.21.3 was not
rechecked on R 4.1.3, and to stop the hunt. Earlier evidence stands: R 4.1.3 with S7 0.2.2 and medfit 0.20.0
passed clean install, a deterministic MBCO fit and both Sobol message checks (`tasks/plan-mediationverse-compat.md`).
S7 1.0.0, the current CRAN version, needs R >= 4.2, so an R 4.1 user installs the older S7.
