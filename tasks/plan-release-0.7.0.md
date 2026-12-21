# Release plan: probmed v0.7.0 (GitHub release only)

Requested by the author 2026-12-21 ("Record + plan 0.7.0"), after the additive IE coverage check (see the
2026-12-21 (coverage) entry in `.STATUS`) found the open coverage shortfall consistent with sampling variation. **This plan prepares the
release branch and the release PR.** Merging the PR, tagging and creating the GitHub release each wait for the author's
go-ahead at that step. Not authorized and not part of this plan: CRAN submission, win-builder, the pmed manuscript.

Template: `tasks/plan-release-0.6.2.md` (mechanics in memory `release-mechanics-and-badge-route`). Gate: ADR-004
(G0, G1, G2, G4, G5, G9, G10). `release-gate` and `ubuntu-latest (release)` are required checks on `main`.

## Scope (all on `dev`, 18 commits ahead of `origin/main` at `f89d434`)

A minor release (spec `tasks/SPEC-xm-interaction-2026-12-20.md`, open question 2: new argument, new accepted class,
new estimand variant):

- #192: `pmed()` accepts a treatment-by-mediator term for a Gaussian mediator and outcome under all five methods
  (PRs #204, #205, #206); new argument `outcome_treatment` (named `hold_at` until the pre-release rename on
  `feature/outcome-treatment`, which stops on the old name); `pmed()` accepts a medfit `InteractionMediationData`.
- The clearer parallel-fit refit error (GLS pattern) already in the development NEWS section.
- No export or data set is added or removed (`NAMESPACE` and `data/` equal `origin/main`), so G4 needs no new names.

## Steps

- [x] **Pre-R0. Rename `hold_at` to `outcome_treatment`** (author's decision 2026-12-21; PR into `dev`). Result
  fields `outcome_treatment` (rule) and `outcome_treatment_level` (value of `h`); the `print()` MBCO note on
  near-double-null coverage is hedged (Codex review 2, open finding).
- [x] **R0. Release branch.** After the review fixes are on `dev`, create `release/0.7.0` from verified `dev`;
  it is the head of the release PR into `main` (as for #186 and #197). R1 to R4 are commits on this branch.
- [x] **R1. NEWS header.** `# probmed (development version)` becomes `# probmed 0.7.0`; add a lead bullet naming the
  minor-release scope. Check every claim in the section against the code.
- [x] **R2. Version bump.** `DESCRIPTION` `Version: 0.7.0`; then grep the repo for `0.6.2.9000` and fix any
  live reference (history in `.STATUS`, `NEWS.md` and `tasks/` stays).
- [x] **R3. `.STATUS` entry** for the release branch.
- [x] **R4. Local checks on this tree.** Full suite with `NOT_CRAN=true`, `scripts/run-tests-no-skip.R` with
  `GITHUB_BASE_REF=main`, `scripts/release-gate.R . --base-version 0.6.2` with `origin/main`'s NAMESPACE and data
  list, `rcmdcheck --no-manual`, and `Rscript scripts/parity-manuscript.R` (report every DRIFT row in the PR).
  Record counts in the release record.
  Then a local `pkgdown::build_site()` and a read of the rendered `pmed()` help (interaction section) and the three
  articles that describe `X:M`.
- [ ] **R5. Release PR** `release/0.7.0` into `main`, titled `Release: v0.7.0`. Hosted matrix, `release-gate` and
  `parity-manuscript` (the PR touches MBCO and core code) green on the PR head. If anything fails, fix on `dev`,
  merge `dev` into the branch (no force-push), re-run. Do not merge red.
- [x] **R6. Adversarial review before merge** (global rule); fix or triage its findings first.
  Record (2026-12-21): the Codex release review of PR #208 returned NOT READY. Blocker (reproduced): a bare
  `InteractionMediationData` with a factor covariate and outcome-only weights or `offset(0.5 * M)` was accepted
  (b used -0.098 against about 0.40). Fixed on `feature/xm-verify-unweighted`, PR #211 (squash 0b5540f into
  `dev`), after two Codex review rounds of the fix: a bare interaction extract must pass a strict consistency
  check (every coefficient, each equation's covariance block, a zero cross-equation block, both residual SDs),
  the refit no longer reuses a `(weights)` or `(offset)` term, strict matching is scoped to interaction
  extracts, and the formula interface stops on `glm()` prior weights or an offset and fits Gaussian
  identity families with `stats::gaussian()`. Evidence: full suite 6237 pass, 0 fail, 1 expected skip;
  rcmdcheck 0/0/0; six mutation checks each fail their test. Present in v0.6.2 too, so filed rather than
  fixed: #209 (additive bare extracts with weights or an offset) and #210 (a masked base function such as
  `log` in the bootstrap design rebuild). Narrowed: the NEWS lead bullet's 0.6.2 invariance claim now names
  the cases checked (re-run on the merged branch: max difference 0). Declined: an offset equal to twice the
  residuals (the numbers then equal the unweighted fit's), the marked-extract round trip (internal marker),
  and the private-content note on `tasks/` and `docs/` (already public on `dev`). Noted: a lavaan fit with an
  interaction column is an additive extract with `XM` as a covariate, as in 0.6.2. `dev` merged into the
  branch as db5d933.
- [x] **R7. Merge into `main` with a merge commit and `--match-head-commit` (Author).** Never squash.
- [x] **R8. Tag and GitHub release `v0.7.0` (Author).** Notes drafted from NEWS, leak-scanned.
- [x] **R9. Verify site deploy and a clean install of `v0.7.0`**, including a seeded `X:M` fit with `method = "plugin"`.
- [x] **R10. Post-release.** `release/post-0.7.0-dev-bump` (merge `main` into `dev`, bump to `0.7.0.9000`) as a merge
  commit; update the `CLAUDE.md` Version line and `.STATUS`; CRAN stays unauthorized.
  Record (2026-12-21): all eight checks green on PR #208 head 0ae6928 (hosted matrix release/devel/oldrel-1 on
  Ubuntu, macOS and Windows release, `release-gate`, parity on Ubuntu and Windows). R7: merged with a merge commit,
  8877976, `--match-head-commit` 0ae6928. R8: GitHub release and tag `v0.7.0` on 8877976, notes from NEWS,
  leak-scanned. R9: the `main` pkgdown run on 8877976 succeeded; the live home page shows 0.7.0 and the
  `pmed-formula` reference page documents `outcome_treatment`; `remotes::install_github("Data-Wise/probmed@v0.7.0")`
  into an empty library gives version 0.7.0, and a seeded `X:M` plug-in fit (n = 400, `seed = 1`) returns
  estimate 0.5686, `ie_estimate` 0.355 (a = 0.5, theta_M(1) = 0.7 in the simulation), rule `x_value`, h = 1.
  R10: `release/post-0.7.0-dev-bump` merges `main` into `dev` and bumps to 0.7.0.9000.

## Evidence already in hand (dev `f89d434`)

- #192 build: suite 6189 expectations, 0 failed; rcmdcheck 0/0/0; parity 0 FAIL 0 DRIFT; blind-review coverage of the
  interaction cells 0.942 to 0.970 (500 reps, n = 400).
- Additive IE coverage (2026-12-21 (coverage)): mbco 0.9480, model_bootstrap 0.9495 on 2000 fresh reps (MCSE about
  0.005), against 0.9495 for an independent Monte Carlo reference; paired McNemar p = 0.55 and 1 (no difference
  detected; equivalence not established).

## Release record

- Pre-R0 review (Codex, read-only, 2026-12-21, `dev` `f89d434` plus this plan and `.STATUS`): NOT READY, no blocker,
  five majors. Accepted: (1) `ie_estimate` is per unit of X and the bootstraps report the draw mean, so the NIE for
  a contrast is `(x_value - x_ref) * a * theta_M(h)`; (2) one pooled outcome residual SD, where the manuscript allows
  `sigma_{Y,x}` per arm; (4) the `pmed()` help says `near_double_null` means `a = theta_M(h) = 0`, but it means both
  branch LR statistics are below the cutoff; (5) the coverage wording overstated the result, and R0 was missing
  (both fixed in this plan and `.STATUS`); minors on `hold_at` with binary models, register and the README and home
  page. Declined: (3) the shared `c_prime * x_value` term in the Gaussian simulation cancels in `y_t > y_c` up to
  floating-point rounding; `test-pmed-estimand.R` checks c'-invariance and the code is unchanged since 0.6.2.
- R4 (2026-12-21, `release/0.7.0` at `b1c3838`, macOS, R 4.6): full suite with `NOT_CRAN=true` FAIL 0, ERR 0,
  SKIP 1 (`test-release-version.R:22`, runs only on pull requests into `main`), PASS 6198;
  `scripts/run-tests-no-skip.R` with `GITHUB_BASE_REF=main` on the workflow's six files: 89 tests, none failed or
  skipped; `scripts/release-gate.R . --base-version 0.6.2` with `origin/main`'s NAMESPACE and data list: passed;
  `rcmdcheck --no-manual`: 0 errors, 0 warnings, 0 notes; `scripts/parity-manuscript.R`: 0 accuracy FAIL, 0 DRIFT.
  Both site flavors built with `scripts/build-flavor-sites.sh`; `scripts/check-built-site.R` (G9) passed once the
  tree was installed in the build library. Built against the default library, G9 failed on 26 NEWS links to v0.4.x
  functions, because downlit resolved them through the locally installed probmed 0.4.2; hosted CI has no such install.
  Rendered `pmed()` help and the technical note, cookbook and home page use `outcome_treatment`; `hold_at` appears
  only in the rename note and the internal `.stop_renamed_hold_at()` page.
- Additive invariance (R1 claim): seeded fits (n = 300 with a covariate; all five methods and a binary-mediator
  parametric bootstrap) give identical estimate, interval and `ie_estimate` under `v0.6.2` and this branch.
