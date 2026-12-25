# Release plan: probmed v0.7.4 (GitHub release only)

Requested by the author on 2026-12-25 as a release pull request into `main`. Not authorized: the merge, the tag, the
GitHub release, CRAN, win-builder, the pmed manuscript. Template: `tasks/plan-release-0.7.3.md`.

## Scope (`dev` `890c5ea` against `origin/main` `6bd9c79`)

A patch release with the lavaan and `medfit::fit_sem()` fixes #241, #242 and #243 (PR #244), nothing else. `NAMESPACE`
and `data/` do not change. Spec: `tasks/SPEC-241-242-lavaan-stops-2026-12-24.md`. Users must rerun single-mediator
nonparametric and model bootstrap results for SEM extracts, unless the variables were centered (NEWS).

**Known, not in this release:** two kinds of standardized extract are not detected (NEWS); `sampling.weights` in lavaan
are not detected (#219).

## Steps

- [x] R0. `release/0.7.4` from `dev`.
- [x] R1. NEWS header and summary.
- [x] R2. `DESCRIPTION` 0.7.4 (the `CLAUDE.md` Version line waits for R10).
- [x] R3. `.STATUS` entry.
- [x] R4. Local checks on this tree, with `rcmdcheck --as-cran`.
- [ ] R5. Pull request into `main`; hosted checks green.
- [x] R6. Adversarial reviews triaged.
- [ ] R7. Merge with a merge commit and `--match-head-commit` (author).
- [ ] R8. Tag and GitHub release `v0.7.4` (author); close #241, #242 and #243.
- [ ] R9. Live site and clean install.
- [ ] R10. Merge `main` back into `dev`, bump to `0.7.4.9000`, update `CLAUDE.md` and `.STATUS`.

## Release record

- **R6:** one independent review before PR #244 (one blocker, an article wording that failed the release gate, fixed
  there) and a second review of the whole diff against `main`, which found no important issue.
- **R4** on `cba0766` (later commits change only this record): suite 40 files, 696 tests, 8,228 expectations, 0 failed, 1
  expected skip (the release-version test, which passes in the no-skip run); `rcmdcheck --as-cran --no-manual` 0 errors,
  0 warnings, 1 note (new submission); release gate passed; no-skip run 90 tests in 6 files, none failed or skipped;
  parity 0 accuracy FAIL, 0 DRIFT; both sites built and checked. Every probmed value in the Psychological Methods example
  and its 8 classroom fits is the same as under 0.4.2 (MBCO limits within 3e-15).
