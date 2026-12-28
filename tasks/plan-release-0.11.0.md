# Release plan: probmed v0.11.0 (GitHub release only), approved by the author 2026-12-27; piece C revised after that

**Theme: no wrong result without a message.** Two pieces: the draws of the default bootstrap with a guard for near-dependent covariates, and limits for parallel MBCO (#248, fourth version of the method).

**Not authorized:** any code before the author approves this plan and the spec of that piece; the merge into `main`, the tag and CRAN without the author's word; any change in the medfit or manuscript repositories.

## C. Default bootstrap: draws that lose accuracy, and covariates that `lm()` cannot fit

Revised on 2026-12-27 after two reviews of the first spec, which both rejected it: it named the wrong cause.

**C1, the main fault.** `"parametric_bootstrap"`, the default, draws all coefficients at once with `MASS::mvrnorm()` from the unscaled covariance matrix. When one coefficient has a standard error about 1e8 times larger than another, the small ones are lost in rounding.
This happens with an ordinary covariate in very small units: a covariate divided by 1e9 changed [0.522, 0.591] to [0.492, 0.615], and by 1e10 it can give [0, 1]. It also happens with nearly dependent covariates, long before `lm()` itself fails. No warning; all versions.
The two refitting bootstraps and `"mbco"` give identical results in any units, and mediators, outcomes, years and time stamps in ordinary ranges are right.

*Direction:* draw only the coefficients that are used, and scale each to a standard error of 1 before drawing. Default intervals then move within simulation error for everyone, or not at all if the draws can be matched for ordinary data; the spec settles this.

**C2, a second guard.** Stop when the predictors are so nearly dependent that the fit itself is wrong (condition number of the centered and scaled columns; first proposal 1e10). Its value, message and place are settled after C1.
Known from the review: raw powers of a calendar year reach the limit (a quartic over 6 years, a quintic over 21), so one existing test would stop; the message needs four cases.

- [ ] **C0. New spec, reviewed.** The first one was not committed. **Stop for approval.**
- [ ] **C1, C2. Build, tests first.** Results are compared with the same model in ordinary units or with equivalent independent columns, not with 0.10.0.

## M. Parallel MBCO limits (#248), version 4

Start from version 3 and `tasks/NOTES-248-method-search-2026-12-27.md`. Of its two faults, the first is removed by the guard of piece C and the second by a changed test for limits next to 0.

- [ ] **M0. Repair and test, no package code.** The two repairs; keep the last valid bound when `eigen()` or `.inner_min()` overflows; remove the dead code the review named. Then **one** round: a judge with new seeds, and one attacker whose only target is the arithmetic (the search and its proof held in two reviews).
  The rule stays: one limit off by more than 1e-4 of the width and marked `ok` rejects it.
- [ ] **M1. Spec. Stop for approval.** Guarantee; reasons for withheld limits; the estimate outside its interval at low levels; whether the interval of the natural indirect effect returns; the #248 messages of `print()`, `confint()` and `as.data.frame()`, kept for older results.
- [ ] **M2. Build, tests first.** Includes the tests that limits alone cannot replace: a known accepted point is never ruled out, a high-precision check of the bound with narrow ranges, one test per output guard. Linux and Windows. NEWS: rerun parallel `"mbco"` results.

**If M0 fails:** 0.11.0 ships without it, and #248 stays a known problem. No fifth version without a new idea.

## Small

- [ ] **S1. Older drawing of the contour plot:** use the exact threshold line instead of the interpolated one, which is off on coarse grids that the user supplies.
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

- [ ] Suite with the current medfit, 0.28.0 and CRAN's; `rcmdcheck --as-cran`; release gate; both sites; parity script; `compare-builds.R` against 0.10.0, where only parallel `"mbco"` results, the default bootstrap as the spec of C says, and designs above the limit may differ.
- [ ] Review of the whole change, then the pull request into `main`. The merge, tag and GitHub release wait for the author.

## Decisions of the author (2026-12-27)

1. Near-dependent covariates **stop**, they do not only warn.
2. #248 gets a fourth version with **one** test round. If it fails, 0.11.0 ships without it.
3. #193 waits for 0.12.0.
