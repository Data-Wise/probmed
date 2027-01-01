# SPEC: probmed respects a residual covariance of 0 that the user states in medfit

Status: rev 1, 2026-12-31, **approved by the author on 2026-12-31 with both recommended decisions.** Built on 2027-01-01 against medfit's `dev` (`27452cfd`). As built, the rule is limited to `lm()` and `glm()` fits, so that medfit's later record for SEM fits cannot switch on draws that are not built. It carries out decision 8 of `docs/decisions/ADR-006-sem-residual-variances.md`: part of 0.13.0, and built when medfit's reviewed code is on its `dev`. Not reviewed.

## Problem

With several mediators, probmed estimates the correlation of their residuals from the data (0.13.0). The next medfit lets the user state that there is none: `extract_mediation(..., residual_cov = M1 ~~ 0*M2)`. probmed does not read that. Checked with medfit's branch (`b3713814`, not final): with a sample correlation of .62, the results of all four methods are the same with and without the stated 0, and no message says so.

## What medfit records

`extract@residual_cov$pairs` has one row for each pair of mediators, with `stated`, `status` and the correlations.

| Extract | `stated` | `status` |
|---|---|---|
| Nothing stated, `lm()` | `FALSE` | `"estimated"` |
| Nothing stated, medfit cannot compute it | `FALSE` | `"not_computed"` |
| `M1 ~~ 0*M2`, for every pair | `TRUE` | `"zero"` |
| lavaan and `fit_sem()` fits | property is `NULL` until medfit's second pull request |  |
| Extracts of medfit up to 0.30.0 | no property |  |

For `lm()` fits medfit stops when only some pairs are stated as 0, or when a value other than 0 is stated. So there are only two cases: all pairs, or none.

## Change

**1. The rule.** The residuals are taken as independent when every pair has `stated = TRUE` and `status = "zero"`. Everything else stays as it is, also `"not_computed"`, which is not a statement of the user. The property is read with `S7::prop_exists()`; no property and `NULL` mean "not recorded".

**2. What each method does then.**

| Method | With a stated 0 |
|---|---|
| `"plugin"` | P_med by the independent formula |
| default | the `a` paths are drawn from the extract's matrix, whose block between mediators is 0; each residual variance gets its own chi-square factor with the `df` of its equation |
| `"nonparametric_bootstrap"` | the independent formula in every resample; resampling itself does not change |
| `"mbco"` | no change: it assumes independent residuals anyway. Its warnings that recommend another method because of the correlation do not appear |

The estimate of the natural indirect effect does not change. Its default interval does, because the `a` paths are drawn independently.

One factor for each mediator, and not one for all, because `Omega` is now known to be diagonal: its entries are separate variances. The `df` come from the records of the fits, as with one mediator (`.residual_df()`), so the data are not needed, and `poly()` in a mediator model does no harm.

**3. A warning when the data speak against it** (class `probmed_stated_zero_covariance`; decision 1): when the plug-in P_med with the sample correlation differs by more than 0.01, the limit that `"mbco"` uses already. It gives both values and the largest sample correlation, and says that the stated 0 was used. For every method, `"mbco"` included. No warning when the correlation cannot be computed.

**4. Diagnostics.** `diagnostics$parallel$residual_covariance` is `"stated_zero"`, beside `"data"` and `"independent"`. The two plug-in values stay. `print()` says "residuals independent, as stated in the model".

**5. Text that becomes wrong.** Without a rebuilt design, for example with `poly()` in a mediator model, the default method warns that it assumes independent residuals. With the new medfit the extract's matrix has the covariance of the `a` paths, so the draws use it and only P_med's formula does not. The warning says so. No number changes.

**6. Also:** help of the parallel method, the article on parallel mediation, NEWS, and `CLAUDE.md`. medfit's message about an estimated covariance does not come from `pmed()`: its formula interface takes one mediator.

## Not in this spec

- **lavaan and `fit_sem()` fits.** medfit records nothing for them yet, so `M1 ~~ 0*M2` in a lavaan model is still replaced by the estimated correlation. The rule above will apply unchanged when medfit's second pull request is there, but the draws of the variances then need the standard errors of the fit, and mixtures become possible. That needs a decision then. Until then the help says it.
- Using medfit's correlation when probmed cannot rebuild the design.

## Evidence

4,000 simulated data sets per row, 100 rows, two mediators, `a = b = 1` for both, 1,000 draws of the default method by the formulas, not by the package. Coverage of 95% intervals of P_med, simulation error 0.3 to 0.6 points.

| True correlation | True P_med | Stated 0 | Bias | Estimated (now) | Bias |
|---:|---:|---:|---:|---:|---:|
| 0 | .793 | 94.6 | -.003 | 94.3 | -.003 |
| .3 | .772 | 87.5 | +.017 | 94.4 | -.002 |
| .5 | .760 | **80.0** | +.029 | 94.4 | -.002 |
| -.3 | .819 | 90.9 | -.030 | 94.4 | -.004 |

- **A right 0 gains little:** the interval is 2% narrower.
- **A wrong 0 costs much.** That is the reason for the warning. The interval of the natural indirect effect suffers too: 89.6% at a correlation of .5.

## Acceptance

1. With a stated 0, `"plugin"` equals the independent formula to 1e-12, and each draw of the default method and of the nonparametric bootstrap equals one computed apart from the same random numbers. With equal and with different covariates, two and three mediators. Wrong versions that must fail: the estimated correlation; one factor for all mediators; fixed variances.
2. The same data without a statement give today's numbers to the last digit, with the new medfit and with 0.21.3 and 0.29.0.
3. `"not_computed"`, `NULL` and a missing property are not taken for a stated 0.
4. `"mbco"`: limits identical with and without the stated 0; no warning that recommends another method.
5. The warning appears at a difference above 0.01 and not below, once, for each method.
6. A stated 0 with `poly()` in a mediator model runs with the plug-in and the default method, without the warning of change 5.
7. An example that runs against medfit's `dev` in a scratch library, not only with a mock extract. The tests skip without the property.
8. Coverage once with the package for the first and third row of the table: at least 92.5% with a true 0, and the warning in most data sets with .5.
9. Full suite with medfit 0.21.3, 0.29.0 and its `dev`; `R CMD check --as-cran`; one review of the code by Codex.

## Decisions for the author

1. **Warn when the data contradict a stated 0** (recommended, approved), or stay silent because the user stated it on purpose. A silent wrong 0 gave 80% coverage in the table. The cost is a warning for users who know what they do.
2. **lavaan and `fit_sem()` fits come later** (recommended, approved), when medfit records them. The alternative is that 0.13.0 waits for medfit's second pull request too.
