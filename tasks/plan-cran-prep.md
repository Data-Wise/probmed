# CRAN preparation checklist (2026-11-30)

**Status: preparation only. No CRAN submission is authorized.** The Phase 8, I7 and #47
holds stay in force; a clean check does not lift them (see `.STATUS`, `CLAUDE.md`).
CRAN is not required for the pmed manuscript, which cites the GitHub release.

## Evidence

Scratch `R CMD check --as-cran --no-manual` of `HEAD` (0.4.2) with `Remotes` stripped,
CRAN medfit 0.21.3, S7 1.0.0, R 4.6.2: 0 errors; tests OK (205 s); examples and
`--run-donttest` OK; quarto vignettes rebuild OK. The 2 WARNINGs and the vignette-index
NOTE came from building with `--no-build-vignettes`, so they are not package findings.
The remaining NOTE: new submission, plus two README URLs that returned 503.

Pooled and per-study empirical results reproduce on this stack (plug-in and bootstrap
identical at full precision; MBCO bounds within 8e-6 of the 2026-11-29 baseline).

## Tasks

- [ ] **P1. Remove `Remotes`** from `DESCRIPTION` (`Data-Wise/medfit@v0.20.0`). CRAN rejects it.
      Verify: `R CMD check` with CRAN medfit passes (done once in scratch).
- [ ] **P2. Set the medfit floor.** `Imports: medfit (>= 0.3.0)` lets CRAN users pair a
      medfit that fails to load under S7 1.0.0 (CRAN medfit 0.3.2 did, run 45563290371).
      Decide the lowest medfit version actually verified, and record how.
- [~] **P3. Rewrite `cran-comments.md`.** It is the 0.3.0 "GitHub release, Remotes NOTE" text.
      Replace with the real 0.4.2 results, test environments and the new-submission note.
      Draft written 2026-11-30 with bracketed [P6] placeholders; final results wait for P6.
- [x] **P4. Fix README links** (`README.qmd`, regenerate `README.md`; do not edit `README.md`):
      line 318 (medfit `planning/ECOSYSTEM.md`) and line 331 (`tasks/PLAN-local-ci-transition-...md`).
      Internal planning pages should not be linked from a CRAN README.
- [x] **P5. Correct the stale CI paragraph** in `README.qmd` "Development notes" (line ~330). It
      says PR validation uses the full local gate with a required status. `CLAUDE.md` records
      the opposite (2026-10-21): hosted R-CMD-check is required; the local gates are optional.
- [ ] **P6. Final full build.** `R CMD build` with vignettes, then `R CMD check --as-cran` on
      that tarball, in the tree the release ships from. Confirm the status line and counts.
- [ ] **P7. Quarto vignettes on CRAN.** `VignetteBuilder: knitr, quarto` needs quarto on the
      check machines. Not verified. Decide whether to keep it or move to knitr/rmarkdown.
- [ ] **P8. Description field.** Check it against CRAN style (it currently restates the title in
      one sentence; mention the method and references if available).
- [ ] **P9. Rerun after the final DESCRIPTION edits** on the hosted matrix (PR to `main`).

## Not in scope

Submission, release tagging, version bump and any lifting of the scientific holds need
separate explicit author authorization.
