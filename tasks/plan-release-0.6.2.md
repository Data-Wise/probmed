# Release plan: probmed v0.6.2 (GitHub release only)

Requested by the author 2026-12-20 ("Prepare the 0.6.2 release PR"), after the author deferred T6 of
`tasks/plan-parity-gate.md` to a release PR. **Interpreted as preparing the release branch and opening the release PR
only.** Merging the PR, tagging and creating the GitHub release each wait for the author's go-ahead at that step.
Not authorized and not part of this plan: CRAN submission, win-builder, the pmed manuscript, any change to the
estimators. Decision D5 of the T5 grill ("no release for this work alone") is overridden by this request, so 0.6.2 is
a patch release that exists partly to run T6 on hosted CI.

Template: `tasks/plan-release-0.6.1.md` (mechanics in memory `release-mechanics-and-badge-route`). Gate: ADR-004
(G0, G1, G2, G4, G5, G9, G10). `release-gate` and `ubuntu-latest (release)` are required checks on `main`.

## Scope (all on `dev`, from PR #196, `33e40c0`)

Documentation and internal only: the 0.5.0 NEWS correction, the Makarov sentence on `range_class_a` (checked: the
lower bound 0.1151378 and upper bound 1 equal an independent Makarov computation for the help-page example), the
duplicate `.onLoad()` removed, the Layer B parity script and its test. No export, data set or estimate changes.

## Steps

- [x] **R1. NEWS header and notes.** `# probmed (development version)` became `# probmed 0.6.2` with four bullets: patch scope, the documentation fixes, the `.onLoad` cleanup and the tooling note.
- [x] **R2. Version bump.** `DESCRIPTION` `Version: 0.6.2`. The `CLAUDE.md` Version line waits for R11.
- [x] **R3. `.STATUS` entry.**
- [x] **R4. Local checks on this tree (done 2026-12-20)** (full suite with `NOT_CRAN=true`, the no-skip runner, `scripts/release-gate.R`
  with `--base-version 0.6.1` and the `origin/main` NAMESPACE and data list). Record counts in the release record.
- [ ] **R5. Hosted matrix and `release-gate` green on the release PR head.** This is T6: the first Linux and Windows
  run of `test-parity-manuscript.R`. Report the result in the release record. If anything fails, fix on `dev`, merge
  `dev` into this branch (no force-push), re-run. Do not merge red.
- [ ] **R6. Adversarial review before merge** (global rule); fix or triage its findings first.
- [ ] **R7. Merge into `main` with a merge commit and `--match-head-commit` (Author).** Never squash.
- [ ] **R8. Tag and GitHub release `v0.6.2` (Author).** Notes drafted from NEWS, leak-scanned.
- [ ] **R9. Verify site deploy and a clean install of `v0.6.2`.**
- [ ] **R10. Post-release.** `release/post-0.6.2-dev-bump` (merge `main` into `dev`, bump to `0.6.2.9000`) as a merge
  commit; update the `CLAUDE.md` Version line and `.STATUS`; CRAN stays unauthorized.

## T6 checklist (from `tasks/plan-parity-gate.md`)

Run `Rscript scripts/parity-manuscript.R` on the maintainer machine and report any DRIFT row in the release PR; read the
hosted run of `test-parity-manuscript.R` (no-skip list in `release-gate.yaml`) for the 1e-6 MBCO margin off macOS arm64.

## Release record

- R4 (macOS arm64, R 4.6.2): `NOT_CRAN=true devtools::test()` FAIL 0, SKIP 1, PASS 5771 (the skip is `test-release-version.R`, which runs only for a PR into `main`). The no-skip runner with `GITHUB_BASE_REF=main` on the six release-gate files: 89 tests in 6 files, none failed or skipped. `scripts/release-gate.R . --base-version 0.6.1` with `origin/main`'s NAMESPACE and data list: "Release gate passed." The first full run failed `test-release-gate.R:254` because the new NEWS section names `sensitivity_info()`, which hid the planted defect; the test now replaces the first NEWS section with fixed text.
- R6 (adversarial review of head `3ce22af`): PASS, no blocker or major. Checked: every NEWS claim (the Makarov bound equals an independent LP and formula; the `.onLoad` removed only called `S7::methods_register()`, which `zzz.R` also does, and `zzz.R` already loaded last), versions, planted defects (G4 disabled and a second `.onLoad` both fail their tests), leak scan, tarball contents (excludes `scripts/`, `tasks/`, `docs/`, `.github/`). Its minor findings are fixed in the next commit: the NEWS wording on `multilevel_designs` (first shipped in v0.4.0, not v0.3.0), the plan's R1 wording, the `.STATUS` `next:` line and this record.
- T6 checklist, maintainer machine (macOS arm64): `Rscript scripts/parity-manuscript.R` on this tree: 0 accuracy FAIL, 0 DRIFT.
- R5 (hosted run on head `65d76c0`, all six green): macOS 18m34s, Windows 22m12s, ubuntu release 14m51s, devel 36m38s, oldrel-1 14m27s, `release-gate` 5m35s. **T6, honestly:** `release-gate` ran the no-skip list on the Linux checkout: "89 tests in 6 files: none failed or skipped", which includes `test-parity-manuscript.R`. The matrix jobs (Windows, macOS, Ubuntu) test the built package, where `scripts/` is absent, so each skipped `test-parity-manuscript.R` ("scripts/ is not available"). `parity_run()` is not called by any test. So the script and the 1e-6 MBCO margin are still measured only on macOS arm64; T6 is met for Linux only. To close it, run `Rscript scripts/parity-manuscript.R` on a Windows or Linux checkout, or run it in CI.
- R7: #197 merged into `main` as the merge commit `7a876b5` (`--match-head-commit 65d76c0`; merge commit, not squash; `dev` kept). The push to `main` ran pkgdown (success).
- R8: tag and GitHub release `v0.6.2` created from `7a876b5` (Latest, not a pre-release), after the author's go-ahead on 2026-12-20.
- R9: a clean `remotes::install_github("Data-Wise/probmed@v0.6.2")` into a scratch library prints 0.6.2 and a seeded `pmed(method = "plugin")` runs (P_med 0.5619); the live home and news pages show 0.6.2 and no Dev build wording.
- R10: this branch (`release/post-0.6.2-dev-bump`) merges `main` back into `dev` and bumps `dev` to 0.6.2.9000; merge it as a merge commit so `main` stays an ancestor of `dev`.
