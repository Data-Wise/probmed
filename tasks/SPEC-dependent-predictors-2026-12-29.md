# SPEC: nearly dependent predictors and extreme means (0.11.0, piece C)

Status: rev 8. Rev 3 was approved by the author on 2026-12-29 with the new rule below. Rev 4 and rev 5 correct it after reviews of the text and of the code; the changes are listed in the review log.

## The new rule

On 2026-12-27 the author decided that near-dependent covariates **stop**. On 2026-12-29 he approved a different rule: **compute correctly where the fit is right, and stop only where the fit itself is wrong.** Most models that stop in 0.10.1 then run.

## Problem

Three faults, all with nearly dependent predictors or a mean far from 0 compared with the spread (a time stamp, a Julian day).

1. **Default method, binary models.** The covariance matrix from `glm()` has lost the needed digits. 0.10.1 stops when there are covariates, also for right fits. Without covariates it gives a wrong interval without a message (the known problem). A Gaussian model with `X:M` and a treatment with an extreme mean has the same fault: wrong in 5 of 12 data sets (treatment 1.7e9, SD 1), by up to 4.6 interval widths.
2. **Separation check, binary models, all methods.** The linear program in `.detect_separation()` runs on the raw columns. It then
    - reports separation that is not there, so `pmed()` stops with a false message;
    - fails, so `"nonparametric_bootstrap"` and `"model_bootstrap"` return `NA` limits or stop;
    - misses real separation (9 of 9 in one design);
    - can run without end: 5 of 5 saved inputs with 22 predictors did not finish in 20 seconds. The check also runs before the default method. It may be the run of over 30 minutes in the 0.10.1 review; that case was not saved.
3. **The fit itself.** `lm()` and `glm()` can keep columns so dependent that the coefficients are wrong.

## Change

**1. Draw from the design when the covariance matrix is unusable.** Binary models and Gaussian models with `X:M`, default method. The rule of 0.10.1 stays in kind (smallest eigenvalue of an equation's correlation matrix below 1e-14, now relative to the largest) and also covers models without covariates. Below it, draw the coefficients from the weighted design instead of stopping:
`theta = estimate + S^-1 R^-1 z`, with `R` from the QR decomposition, without moving columns, of `sqrt(w) * X S^-1`, `S` the diagonal matrix of the column lengths, and `w` the working weights at the estimates, or 1 in a Gaussian equation, whose draws are multiplied by the residual SD. The rows of `R` get a positive diagonal, which makes `R` unique, so the draws do not depend on the sign that a QR routine picks (suggested by the medfit session after the approval; the distribution is the same).

- It ignores the covariance matrix of the extract, so it runs only when that matrix is the plain one of the model: the data are present, the **strict** refit check agrees in both equations (`.refit_agreement(strict = TRUE)`, each entry within 1e-6 on the scale of the standard errors), and the covariances between the equations are exactly 0. Otherwise, for example with a robust or edited matrix, the classed stop stays. Its message says "predictors", because the treatment or mediator can be the cause.
- Above the limit nothing changes, so results that were right keep their numbers. Below it, a call uses a different number of random numbers than in 0.10.1; such calls stopped or could be wrong.
- Two "repair only when needed" rules were rejected for 0.10.1, because wrong intervals passed them. Here both ways are right around the limit (table), so a small misjudgment does no harm.

**2. Check separation on an orthonormal basis of the columns.** Separation depends only on the space the columns span. With an intercept, a value near its mean is first subtracted from every other column, which is exact and keeps ties. The columns are then scaled and replaced by the `Q` of a QR decomposition that takes the most independent columns first; what is left of a column below 1e-13 is dropped. Each direction has a known rounding error: about 2e-16 divided by what was left of its column.

The check gives an answer only when one of these holds, otherwise "unchecked" (rev 8). They are proofs up to the precision of the stored numbers, not beyond it:

1. **Overlap, from a logistic fit on the basis.** At its maximum the score equations give positive weights with which the margins sum to 0.
2. **Complete separation, from the same fit:** every row is on its own side.
3. **Overlap, from the linear program with an allowance above the rounding error.** With separation the optimum is at least 1. The allowance adds up over rows that overlap slightly, so a large optimum proves nothing. But the optimum is concave in the allowance, so two of its values bound it at 0. A bound up to **0.5** rules separation out. An allowance below the rounding error rules nothing out.
4. **Separation, from a direction** that the program found at any allowance (0, then stepping down by factors of 10): first made orthogonal to the nearly tied rows, its margins must all be at least 0, apart from its own rounding error.

The first three count the rounding error of the basis against themselves; the fourth allows for it, because rounding breaks ties. That error is computed through the inverse of `R`, so chains of dependent columns count. A solution that breaks its own limits is not used.

Known limits: overlapping data can be called separated when the outcomes overlap by about 1e-6 of a predictor's range beside two predictors that agree to about 5e-10 (step 4 allows for the rounding error, so it cannot tell such an overlap from a tie; 0.10.1 is right there, and wrong for a copy at 1e-6), or with one value about 1e15 times the others (0.10.1 also stops there), and with two columns that agree to about 1e-13, separation can be missed (`glm()` drops the column, so `pmed()` stops). An undecided check on the original data stops the two refitting bootstraps, and more than 1% undecided resamples remove their limits; both say why. 0.10.1 gave limits in some of these cases. Its check is no fallback: on 665 designs that the new one cannot decide, it was wrong in 108.

- This applies always, not only after a failure, because today's check also gives wrong answers without failing. It closes S3 of the plan.
- All programs of one check together get 10 seconds; `lpSolve::lp()` gets what is left (its argument `timeout`; `DESCRIPTION` then needs the first `lpSolve` version that has it). A refitting bootstrap stops with an error at the third resample that reaches it, in either equation. On the original data it is reported as "unchecked".

**3. Stop when the fit is wrong or cannot be trusted.** All methods, one and several mediators, when the data are present. Stop if, in any equation,

- the condition number of the design, **with** its intercept column if the model has one, and each column scaled to length 1, is above **1e14**, or
- the rounding error of the fitted values, `2e-16 * sqrt(n) * (largest term) / (residual SD)`, is above **0.1** (residual SD 1 in a binary equation; a residual SD of 0 counts as above the limit). In an additive Gaussian model an error that cannot reach P_med does not count, so perfect fits run: below 1e-8 of the outcome's spread through the fitted values, and below 1e-6 through each path. That counts `a * b` times the contrast, with three standard errors added to the other path, and predictors that nearly repeat the column; or
- the binary model did not converge, as recorded in the extract (`converged`), so a user's own `maxit` counts.

> pmed() stopped: the predictors of the outcome model are so nearly dependent, or so far from 0, that its coefficients are not accurate. Center them, or remove a predictor that repeats another.

A model that did not converge gets its own first sentence. Today it only gives the warning of `glm()`, and the result says `converged = TRUE`. The existing stop for unestimated coefficients comes first, so a constant column keeps its message. The plan proposed 1e10 without the intercept; that would stop right fits and miss wrong ones.

What this rule gets wrong: some right fits stop (powers up to the fifth of a calendar year; some binary models with a mean of 1e10 standard deviations or more, which do not converge). An outcome with a mean of about 1e14 times its spread or more also stops, although some such fits are right.

Order of the stops: unestimated coefficients, accuracy, convergence (with separation named first when that is the cause), the refit check, separation. Each equation is checked on its own, so one that cannot be rebuilt does not hide the other. Lavaan fits with several mediators are not checked. A marked `X:M` extract still gets its strict refit check first.

**4. Message only:** a lavaan fit with a near copy stops with "'Sigma' is not positive definite". Name the likely cause.

## Measurements (scratch prototype on 0.10.1; seeds and scripts not in the package)

Limits against the same data in ordinary units, in widths of the interval. 1,000 draws; up to 0.1 is simulation error.

| Default method, binary | 0.10.1 | From the design |
|---|---|---|
| treatment 1.7e9, SD 1, no covariate | wrong in 20 of 20, up to 1.2 | at most 0.06 |
| mediator 1.7e9, SD 1, no covariate | wrong in 13 of 20, up to 0.9 | at most 0.06 |
| binary mediator, treatment 1.7e9, SD 1 | wrong in 20 of 20, up to 0.4 | at most 0.07 |
| time stamp, near copy (1e-8, 1e-9), Julian day and its square; 6 designs | all 120 stop | at most 0.07 |

"Wrong" is more than 0.15. The limits of the natural indirect effect agree as well (72 fits, at most 0.09), also with a binary mediator and outcome.

| Smallest eigenvalue (459 fits) | Wrong, covariance matrix | Wrong, design |
|---|---|---|
| below 1e-15 | 48 of 122 | 0 |
| 1e-15 to 1e-14 | 0 of 57 | 0 |
| above 1e-14 | 0 of 280 | 0 |

With 22 predictors (120 data sets, eigenvalues from below 0 to 4e-12) both ways were right.

| Separation check | Today | New |
|---|---|---|
| designs with ties, large offsets, products with a group, dummies in place of the intercept, near copies | not run | 8,100: 0 wrong, 39 undecided |
| one slight overlap of 1e-1 to 1e-5, 100 to 10,000 rows, some with an offset of 1.7e9 | right | 27 of 27 right |
| a slight overlap beside a random near copy, four layouts, 80 to 12,000 rows | right (Fable, one design) | 4,200: 0 wrong, 1,807 undecided |
| separation with ties that needs a near copy | not run | 480: 0 wrong, 16 undecided |
| separation by the square of a raw day, with an intercept | not run | 200 of 200 right |
| 0/1 and factor predictors, empty cells, lost levels | | same answer as today in 3,000 of 3,000 |
| 5 inputs that do not finish today | none in 20 seconds | all 5, well under a second |
| ordinary data, 100,000 rows and 9 columns: overlap; separated | 0.44 s; 0.36 s | 0.12 s; 0.5 s |

Dummies in place of the intercept together with the square of a raw day are not covered: the check then misses separation (49 of 50, Fable). `glm()` drops the column first, so `pmed()` stops on its own.

An earlier version of the check, on the basis but without the allowance, had these results in the bootstraps: `"nonparametric_bootstrap"` gave the limits of ordinary units in 24 of 75 data sets today and in 75 on the basis, `"model_bootstrap"` in 16 and 36 of 36. These were not repeated in full with rev 7; instead, 8,640 resamples of ordinary studies (60 to 500 rows, common and rare outcomes, time stamps, near copies to 1e-10, Julian days with squares) got the answer of the centered data, none undecided.

| Converged fits against a 300-bit solution, by condition number with intercept | Fits (mediator, outcome) | Largest error of `a` or `b`, standard errors | Of any coefficient |
|---|---|---|---|
| up to 1e12 | 592, 593 | 0.0001 | 0.0004 |
| 1e12 to 1e14 | 66, 51 | 0.003 | 0.02 |
| 1e14 to 1e15 | 29, 25 | 0.02 | 0.2 |
| above 1e15 | 30, 20 | 1.1 | 2.3 |

With two mediators and a condition number of about 3e15, P_med was off by 0.01 to 0.04 in 3 of 3 data sets, so the rule covers parallel mediation too. In a separate set of binary fits with a mean of 3e9 to 1e11 standard deviations, all 199 that converged were right (at most 0.0001). Of 18 that did not converge, some were wrong (up to 0.6), only at 1e11.

With both limits of part 3, on a harder set of 1,158 converged fits (signal on the nearly dependent columns, 120 and 400 rows, outcomes with means up to 1e15): the 1,041 that pass were within 0.015 standard errors for the path tested. Below a condition number of 1e14 the second limit stopped 30 more, 20 of which were right. The condition number alone let 6 fits through that were off by 0.1 to 0.3.

## Tests, written first

1. Each row of the first table: P_med, indirect effect and natural indirect effect within 0.15 of the width of the model in ordinary units. The three wrong rows fail on 0.10.1.
2. The switch: an extract just below and just above 1e-14 gives the right interval; above it, the numbers of 0.10.1. No data, or a covariance matrix edited in the mediator block, in one standard error or between the equations, still stops.
3. The separation check: the designs of the tables, an input that does not finish today (built from a seed, with a time limit), empty cells, a lost level, real separation with ties behind a large mean, also in a product with a group and through `pmed()`, dummies in place of the intercept, and no intercept.
4. The two refitting bootstraps give the limits of ordinary units.
5. The fit stop: one design on each side of the limit, a binary fit that did not converge, both equations, several mediators, models without an intercept or with `X:M`. Constant and rare 0/1 columns do not trigger it.
6. Planted mistakes: no allowance for the margins, the old cutoff, condition number without the intercept, the gate not strict, weights left out, column scale not undone, only one equation checked, columns beyond the rank kept.
7. Two tests of `test-bootstrap-draws.R` pin the stop (near copy; both equations) and change.

## Documentation and release

- NEWS: the known problem about binary models without covariates goes; models that stopped now run; binary models that did not converge now stop; rerun binary results that had `NA` limits or a separation message with such predictors. The plan: C2 and S3 are replaced by this spec.
- `compare-builds.R` against **0.10.1**. May differ: calls that stopped, models below the limit of part 1, binary models where a separation answer changed, and fits that part 3 stops.
- Order: 2, 1, 3, 4. None of it depends on the parallel MBCO work (piece M).

## Not included

The draws for lavaan fits (no intercept, another covariance estimate); extracts that the strict check cannot confirm: bare extracts with `poly()` terms or without an intercept, and some fits with changed `glm()` settings. They still stop below the limit.

## Review log

- **Rev 1, independent review 2026-12-29: FAIL.** The design draw and the 1e-14 limit held (also with probit, without an intercept, and up to 121 coefficients). Three rules did not, and I reproduced each: the separation check missed real separation with ties behind an offset; the gate passed edited covariance matrices; the fit stop passed Gaussian fits with limits off by more than 0.15 widths in 11 of 20 data sets. The review also traced the binary fits that were wrong at a mean of 1e11 standard deviations to non-convergence.
- **Rev 2:** first row subtracted; strict gate; one condition number that includes the intercept, and a stop without convergence, in place of two limits; a time limit for `lpSolve`.
- **Rev 2, recheck 2026-12-29: FAIL, one blocker.** The gate and the condition number held. The separation check still missed ties inside a product (21 of 300) and with dummies in place of the intercept.
- **Rev 3:** the subtraction goes; the allowance and the 0.5 cutoff, proposed by the review and tested here on 9,900 designs without a wrong answer, replace it. Convergence from the extract, a cap on time limits, the limits of rule 3, and a fit table for both equations. Not reviewed again; the review of the code covers it.
- **Rev 3, reviews by Codex (astra 6.3, medium) and Neon (xhigh, source text only), 2026-12-29: FAIL.** Reproduced and corrected in rev 4:
    - the allowance in the separation check adds up, so slightly overlapping data were called separated (both reviewers; my own check of this had used a flawed example);
    - `X:M` models with an extreme treatment mean were left out of part 1 and are silently wrong today (Neon);
    - fits with an extreme outcome mean passed part 3 (Codex); the second limit also covers most of the gap of the first review, predictors that explain almost everything;
    - the draw formula left out the column scale, the eigenvalue limit was not relative, a time limit in one equation could hide behind the other, and the order of the stops was not stated.
- Not adopted: a covariance matrix edited by less than 1e-6 of its own size still passes the gate (Codex, with a relative edit of 1e-8 to an intercept variance); that is within the rounding of such a matrix. The condition number stays unweighted (Neon); no failing case was shown.
- **Rev 4, code reviews by Codex and Neon, 2026-12-29: FAIL.** Reproduced, turned into failing tests, and corrected in rev 5:
    - the second pass used one allowance for all directions, so a slight overlap beside an unrelated near copy was called separated (Codex); the square of a raw day was dropped before the shift (Neon);
    - lavaan fits with several mediators crashed in the new stop (Neon);
    - an equation that could not be rebuilt hid an inaccurate one; the covariance between equations was compared with a standard error that can be huge; extreme units overflowed (Codex);
    - the draw from the design used rows that were not fitted, and failed at a residual SD of 0; an old lpSolve without a time limit gave a misleading message; a fit that did not converge crashed when its design could not be rebuilt (Neon).
- Not adopted: the extreme mean of an outcome in a lavaan fit is not checked, and the strict refit runs twice when the design is used (Neon). Neon's example of a false separation with a near copy of 1e-11 was a real separation.
- **Found after rev 5, through a question from medfit:** when rounding makes the residual SD exactly 0, `.fit_rounding()` returned 0 and the fit passed; P_med was 0.34 instead of about 0.54, without a warning. It now returns `Inf`, with a test. In 768 Gaussian fits with a strong squared-date effect (condition number up to 5e7), 148 were off by more than 0.1 standard errors and all now stop; the 505 that pass are within 0.0072. Not tested: a strong signal in a binary model. Not covered: an extract that does not store the outcome model's variables; `pmed()` then only warns that it could not check it.
- **Full suite on rev 5: 4 errors** (an earlier note that it was clean came from an unfinished log). The new stop refused perfect fits such as `Y = 0.5 * M`, which are accurate, and crashed on hand-built parallel extracts without names. A rounding error that cannot reach P_med (1e-8 of the scale of `.pmed_scale()`) no longer stops; extracts that lack names are left to the refit check. The exemption is not applied to `X:M` or binary models.
- **Fable's review of the reviews, 2026-12-29: FAIL.** Reproduced and corrected in rev 6: the second separation pass still called slightly overlapping data separated (61 of 960 designs), and the check was slow on large ordinary data (6.2 s against 0.44 s at 100,000 rows; undecided after 204 s at 200,000). Neon's finding on speed had been rejected wrongly. The solver also reports its time limit as status 1, which was not recognized. While building: a second solve that failed was read as separation, and an outdated rounding error ended the search one step early.
- **Last round, rev 6, Codex and Neon, 2026-12-29: FAIL.** Reproduced and corrected in rev 7: the exemption for perfect fits hid a wrong sign (Codex; 0.10.1 has the same wrong result without a message); one extreme value of a predictor made overlapping data "separated", because the solver returned a direction that broke its limits (Codex); perfect fits with several mediators stopped (Neon); "no separation" was accepted below the rounding error (Neon's argument; its example did not reproduce, but the 5 known misses in 8,100 designs were of this kind); the rounding error of a chain of columns was too small; rows that were not fitted counted in the accuracy check; NEWS promised unchanged numbers near the limit of part 1; several tests let broken code pass.
- Not reproduced: Neon's false "separated" for a slight overlap at 100,000 rows. Not adopted: scoping `tidy.logLik` in RMediation is that package's decision; the proposal already names the risk.
- **Rev 7, Codex and Neon, 2026-12-29: FAIL.** Reproduced and corrected in rev 8: an error in `b` was not multiplied by the size of `a` (P_med 0.396 instead of 0.5, with several mediators; 0.10.1 has it too); a mediator that covariates determine, without a treatment effect, stopped; the refitting bootstraps blamed lpSolve or lost their limits without a word when the check was undecided; the time limit was per program; a test did not notice when only the first mediator was checked. Two small error terms were added to the bound (Neon's argument; no failing case).
- Documented, not changed: the known limits in part 2. Not reproduced: Neon's own example for the first point, and its stop for `b = 0`.
- By the author's decision there is no further review round. Rev 8 itself has not been reviewed.
- **Release pull request, Codex and Neon, 2026-12-29: FAIL, no change to the calculations.** Codex: an edit of the covariance matrix below its own rounding error is ignored (added variance 2 beside a rounding error of 343,000), and a few extracts without an intercept that 0.10.1 computed now stop; both are in NEWS. Neon: a false "separated" at 9 digits of agreement, where NEWS had said 13; NEWS and part 2 corrected. Two messages left out `data =` or advised centering for an outlier; corrected. Left for later: more tests of the accuracy check in the mediator equation, of `.path_size()`, and of the slack margin in the bound.
