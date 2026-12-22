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

- [ ] **R0. Release branch (Author's go-ahead).** Create `release/0.7.1` from verified `dev`; it is the head of the
  release PR into `main` (as for #197 and #208). R1 to R4 are commits on this branch.
- [ ] **R1. NEWS header.** `# probmed (development version)` becomes `# probmed 0.7.1`; add a lead bullet naming the
  patch scope, the inputs that now stop and the evidence of unchanged estimates (R4). Check every claim in the
  section against the code, including the #210 bullet's wording on parallel mediation.
- [ ] **R2. Version bump.** `DESCRIPTION` `Version: 0.7.1`; then grep the repo for `0.7.0.9000` and fix any live
  reference (history in `.STATUS`, `NEWS.md` and `tasks/` stays).
- [ ] **R3. `.STATUS` entry** for the release branch.
- [ ] **R4. Local checks on this tree.** Full suite with `NOT_CRAN=true`, `scripts/run-tests-no-skip.R` with
  `GITHUB_BASE_REF=main`, `scripts/release-gate.R . --base-version 0.7.0` with `origin/main`'s NAMESPACE and data
  list, `rcmdcheck --no-manual`, and `Rscript scripts/parity-manuscript.R` (report every DRIFT row in the PR).
  Invariance against `v0.7.0`: seeded fits under all five methods for an additive formula fit, an `X:M` formula fit, a
  binary-mediator fit and a bare unweighted extract give identical estimate, interval and `ie_estimate`. Record
  counts in the release record. Then a local `pkgdown::build_site()` (both flavors with
  `scripts/build-flavor-sites.sh`, G9 with `scripts/check-built-site.R` against the build library) and a read of
  the rendered `pmed()` and `pmed_probability_sensitivity()` help.
- [ ] **R5. Release PR** `release/0.7.1` into `main`, titled `Release: v0.7.1`. Hosted matrix, `release-gate` and
  `parity-manuscript` (the PR touches `R/compute-core.R`) green on the PR head. If anything fails, fix on `dev`,
  merge `dev` into the branch (no force-push), re-run. Do not merge red.
- [ ] **R6. Adversarial review before merge** (global rule): the full `origin/main..release/0.7.1` diff, NEWS
  claims against the code, and #216's scope note; fix or triage its findings first.
- [ ] **R7. Merge into `main` with a merge commit and `--match-head-commit` (Author).** Never squash.
- [ ] **R8. Tag and GitHub release `v0.7.1` (Author).** Notes drafted from NEWS, leak-scanned. Close #209 and #210
  once the release is on `main` (they stay open until then); #216 stays open.
- [ ] **R9. Verify site deploy and a clean install of `v0.7.1`**, including a seeded additive formula fit that records
  `refit_verified = TRUE` and a weighted bare extract that stops.
- [ ] **R10. Post-release.** `release/post-0.7.1-dev-bump` (merge `main` into `dev`, bump to `0.7.1.9000`) as a merge
  commit; update the `CLAUDE.md` Version line and `.STATUS`; CRAN stays unauthorized.

## Evidence already in hand (`dev` `2fafc4c`)

- #209 (PR #213), #210 (PR #214) and #215: each merged after a Codex review and its triage, with mutation checks that
  fail their tests.
- #215 on its branch head: suite 543 tests (testthat blocks), 0 failed, 1 skipped; rcmdcheck 0/0/0; estimates
  identical to `dev` `c7520a3` over 30 method/extract pairs; hosted `ubuntu-latest` and `windows-latest` green.
- Not yet measured: invariance against `v0.7.0` itself (R4).

## Release record

(empty)
