# Plan: probmed 0.13.0

Specs, all approved and built: `SPEC-correlated-mediators-2026-12-30.md` (PR 294), `SPEC-residual-sd-draws-2026-12-30.md` (PR 295), `SPEC-stated-zero-covariance-2026-12-31.md` (PR 298). Decisions: `docs/decisions/ADR-006-sem-residual-variances.md`. Also PR 296 (tests for medfit 0.31.0) and PR 297 (standardized lavaan extracts).

**Authorized by the author on 2027-01-01:** the release pull request, its merge into `main` once green, the tag, the GitHub release, the merge back into `dev`, and a message to the medfit session. **Not authorized:** CRAN, the manuscript.

- [x] Parity (`scripts/parity-manuscript.R`): 0 accuracy FAIL, 2 DRIFT (both limits of the parametric bootstrap, as in 0.12.0).
- [x] `compare-builds.R` against 0.12.0: 332 calls, 548 differences in 67 calls, all announced in NEWS: the default method, and `"plugin"` and `"nonparametric_bootstrap"` with several mediators. No `"mbco"` limit changed. With `--simulate-both` one-mediator results are identical.
- [x] Coverage with the package, default method, 100 rows: 94.2% to 95.8% (one mediator, seven designs), 94.8% with a right stated 0, 80.8% with a wrong one (true correlation .5), which always warned.
- [x] Release review by Codex: FAIL (1 blocker, 4 important, 2 minor; three of them already in 0.12.0), fixed with tests. Recheck: FAIL (one of the fixes switched the correlation off for lavaan labels such as `m1_X`; the check for standardized extracts was too narrow), fixed with tests.
- [x] The fixes change nothing for other models: 332 calls, no difference, with medfit 0.21.3, 0.29.0, 0.31.0 and its development version.
- [x] Suite with `NOT_CRAN=true`: 1,050 tests, 0 failures with the same four versions (31, 7, 11 and 8 skipped).
- [x] Last recheck by Codex: all five corrections hold, no new fault in ordinary models. One older finding, which gives a warning, stays as a known problem: for a standardized lavaan extract with several mediators the correlation of the residuals is not used.
- [x] Local release gate (`scripts/release-gate.R` against `main`): passed.
- [x] `rcmdcheck --as-cran` on 0.13.0: 0 errors, 0 warnings, 1 note (new submission).
- [x] Release pull request into `main` (PR 299); all eight hosted checks green on 08a32ad3.
- [x] Released 2027-01-01 on the author's word: merged as b0276b69, tag and GitHub release v0.13.0. Live site shows 0.13.0; a clean install from the tag runs.

**For the next version**
- Use the residual correlation for standardized extracts with several mediators (medfit 0.31.0): compare the paths with least squares on the standardized columns, and keep the extract's covariance matrix.
- A covariance stated as 0 in lavaan and `fit_sem()` fits, when medfit records it.
- A message about the units of standardized extracts, when medfit records that they are standardized.
