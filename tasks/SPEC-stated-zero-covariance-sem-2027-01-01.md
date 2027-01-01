# SPEC: probmed respects a residual covariance of 0 that the user states in a lavaan or `fit_sem()` model

Status: rev 1, 2027-01-01, **approved by the author on 2027-01-01 with the four recommended decisions.** Built the same day against medfit's `dev` (`dcccd603`). It continues `tasks/SPEC-stated-zero-covariance-2026-12-31.md`, which covers `lm()` and `glm()` fits (released in 0.13.0) and left SEM fits for later.

## Problem

`M1 ~~ 0*M2` in a lavaan model says that the residuals of the two mediators are not correlated. probmed 0.13.0 does not respect it: it estimates the correlation from the data and uses that. For `lm()` fits it respects the same statement. So the same data and the same assumption give different results:

| Fit with a stated 0, same data (sample correlation near .5, 300 rows) | P_med | 95% interval | Residuals taken as |
|---|---:|---|---|
| `lm()`, `residual_cov = M1 ~~ 0*M2` | .607 | .568 to .644 | independent, as stated |
| lavaan, `M1 ~~ 0*M2` | .599 | .552 to .644 | correlated, from the data |

Why SEM fits were left out of 0.13.0: an SEM that leaves `M1 ~~ M2` out also has a covariance of 0, and lavaan's result does not show which of the two the user meant. medfit's `dev` (`dcccd603`, not released) now records it.

## What medfit records for SEM fits

Checked with `dcccd603`. `extract@residual_cov$pairs` has one row for each pair.

| Model text | `stated` | `status` | 0.13.0 uses |
|---|---|---|---|
| no line for `M1`, `M2` | `FALSE` | `"zero"` | correlation from the data |
| `M1 ~~ M2` | `TRUE` | `"estimated"` | correlation from the data |
| `M1 ~~ 0*M2` | `TRUE` | `"zero"` | correlation from the data: **the problem** |
| `M1 ~~ 0.2*M2` | `TRUE` | `"fixed"` | independent residuals, with a warning |

`se_label` names the standard errors, for example `se = "robust.huber.white", observed information`. Two-level fits have no record.

## Why lifting the `lm()` limit is not enough

`.stated_zero_covariance()` accepts only `stats` fits. With that limit removed, **all six fits that were tried stop** (lavaan with standard, robust, MLR, bootstrap and FIML standard errors, and `fit_sem()`). The message says that the extract was edited by hand, which is wrong. The code wants a covariance of exactly 0 between the `a` paths, and an SEM does not have that:

- **Ordinary standard errors:** rounding leaves values such as 2e-18 or 3e-14.
- **Robust and bootstrap standard errors:** the covariance is real (.0069 and .0053 in the example), because these do not rely on the stated 0.

Beyond that, the variances would stay fixed: `.residual_df()` finds no degrees of freedom in an SEM extract.

## Change

**1. The rule** is the one for `lm()`: every pair has `stated = TRUE` and `status = "zero"`. Everything else stays as it is now.

**2. What the default method draws from.** P_med uses the independent formula in every case.

| SEM fit | `a` and `b` paths | Residual variances |
|---|---|---|
| Least squares reproduces it, ordinary standard errors | as now (`"least_squares"`), with 0 between the `a` paths | one chi-square factor for each, with its own least-squares `df` |
| Least squares reproduces it, robust or bootstrap standard errors | the matrix of the fit, unchanged; the existing warning stays, without its advice to add `M1 ~~ M2` | the same |
| Least squares does not reproduce it (FIML, constraints) | the matrix of the fit | fixed, with the existing warning `probmed_fixed_residual_sd` |

With a stated 0 the equations are separate, so least squares gives lavaan's paths also when the mediators have different covariates (checked). With an estimated covariance it does not.

**3. The stop for an edited extract** stays for `stats` fits only. For an SEM no such check is possible.

**4. The other methods.** `"plugin"` and `"nonparametric_bootstrap"` use the independent formula. `"mbco"` keeps its limits and no longer recommends another method because of the correlation. Standardized extracts still allow only `"plugin"`.

**5. Messages.** The warning `probmed_stated_zero_covariance` applies as for `lm()`: when P_med with the sample correlation differs by more than 0.01. Its advice changes for an SEM: write `M1 ~~ M2` in the model. When the correlation cannot be checked and the 0 is stated, the warning about unchecked correlation does not appear.

**6. Also:** help of the parallel method, the article on parallel mediation, `CLAUDE.md`, and NEWS under changed results.

## Who sees other results

Only users with `M1 ~~ 0*M2` for every pair in a lavaan or `fit_sem()` model, or with `residual_cov` naming every pair as 0 in the call, and only with a medfit that has the record. Models without the line and without that argument do not change.

## Evidence

2,000 simulated data sets per row, two mediators, `a = b = 1` for both, a stated 0, 1,000 draws. lavaan supplied the estimates and the matrices; P_med was drawn by formula, not by the package. Coverage of 95% intervals of P_med in percent; simulation error about 0.5 points near 95 and up to 1.1 near 60.

| Rows | True correlation | Change 2, ordinary | Change 2, robust | lavaan's ordinary matrix | Correlation from the data (now) |
|---:|---:|---:|---:|---:|---:|
| 50 | 0 | 95.3 | 95.2 | 94.9 | 94.2 |
| 100 | 0 | 95.0 | 94.8 | 94.5 | 95.1 |
| 300 | 0 | 94.7 | 94.7 | 94.5 | 94.7 |
| 50 | .5 | 83.2 | 89.4 | 82.8 | 93.8 |
| 100 | .5 | 78.1 | 86.0 | 77.6 | 94.8 |
| 300 | .5 | **60.8** | 72.1 | 61.0 | 94.3 |

- **A right 0 is safe and gains little:** the intervals are 2% to 3% narrower than now.
- **A wrong 0 is costly, and more data make it worse,** because P_med itself is biased. The warning is the protection.
- Least squares and lavaan's own matrix differ by less than the simulation error. Least squares is kept because 0.13.0 already uses it and `lm()` fits give the same.

## Not in this spec

- **Some pairs stated as 0, others estimated** (decision 2). Now they give independent residuals with a warning when the constraint moves the fit, as in the three-mediator example.
- A covariance fixed at another value, and two-level fits.
- Drawing the variances when least squares does not reproduce the fit. medfit's next record (where each variance comes from) makes that possible. Nothing else here waits for it.

## Acceptance

1. With a stated 0, `"plugin"` equals the independent formula to 1e-12, and each draw of the default method equals one computed apart from the same random numbers, for the three rows of change 2. Two and three mediators, equal and different covariates. Wrong versions that must fail: the sample correlation; one factor for all mediators; fixed variances; the robust covariance of the `a` paths set to 0.
2. All six fits above run, and none says that the extract was edited.
3. lavaan and `lm()` with the same data and the same stated 0 agree in P_med once the divisor of the residual variances (`n` or `df`) is the same.
4. Without the line, with `M1 ~~ M2`, with a fixed .2, with a mixture, and with medfit 0.21.3, 0.29.0 and 0.31.0: today's numbers to the last digit.
5. The warning appears once above a difference of 0.01 and not below, with the advice for an SEM.
6. `"mbco"`: limits identical with and without the stated 0.
7. Coverage once with the package: 100 rows, correlation 0 (at least 92.5%) and .5 (the warning in most data sets).
8. Full suite with the four medfit versions, `R CMD check --as-cran`, one review of the code.

## Decisions for the author

1. **Respect `M1 ~~ 0*M2` in SEM fits** (recommended), although results change for these models. The alternative is to keep the correlation from the data and only say so in a message. That protects against a wrong 0, but ignores what the user wrote, and `lm()` fits already respect it.
2. **Mixtures stay as they are** (recommended): the rule needs a 0 for every pair. Respecting single pairs needs a constrained estimate of the correlations and its own derivation.
3. **Robust and bootstrap standard errors: keep the matrix of the fit,** with its covariance between the `a` paths (recommended). Setting it to 0 would change standard errors that the user chose.
4. **Build now against medfit's `dev`, release after medfit's next release** (recommended). The tests skip without the record.

## Result (2027-01-01)

- **Coverage with the package,** 1,500 data sets per row, 100 rows: 94.5% with a true correlation of 0 (the warning in 19%), 79.6% with .5 (the warning in all).
- **Unchanged results:** 96 calls without a 0 for every pair are identical to `dev`, warnings included, with medfit 0.21.3, 0.31.0 and `dcccd603`. The 32 calls with such a 0 change only with `dcccd603`.
- **Codex's review** found two errors in numbers, both fixed with a test. Robust standard errors were taken for ordinary ones in balanced data, where the values agree; medfit's `se_label` now decides. The variances stayed fixed when the correlation in the data could not be computed; a stated 0 does not need it (`.sem_least_squares()`).
- 13 planted errors are caught by the tests.
