# Release plan: probmed v0.11.0 (GitHub release only), approved by the author 2026-12-27; piece C revised after that

**Theme: no wrong result without a message.** One piece: models with nearly dependent predictors or extreme means. The second, limits for parallel MBCO (#248), moved to 0.12.0.

**Not authorized:** any code before the author approves this plan and the spec of that piece; the merge into `main`, the tag and CRAN without the author's word; any change in the medfit or manuscript repositories.

## C. Covariates that `lm()` cannot fit

The draws of the default bootstrap (C1) moved to 0.10.1: `tasks/SPEC-bootstrap-draws-2026-12-27.md`, which also stops the parametric bootstrap for binary models with nearly dependent covariates.

**C2.** Replaced by `tasks/SPEC-dependent-predictors-2026-12-29.md` (approved 2026-12-29): compute where the fit is right, stop only where it is not. It also repairs the separation check, which was the cause of S3.

- [x] **C0. Spec, reviewed, approved.**
- [x] **C2. Build, tests first.** Built on 2026-12-29 (rev 8 of the spec). The last review round is done; its findings are fixed, and the fixed version is not reviewed.

## M. Parallel MBCO limits (#248), version 4: moved to 0.12.0

**The author decided on 2026-12-29 that 0.11.0 ships without this piece.** It was not started. #248 stays a known problem. S1 and S2 below move with it.

Start from version 3 and `tasks/NOTES-248-method-search-2026-12-27.md`. Of its two faults, the first is removed by the guard of piece C and the second by a changed test for limits next to 0.

- [x] **M0. Repair and test, no package code.** The two repairs; keep the last valid bound when `eigen()` or `.inner_min()` overflows; remove the dead code the review named. Then **one** round: a judge with new seeds, and one attacker whose only target is the arithmetic (the search and its proof held in two reviews).
  The rule stays: one limit off by more than 1e-4 of the width and marked `ok` rejects it.
  Done 2026-12-30: version 4 failed twice on extreme units, was repaired, and the author accepted the final version (see the notes).
- [x] **M1. Spec. Stop for approval.** `tasks/SPEC-parallel-mbco-limits-2026-12-30.md`. Guarantee; reasons for withheld limits; the estimate outside its interval at low levels; whether the interval of the natural indirect effect returns; the #248 messages of `print()`, `confint()` and `as.data.frame()`, kept for older results.
- [x] **M2. Build, tests first.** Done 2026-12-30 (PR 291). Includes the tests that limits alone cannot replace: a known accepted point is never ruled out, a high-precision check of the bound with narrow ranges, one test per output guard. Linux and Windows. NEWS: rerun parallel `"mbco"` results.

**If M0 fails:** 0.11.0 ships without it, and #248 stays a known problem. No fifth version without a new idea.

## Small

- [ ] **S1. Older drawing of the contour plot:** use the exact threshold line instead of the interpolated one, which is off on coarse grids that the user supplies.
- [x] **S3. Missing limits without a warning.** Cause: the separation check failed on raw columns. Repaired with piece C. The run that did not finish in the 0.10.1 review may have been the same check; its case was not saved.
- [ ] **S2. Issue check.** Run the cases of each issue on 0.10.0, then ask the author before closing.

| Issue | What looks left |
|---|---|
| #276 | nothing: the test was fixed in PR 278 |
| #191 | nothing: the natural indirect effect came with 0.8.0 |
| #194 | the Makarov bound is named; the wording for 0.5.0 in NEWS is to be read |
| #195 | `autoplot()` for `pmed()` results, the `plot()` error text, the optional cutoff helper |
| #247 | 0.7.6 stops more models; the three cases of the issue are to be rerun |
| #219 | sampling weights of lavaan models |

## Later

- **#193, count and ordinal outcomes:** has a reviewed spec (rev 4). A large piece with its own coverage study, so it deserves a release of its own. Candidate for 0.12.0.
- **#47** stays held. **CRAN** needs the author's word and is easier once CRAN has a newer medfit.

## Release

- [x] Suite with medfit 0.30.0, 0.28.0 and CRAN's; `rcmdcheck --as-cran`; release gate; both sites; parity script; `compare-builds.R` against 0.10.1.
  - Results on macOS, 2026-12-29, S7 1.0.1 (code of 3c1bc0ed; after it only NEWS, the troubleshooting article, plans and conditions on three tests changed). Suite with medfit 0.30.0: 52 files, 969 tests, 13,641 passed, 0 failed, 1 skipped. With 0.28.0 and 0.21.3: 2 and 3 errors in `test-fit-stop.R`, because medfit before 0.29.0 records an outcome `glm()` beside an `lm()` as converged, and 0.21.3 extracts no model without an intercept. NEWS says so; those tests now depend on the version, and the file passes with all three.
    `rcmdcheck --as-cran --no-manual`: 0 errors, 0 warnings, 1 note (new submission). Release gate, both sites and the 92 release tests pass. Parity: 0 accuracy FAIL, 2 DRIFT, the same rows as in 0.10.1. `compare-builds.R`: 332 calls, no differences.
- [x] Pull request into `main` (PR 286) and its adversarial review by Codex and Neon. No change to the calculations; NEWS and three messages corrected, one test added (review log of the spec).
- [x] Released 2026-12-29: merged as 0a9efbfc after all ten hosted checks were green on a89ec6ea (hosted macOS first failed one test whose tolerance was too strict); tag and GitHub release v0.11.0; live site and clean install checked (a raw Julian day and its square give the limits of the centered data within 0.001). CRAN is not authorized.
- [x] `main` returned to `dev` with version 0.11.0.9000, in the pull request that carries this line.

## Decisions of the author (2026-12-27)

1. Near-dependent covariates **stop**, they do not only warn. Revised on 2026-12-29: compute where the fit is right, stop only where it is not.
2. #248 gets a fourth version with **one** test round. If it fails, 0.11.0 ships without it.
3. #193 waits for 0.12.0.
4. 2026-12-29: 0.11.0 ships without piece M.
