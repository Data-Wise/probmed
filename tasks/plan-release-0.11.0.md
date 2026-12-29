# Release plan: probmed v0.11.0 (GitHub release only), approved by the author 2026-12-27; piece C revised after that

**Theme: no wrong result without a message.** Two pieces: a guard for near-dependent covariates, and limits for parallel MBCO (#248, fourth version of the method).

**Not authorized:** any code before the author approves this plan and the spec of that piece; the merge into `main`, the tag and CRAN without the author's word; any change in the medfit or manuscript repositories.

## C. Covariates that `lm()` cannot fit

The draws of the default bootstrap (C1) moved to 0.10.1: `tasks/SPEC-bootstrap-draws-2026-12-27.md`, which also stops the parametric bootstrap for binary models with nearly dependent covariates.

**C2, what is left.** Stop when the predictors are so nearly dependent that the fit itself is wrong (condition number of the centered and scaled columns; first proposal 1e10). Its value, message and place are to be settled.
Known from the review: raw powers of a calendar year reach the limit (a quartic over 6 years, a quintic over 21), so one existing test would stop; the message needs four cases.

From the review of 0.10.1, for the same spec:

- a binary model **without** covariates is not checked: a treatment of 1.7e9 with SD 1 gave limits off by 0.35 to 0.84 of the width, without a message (also in 0.10.0);
- the 1e-14 limit stops right models too: all 16 wrong fits had an eigenvalue of 2.3e-16 or less, and 881 right ones stopped. It also checks a Gaussian outcome's equation when only the mediator is binary, which was not needed in 6 of 6 cases;
- the message of the 1e-14 stop names covariates also when the treatment is the cause (a time stamp with SD 30 plus a covariate);
- without covariates a binary model with a mediator of 1.7e9 and SD 1 is also wrong in most data sets (15 and 19 of 25 in two designs, limits off by more than 10% of the width);
- lavaan with a near copy (1e-7): 4 of 20 right fits stop with "'Sigma' is not positive definite", which does not name the cause.

- [ ] **C0. Spec, reviewed. Stop for approval.**
- [ ] **C2. Build, tests first.** Results are compared with equivalent independent columns.

## M. Parallel MBCO limits (#248), version 4

Start from version 3 and `tasks/NOTES-248-method-search-2026-12-27.md`. Of its two faults, the first is removed by the guard of piece C and the second by a changed test for limits next to 0.

- [ ] **M0. Repair and test, no package code.** The two repairs; keep the last valid bound when `eigen()` or `.inner_min()` overflows; remove the dead code the review named. Then **one** round: a judge with new seeds, and one attacker whose only target is the arithmetic (the search and its proof held in two reviews).
  The rule stays: one limit off by more than 1e-4 of the width and marked `ok` rejects it.
- [ ] **M1. Spec. Stop for approval.** Guarantee; reasons for withheld limits; the estimate outside its interval at low levels; whether the interval of the natural indirect effect returns; the #248 messages of `print()`, `confint()` and `as.data.frame()`, kept for older results.
- [ ] **M2. Build, tests first.** Includes the tests that limits alone cannot replace: a known accepted point is never ruled out, a high-precision check of the bound with narrow ranges, one test per output guard. Linux and Windows. NEWS: rerun parallel `"mbco"` results.

**If M0 fails:** 0.11.0 ships without it, and #248 stays a known problem. No fifth version without a new idea.

## Small

- [ ] **S1. Older drawing of the contour plot:** use the exact threshold line instead of the interpolated one, which is off on coarse grids that the user supplies.
- [ ] **S3. Missing limits without a warning.** `"nonparametric_bootstrap"` can return `NA` limits for a binary model with nearly dependent covariates (10 of 10 data sets with a near copy at 1e-8). Find out why, and say so in a warning. Also with a time stamp (SD 30 s) in a binary model: 10 of 10. In the 0.10.1 release review one run on the 0.10.0 build did not finish in 30 minutes, perhaps this method with a time stamp; the case was not identified.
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

- [ ] Suite with the current medfit, 0.28.0 and CRAN's; `rcmdcheck --as-cran`; release gate; both sites; parity script; `compare-builds.R` against 0.10.0, where only parallel `"mbco"` results, the default bootstrap (0.10.1) and designs above the limit may differ.
- [ ] Review of the whole change, then the pull request into `main`. The merge, tag and GitHub release wait for the author.

## Decisions of the author (2026-12-27)

1. Near-dependent covariates **stop**, they do not only warn.
2. #248 gets a fourth version with **one** test round. If it fails, 0.11.0 ships without it.
3. #193 waits for 0.12.0.
