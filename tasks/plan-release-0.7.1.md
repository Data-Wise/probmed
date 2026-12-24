# Release plan: probmed v0.7.1 (GitHub release only)

Requested by the author 2026-12-21 ("yes, plan 0.7.1 and open the X:M issue"), after #209, #210 and the two refit
gaps were fixed on `dev` (see the 2026-12-21 (#209), (#210) and (refit gaps) entries in `.STATUS`). **This plan
prepares the release branch and the release PR.** Creating the branch and opening the PR start on the author's
go-ahead; merging the PR, tagging and creating the GitHub release each wait for the author's go-ahead at that step.
Not authorized and not part of this plan: CRAN submission, win-builder, the pmed manuscript.

Template: `tasks/plan-release-0.7.0.md` (mechanics in memory `release-mechanics-and-badge-route`). Gate: ADR-004
(G0, G1, G2, G4, G5, G9, G10). `release-gate` and `ubuntu-latest (release)` are required checks on `main`.

## Scope (all on `dev`, 10 commits ahead of `origin/main` at `2fafc4c`)

A patch release of bug fixes. No export or data set is added or removed (`NAMESPACE` and `data/` equal
`origin/main`), so G4 needs no new names.

- #209 (PR #213): `pmed()` checks a bare additive extract against an unweighted refit of its stored data; a
  mismatch (weights, an offset, a `subset =` fit) stops, and an unverifiable extract warns after the computation.
- #210 (PR #214): a bare extract fitted while a base function such as `log()` was redefined stops through the same
  check; the parallel residual-correlation diagnostic is marked unchecked when the rebuilt a paths disagree.
- Refit gaps (PR #215): formula-interface extracts are refitted on their saved design; an unusable saved design
  stops instead of being rebuilt; `pmed_probability_sensitivity()` uses the same check.

**Patch, not minor (decision for the author at R1).** No new argument, class or estimand. The fixes do change
behavior for some inputs that 0.7.0 accepted: weighted, offset or `subset =` bare extracts now stop; the sensitivity
analysis rejects an intercept-only offset and runs some bare extracts unverified. These inputs gave estimates for a
different model, so they are treated as bug fixes. The NEWS lead bullet names them.

**Known limitation, not in this release:** #216 (a marked `X:M` extract skips the refit check). It predates 0.7.0;
untouched formula and converter results are unaffected. Fixing it first delays 0.7.1 by a spec, review and fix cycle.

## Steps

- [x] **R0. Release branch (Author's go-ahead, given 2026-12-21).** Create `release/0.7.1` from verified `dev`; it is the head of the
  release PR into `main` (as for #197 and #208). R1 to R4 are commits on this branch.
- [x] **R1. NEWS header.** `# probmed (development version)` becomes `# probmed 0.7.1`; add a lead bullet naming the
  patch scope, the inputs that now stop and the evidence of unchanged estimates (R4). Check every claim in the
  section against the code, including the #210 bullet's wording on parallel mediation.
- [x] **R2. Version bump.** `DESCRIPTION` `Version: 0.7.1`; then grep the repo for `0.7.0.9000` and fix any live
  reference (history in `.STATUS`, `NEWS.md` and `tasks/` stays).
- [x] **R3. `.STATUS` entry** for the release branch.
- [x] **R4. Local checks on this tree.** Full suite with `NOT_CRAN=true`, `scripts/run-tests-no-skip.R` with
  `GITHUB_BASE_REF=main`, `scripts/release-gate.R . --base-version 0.7.0` with `origin/main`'s NAMESPACE and data
  list, `rcmdcheck --no-manual`, and `Rscript scripts/parity-manuscript.R` (report every DRIFT row in the PR).
  Invariance against `v0.7.0`: seeded fits under all five methods for an additive formula fit, an `X:M` formula fit, a
  binary-mediator fit and a bare unweighted extract give identical estimate, interval and `ie_estimate`. Record
  counts in the release record. Then a local `pkgdown::build_site()` (both flavors with
  `scripts/build-flavor-sites.sh`, G9 with `scripts/check-built-site.R` against the build library) and a read of
  the rendered `pmed()` and `pmed_probability_sensitivity()` help.
- [x] **R5. Release PR** `release/0.7.1` into `main`, titled `Release: v0.7.1`. Hosted matrix, `release-gate` and
  `parity-manuscript` (the PR touches `R/compute-core.R`) green on the PR head. If anything fails, fix on `dev`,
  merge `dev` into the branch (no force-push), re-run. Do not merge red.
- [x] **R6. Adversarial review before merge** (global rule): the full `origin/main..release/0.7.1` diff, NEWS
  claims against the code, and #216's scope note; fix or triage its findings first.
- [x] **R7. Merge into `main` with a merge commit and `--match-head-commit` (Author).** Never squash.
- [x] **R8. Tag and GitHub release `v0.7.1` (Author).** Notes drafted from NEWS, leak-scanned. Close #209 and #210
  once the release is on `main` (they stay open until then); #216 stays open.
- [x] **R9. Verify site deploy and a clean install of `v0.7.1`**, including a seeded additive formula fit that records
  `refit_verified = TRUE` and a weighted bare extract that stops.
- [x] **R10. Post-release.** `release/post-0.7.1-dev-bump` (merge `main` into `dev`, bump to `0.7.1.9000`) as a merge
  commit; update the `CLAUDE.md` Version line and `.STATUS`; CRAN stays unauthorized.

## Evidence already in hand (`dev` `2fafc4c`)

- #209 (PR #213), #210 (PR #214) and #215: each merged after a Codex review and its triage, with mutation checks that
  fail their tests.
- #215 on its branch head: suite 543 tests (testthat blocks), 0 failed, 1 skipped; rcmdcheck 0/0/0; estimates
  identical to `dev` `c7520a3` over 30 method/extract pairs; hosted `ubuntu-latest` and `windows-latest` green.
- Not yet measured: invariance against `v0.7.0` itself (R4).

## Release record

- R0 (2026-12-21): `release/0.7.1` created from `dev` `0efe16a` in the worktree `~/.git-worktrees/probmed/release-0.7.1`.
- R1 to R3: commit `e24985d`. The author kept the patch level (go-ahead for R0 to R4 as a patch release). The lead
  bullet names the inputs that now stop, the invariance result and #216; the refit-gap bullet's method list was
  corrected (it named the model bootstrap twice).
- Invariance against `v0.7.0` (both installed from source into scratch libraries): eleven seeded fits (formula:
  additive with a covariate, factor plus `log(C)`, binary mediator, binary outcome, `X:M` at `x_value` and `x_ref`;
  bare: additive, factor, binary mediator with a `glm()` outcome, `InteractionMediationData`, parallel) under all
  five methods (`n_boot = 200`, `n_sim = 2000`, `seed = 7`): 54 numeric pairs of estimate, interval, `ie_estimate`
  and bootstrap mean and SD, max |diff| 0; 4 identical expected stops (MBCO on the three binary fits, the model
  bootstrap for parallel mediation). `pmed_probability_sensitivity()` output identical on three fits. A first run of
  the bare binary-mediator case paired a `glm()` mediator with an `lm()` outcome; medfit's `extract_mediation()`
  then errors on `model_y$converged` (NULL for `lm`) under both versions; rebuilt with a `glm()` outcome.
- R4 (2026-12-21, `release/0.7.1` at `e24985d`, macOS arm64): full suite with `NOT_CRAN=true` in six parts: 543 tests
  (testthat blocks), 0 failed, 1 skipped (`test-release-version.R`, runs only on pull requests into `main`), 0 errors,
  0 warnings; `scripts/run-tests-no-skip.R` with `GITHUB_BASE_REF=main` on the workflow's six files: "89 tests in 6
  files: none failed or skipped"; `scripts/release-gate.R . --base-version 0.7.0` with `origin/main`'s NAMESPACE and
  data list: "Release gate passed."; `rcmdcheck --no-manual`: 0 errors, 0 warnings, 0 notes;
  `scripts/parity-manuscript.R`: 0 accuracy FAIL, 0 DRIFT; both site flavors built with
  `scripts/build-flavor-sites.sh` against a library holding this tree, and `scripts/check-built-site.R` (G9):
  "Built-site checks passed." Rendered: both news pages lead with `probmed 0.7.1`; the
  `pmed_probability_sensitivity()` help describes the shared refit check and the unverified cases. The `pmed()`
  formula help does not mention `refit_verified` (NEWS does); not changed.
- R5 (2026-12-21): PR #217 opened from `e24985d`; after the docs fix (#220) was merged in (`c2b4ce8`) all eight hosted
  checks passed (macOS, Ubuntu release, devel and oldrel-1, Windows, `release-gate`, `parity-manuscript`).
- R6 (2026-12-21, Codex on `c2b4ce8`): NOT READY. Blocker: the refit check never compared the `c_prime` slot (an edited
  `c_prime` moved a binary-outcome estimate from 0.5289 to 0.5018 with `refit_verified = TRUE`). Major: an absolute
  tolerance let a weighted fit pass once the outcome was rescaled by 1e-7. Major: articles promised a stop for any
  weights. Minor: troubleshooting wording and a `log(0)` example. All fixed in #222 (`bc39bc2`, tests failing first,
  estimates identical to `v0.7.0` over 54 numeric pairs). Deferred: the `LTRUE` name collision and the RNG advance from
  random terms (not reproduced; #223). The `CLAUDE.md` version line is handled at R10.
- R6 re-review (Codex on `f361ea2`, the #222 delta): NOT READY on two majors. A raw tolerance on the slot comparison let
  a 5e-7 edit of `c_prime` pass; fixed in #224 (`d882dfb`) by requiring exact copies, which medfit's lm, glm, lm plus
  glm and lavaan extracts satisfy. An offset whose effect stays within the relative coefficient tolerance (2e-6 against
  an outcome SD of 100) passes; accepted as designed, and the articles now state the tolerance. #224 on its branch: full
  suite 6379 expectations, 0 failed, 1 skipped; `rcmdcheck` 0/0/0.
- Re-run on the merged tree `f361ea2`: release gate passed; no-skip runner "89 tests in 6 files: none failed or
  skipped"; both site flavors and G9 "Built-site checks passed."; `rcmdcheck` 0/0/0; `parity-manuscript.R` 0 accuracy
  FAIL, 0 DRIFT; full suite 545 files, 6376 expectations, 0 failed, 0 skipped.
- R7 (2026-12-21): after #224 and #225 were merged in, all eight hosted checks passed on `529c1e9` and the local
  re-run there passed (release gate; no-skip runner "89 tests in 6 files: none failed or skipped"; both site flavors
  and G9; `rcmdcheck` 0/0/0; `parity-manuscript.R` 0 accuracy FAIL, 0 DRIFT). The release diff was leak-scanned
  clean. PR #217 merged into `main` as `dcb2102` with a merge commit (`--match-head-commit`); the pkgdown run on
  `main` passed.
- R8: tag `v0.7.1` and the GitHub release made from `dcb2102`, notes from NEWS (leak-scanned). #209 and #210 closed;
  #216 open.
- R9: the live site serves 0.7.1 (news page and the edited troubleshooting text). A clean install of the release
  tarball reports 0.7.1; a seeded additive formula fit records `refit_verified = TRUE` (0.5344) and a weighted bare
  extract stops. `remotes::install_github()` into a scratch library failed with "unable to install packages"; the
  tarball was installed with `R CMD INSTALL` instead.
- R10: `release/post-0.7.1-dev-bump` merges `main` into `dev`, bumps to `0.7.1.9000`, and updates the `CLAUDE.md`
  Version line and `.STATUS`.
