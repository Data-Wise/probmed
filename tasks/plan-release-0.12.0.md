# Plan: probmed 0.12.0

Spec: `tasks/SPEC-parallel-mbco-limits-2026-12-30.md` (approved and built, PR 291). The author asked on 2026-12-30 to prepare the release, without the repair for correlated mediators, which becomes 0.13.0.

**Not authorized:** the merge into `main`, the tag, the GitHub release and CRAN without the author's word.

- [x] Version, NEWS with three known problems, the interval article.
- [x] Checks on macOS, 2026-12-30, R 4.6.2, S7 1.0.1 (code of ee54039; after it only comments, help text and NEWS changed). Suite with medfit 0.29.0 and 0.30.0: 15,151 passed, 0 failed, 1 skipped each; with 0.21.3 from CRAN: 14,047 passed, 0 failed, 24 skipped. `rcmdcheck --as-cran`, tests run separately: 0 errors, 0 warnings, 1 note (new submission).
- [x] Parity: 0 accuracy FAIL, 2 DRIFT (both limits of the parametric bootstrap, as in 0.11.1).
- [x] `compare-builds.R` against 0.11.1: 332 calls, 142 differences in 19 calls, all expected: parallel `"mbco"` (limits, bounds, NIE interval, new fields) and the new fields `se_ratio` and `interval_too_narrow` of the other parallel methods. No estimate changed.
- [x] Review by Codex: FAIL (2 major, both in the warning about correlated residuals: a false warning for robust SEM fits, and a missing one with repeated predictors), fixed with tests; recheck FAIL (1 major, constructed data), fixed; last recheck: no major, 2 minor (a robust fit in constructed data can still get the warning; the wording is corrected).
- [x] Release pull request into `main` (PR 292); all eight hosted checks green on 29a45066.
- [x] Released 2026-12-30 on the author's word: merged as 5bfbbb95, tag and GitHub release v0.12.0, clean install from the tag gives the numbers of the release pull request. This branch merges `main` back into `dev`. #248 closed.

**Found after the release branch was cut, repaired in 0.13.0:** with several mediators, centered variables and models without an intercept, `"nonparametric_bootstrap"` and `"mbco"` refit with an intercept instead of stopping.
