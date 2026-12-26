# Release plan: probmed v0.7.6 (GitHub release only)

Requested by the author on 2026-12-25 as a release pull request into `main`. **Not authorized yet:** the merge into `main`, the tag, the GitHub release, closing issues, the merge back into `dev`. Not authorized: CRAN, win-builder, the pmed manuscript. Template: `tasks/plan-release-0.7.5.md`.

## Scope (`dev` `6cfe34b` against `origin/main` `b65b06e`)

A patch release with PR #257: stops on recorded weights and offsets (#219, with the work of PR #245) and stops for models with a wrong
P_med (#247). Spec: `tasks/SPEC-0.7.6-2026-12-25.md`, parts C and A. No public function or argument changes. Users must rerun results from the
kinds of model named in NEWS.

**Taken out:** part B, the new limits for parallel `mbco` (#248), after two rejected rounds (author's review rule). NEWS names the
known problem: a P_med interval can be too narrow although its status is "ok".

## Steps

- [x] R0. The 0.7.6 pull request is merged into `dev`; `release/0.7.6` from `dev`.
- [x] R1. NEWS header and summary.
- [x] R2. `DESCRIPTION` 0.7.6 (the `CLAUDE.md` Version line waits for R10).
- [x] R3. `.STATUS` entry.
- [x] R4. Local checks on this tree: full suite on medfit 0.21.3 and 0.27.0, `rcmdcheck --as-cran`, release gate, no-skip run, both sites, parity script (report every DRIFT row).
- [ ] R5. Pull request into `main`; hosted checks green.
- [x] R6. Adversarial review of the release diff triaged.
- [ ] R7. Merge with a merge commit and `--match-head-commit` (author).
- [ ] R8. Tag and GitHub release `v0.7.6` (author); comments on #219, #247 and #248.
- [ ] R9. Live site and clean install.
- [ ] R10. Merge `main` back into `dev`, bump to `0.7.6.9000`, update `CLAUDE.md` and `.STATUS`.

## Release record

- **R6, Codex review of the release diff on `3f55270`:** do not release: two hidden products still missed, two false stops, one wording. All
  reproduced and settled: matrix covariates went back to the 0.7.5 behavior (second rejection of that piece), unfamiliar contrast functions are unknown, an unrelated factor
  no longer hides the treatment, and the wording on unit weights is right. The reviewer's scripts were run again on the result; no further review round.
- **R4** on `8f774dc` (a later commit changes only this record): suite 45 files, 773 tests: medfit 0.21.3.9000 9,161 expectations, 0 failed, 17 skipped (16 need medfit's
  record); medfit 0.27.0 9,274 expectations, 0 failed, 1 skipped. `rcmdcheck --as-cran --no-manual` 0 errors, 0 warnings, 0 notes; release
  gate passed; no-skip run 90 tests in 6 files; parity 0 accuracy FAIL, 0 DRIFT; both sites built and checked. 35 seeded calls identical to 0.7.5 on both versions.
- **R5, first run on `efff537`:** 7 of 8 hosted checks green; Windows failed in one test of `test-extract-stops.R`, which put a Windows path with
  backslashes into R code. Only the test was changed.
