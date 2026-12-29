# SPEC: accurate draws in the default bootstrap (0.10.1)

Status: rev 4, approved by the author on 2026-12-28 (rev 3 with the stop message corrected). Rev 1 and rev 2 were reviewed and rejected, both for the rule that decided when to repair. Rev 3 dropped that rule.

## Problem

`method = "parametric_bootstrap"`, the default, draws the coefficients with `MASS::mvrnorm()` from the covariance matrix of the fit. `mvrnorm()` splits that matrix into eigenvalues, with a rounding error relative to the **largest** variance.
When the variances are very different, the small ones are lost in that error. The interval, the estimate (the mean of the draws) and the indirect effect can then be wrong. No warning; all versions; one mediator. The plug-in, the refitting bootstraps and `"mbco"` do not use these draws.

This happens when the variables have very different scales, a covariate has a mean far from 0 compared with its spread, or covariates are nearly dependent.

## Change

**1. Draw on a common scale, always.** A helper, `.draw_coefs(n, mu, Sigma)`, replaces both `mvrnorm()` calls (`R/compute-bootstrap.R:28`, `R/compute-parallel.R:686`): divide each coefficient by its standard error, draw from the correlation matrix with `mvrnorm()`, multiply back, add the estimates.

- A negative variance stops with today's message. A standard error of 0 is replaced by 1 for the division, so that coefficient stays at its estimate. The result is always an n by p matrix with the names of `mu`, also for n = 1.
- The same number of random numbers is used, so the caller's stream does not move.
- Edited matrices that are not positive definite can now stop where they ran before.

**This changes the numbers of every default result, within simulation error.** With 1,000 draws a limit typically moves in the third or fourth decimal, as it does with another seed. Rev 1 and rev 2 tried to keep ordinary results identical by repairing only when needed; each rule let wrong intervals through. 0.9.0 changed the default numbers more than this.

**2. Stop when the covariance matrix itself is not accurate enough: binary models with covariates.** They need the linear predictors, not only the paths. When covariates are almost exactly dependent, or a raw date enters with its square, the matrix that `glm()` returns has lost them, and no way of drawing helps.
For each equation, take the correlation matrix of its coefficients. If its smallest eigenvalue is below **1e-14**, stop:

> pmed() stopped: the covariates of this binary model are too nearly dependent for the parametric bootstrap. Center them (for example, days since the start of the study) before forming squares, or remove a covariate that repeats another.

Gaussian models use only the paths, which stay right, and do not stop. The plug-in stays available and was right in every case.
The message does not name `"nonparametric_bootstrap"`: with 200 resamples it gave no interval in 10 of 10 data sets with a near copy (1e-8) and in 4 of 10 with a Julian day and its square (n = 300).

## Results of a prototype outside the package

16 data sets each, n = 300, 1,000 draws, against 4,000 accurate draws of the same model in ordinary units. "Off" is a limit off by more than 0.15 of the width; the last column is the largest error of the estimate, in widths.

| Data | Off today | Off repaired | Estimate today, repaired |
|---|---|---|---|
| ordinary, Gaussian and binary | 0 of 32 | 0 | 0.02, 0.02 |
| treatment and mediator 3e3, `X:M` | 13 of 16 | 0 | 1.5, 0.02 |
| mediator 1e6, lavaan | 16 of 16 | 0 | 2.1, 0.01 |
| Unix time with SD 1e4, binary | 9 of 16 | 0 | 1.2, 0.02 |
| near copy of a covariate, 1e-9, Gaussian | 15 of 16 | 0 | 0.5, 0.01 |
| near copy of a covariate, 1e-8, binary | 6 of 16 | 0 | 0.04, 0.01 (would stop) |
| Julian day (SD 100) and its square, binary | 16 of 16 | 13 | 1.3, 0.7 (would stop) |

The largest limit error after the repair, apart from the last row, was 0.06 of the width, which is simulation error. The first review also found the repaired draw right in 1,733 of 1,733 time-stamp data sets.

The stop, 10 data sets for each of 16 designs: all wrong intervals had a smallest eigenvalue below 2e-16. It would stop some right ones: Unix time with a spread under about 5 minutes, and near copies of 1e-7 and 1e-8. Years with their square, Julian days, and time stamps with a spread of hours or more do not stop.

## Tests, written first

1. For each row of the table: limits, estimate and indirect effect against the same model in ordinary units, within 0.15 of the width. For the seeds chosen, they fail on 0.10.0. The last two rows stop with a classed error that names the remedies.
2. The spread and correlation of the drawn paths, of `b + d * h`, and (binary, not near the stop) of the linear predictors equal those of the well-scaled model within 3 simulation errors.
3. The helper: standard error 0, negative variance, one draw, an unnamed matrix, a matrix that is not positive definite. The caller's random numbers move as in 0.10.0.
4. Several mediators: the call goes through the helper (a planted mistake there must fail; the results alone cannot show it, because extreme scales did no harm there with `lm()`).
5. The stop: a design well on each side; Gaussian models never stop; both equations are checked.
6. Planted mistakes: scaling not undone, means scaled, only one call replaced, the stop applied to one equation.
7. Existing tests with pinned default numbers get new values, each compared with an accurate reference before it is changed.

## Documentation and release

- NEWS 0.10.1 leads with: default results change within simulation error; and **rerun default results with one mediator when** standard deviations differ by a factor of about 10,000 or more (1,000 with `X:M`), when the outcome or mediator is binary and a covariate has a mean far from 0 compared with its spread, or when covariates are nearly dependent. Then the new stop.
- Examples in the README, home page and articles that print default numbers are rebuilt. `CLAUDE.md` code map.
- The 0.11.0 plan: C1 goes, and C2 shrinks to the fit itself (condition number).
- `scripts/compare-builds.R` against 0.10.0: only the default method may differ, and each difference must be within simulation error. Parity with the manuscript: its default intervals were simulated; DRIFT rows are reported.
- medfit's `R/bootstrap.R` also calls `mvrnorm()`. Not checked. I would tell its session and change nothing there.
- One review of the finished code before the pull request into `dev`. The merge into `main`, the tag and the release wait for the author.

## Review log

- **Rev 1:** diagnosis and repair held. The rule "repair when an entry of the matrix is off by more than 1e-6" passed wrong intervals in binary models with time stamps. Reproduced.
- **Rev 2:** the rule "error divided by the smallest eigenvalue" failed when rounding made that eigenvalue negative, and with a lavaan model's own labels; it also switched unpredictably for raw years and dollars. The review found the case that needs the stop, and that the estimate is affected too. Reproduced.
- **Rev 3:** rule dropped after two rejections, stop added. The stop has my measurements but no independent review yet; the code review covers it.
- **Rev 4:** the stop message no longer recommends `"nonparametric_bootstrap"`, which often returns `NA` limits in these cases. Approved by the author on 2026-12-28.
- **Code review, 2026-12-28:** method held; no wrong interval at or above the 1e-14 limit in 1,449 fits. Fixed: three tests that rebuilt the draws themselves, the NEWS list (it left out the treatment and the mediator), a test that pins the limit. Left for 0.11.0 (plan, piece C): binary models without covariates are not checked, the limit also stops right models, and an unclear message for some lavaan fits.
