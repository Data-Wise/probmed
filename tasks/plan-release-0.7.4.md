# Release plan: probmed v0.7.4 (GitHub release only)

Requested by the author on 2026-12-25 as a release pull request into `main`. Not authorized: the merge, the tag, the
GitHub release, CRAN, win-builder, the pmed manuscript. Template: `tasks/plan-release-0.7.3.md`.

## Scope (`dev` `890c5ea` against `origin/main` `6bd9c79`)

A patch release with the lavaan and `medfit::fit_sem()` fixes #241, #242 and #243 (PR #244), and a stop when a Gaussian
model has no residual SD (PR #249, merged into the release branch at the author's instruction). `NAMESPACE`
and `data/` do not change. Spec: `tasks/SPEC-241-242-lavaan-stops-2026-12-24.md`. Users must rerun single-mediator
nonparametric and model bootstrap results for SEM extracts (NEWS).

**Known, not in this release:** two kinds of standardized extract are not detected (NEWS); `sampling.weights` in lavaan
are not detected (#219); an SEM intercept fixed at 0 is refitted as free in the two refitting bootstraps (new in 0.7.4,
NEWS); three kinds of `lm`/`glm` extract give a wrong P_med (#247, also in 0.7.3; NEWS); the MBCO interval for the
indirect effect can be truncated, missing or slightly wrong when both paths are near zero (#248, since 0.4.2 or
earlier; NEWS). Added to NEWS on 2026-12-25 after a second review, none new in 0.7.4: MBCO limits for P_med when a
residual variance is 1 to about six decimals (no issue yet), sampling weights in the nonparametric bootstrap (#219), and
clustered lavaan fits (no issue yet). The fixes for these are proposed for 0.7.5, not for this release.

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
- **R4 again** on `1a91aaa`, with PR #249 (the commits after it change only the notes, `.STATUS` and this record): suite 41
  files, 702 tests, 8,252 expectations, 0 failed, 1 expected skip; `rcmdcheck --as-cran --no-manual` 0 errors, 0
  warnings, 1 note (new submission); release gate passed; no-skip run 90 tests in 6 files, none failed or skipped;
  parity 0 accuracy FAIL, 0 DRIFT; both sites built and checked.
- **Evidence for the added known problems:** scratch runs, not in the repository. MBCO: 24 data sets with the residual
  variance set to 1 + e, against the same code with a fixed first optimizer step; wrong or missing for some e up to
  1e-6, equal from 1e-4. A later review found errors up to e = 1e-4 and larger ones (0.046 at n = 8, 0.0196 at n = 10,
  0.0008 at n = 50; parallel P_med 0.0007), checked at feasible points with the raw-data likelihood ratio; NEWS corrected. Weights (n = 867): 0.5901 [0.5615, 0.6200] against 0.5384 [0.5130, 0.5645] for the parametric bootstrap.
  Clusters (60 of 10): interval widths 0.0575, 0.0365 and 0.0347 (nonparametric, model, MBCO) against 0.0770 for the
  parametric bootstrap and 0.0626 for resampling whole clusters.
- **R6, Codex adversarial review of the release diff:** needs attention. All three findings reproduced and handled in the notes,
  the help and the lavaan article, at the author's request, with no code change: the undetected standardized parallel
  extract (help promised a stop), the intercept fixed at 0, and the advice that centered variables need no rerun.
