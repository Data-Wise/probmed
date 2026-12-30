# SPEC: the default method draws the residual standard deviations, one mediator

Status: rev 3, approved by the author on 2026-12-30 with both recommended decisions. Not built yet. Codex reviewed rev 1 and rev 2 (both NOT READY); rev 3 repairs the findings and was not reviewed again, so the review of the code must cover the rule for SEM fits. See the review log. It follows decision 2 of `tasks/SPEC-correlated-mediators-2026-12-30.md`: a short spec of its own, in the same release (0.13.0).

## Problem

The default method, `"parametric_bootstrap"`, draws the coefficients and keeps the residual SDs of the fit fixed. P_med depends on both. With a strong effect the uncertainty of the SDs matters, and the P_med interval is too narrow. More rows do not help, because both kinds of uncertainty shrink together.

The natural indirect effect does not depend on the SDs when the outcome is Gaussian, so this fault does not reach it.

With several mediators the default method already draws them (0.13.0), except where it falls back on the calculation of 0.12.0.

## Change

For each draw, the default method also draws the residual variance of each Gaussian equation:

`sigma*^2 = sigma^2 * chi^2(df) / df`, one factor per equation. Where `df` comes from depends on the fit, see below.

| Model | Drawn |
|---|---|
| Gaussian mediator and outcome, also with `X:M` | both SDs |
| Binary mediator, Gaussian outcome | the outcome's |
| Gaussian mediator, binary outcome | the mediator's (P_med and the natural indirect effect) |
| Both binary | nothing; all numbers stay |

- **`lm()` and `glm()` fits:** `df` is the number of rows of that equation minus its coefficients (those that `lm()` left out do not count). The factors are independent, and come after all coefficient draws, the mediator's first. In least squares the residual variance is independent of the coefficients of its equation. The spread of the `b` path depends on the mediator's values, so for the mediator this is an approximation, which the simulation supports.
  - Rows and coefficients come from the record that medfit keeps per equation since 0.27.0 (`equations`). Without it, from `n_obs`, if the extract has data without missing values. Otherwise the SD stays fixed, with the warning below.
- **SEM fits (lavaan and `medfit::fit_sem()`):** the fit has its own standard error for each residual variance, in the covariance matrix from which the coefficients are drawn. Today the method draws these variances and ignores them. Now it uses them: `df = 2 sigma^4 / se^2`, and the drawn normal value is turned into the chi-square value at the same quantile, so that it stays positive.
  - Plain fits give `df = n`. Robust, clustered, bootstrap and weighted fits bring their own uncertainty, `"fiml"` counts the rows of each equation, and data are not needed.
  - A variance that the model fixes (`Y ~~ 1*Y`) has no standard error, so it is known and stays fixed, and the other one is still drawn. A variance with a label (`M ~~ v*M`) is found by its value; two variances with one label get one draw.
  - No random number is added for these fits.
- **Warning** (class `probmed_fixed_residual_sd`), whatever P_med is, when an estimated SD cannot be drawn: no usable rows, fewer than 1 degree of freedom, or a labeled SEM parameter that could be the variance but cannot be matched. It names the equation, and says that the P_med interval is probably too narrow. The other equation is still drawn. No warning for a known variance.
- **A residual SD of 0** stays 0, without a warning of its own.
- **What moves for a given seed:**

| | |
|---|---|
| P_med of the default method, its interval and draws, with a Gaussian variable | moves |
| Natural indirect effect, Gaussian mediator and binary outcome | moves |
| Natural indirect effect with a Gaussian outcome; the coefficient product and its interval; two binary variables | stays |
| All other methods; several mediators; `evaluator = "simulate"` (decision 1) | stays |
| Random numbers that the user draws after `pmed()` without a seed | move for `lm()` and `glm()` fits, not for SEM fits |

- **The estimate** of the default method is the mean of its draws. On average over data sets it moved by at most 0.0025 in the simulation; in a single data set it can move more (0.007 in one with 20 rows).
- Diagnostics: `diagnostics$residual_sd` names each Gaussian equation as `"drawn"`, `"known"` or `"fixed"`, for the default method with the exact calculation only. Results of earlier versions do not have it, and still print.
- Texts: help of `pmed()` and `PmedResult`; the articles on choosing an interval (the row on strong effects that 0.12.0 added goes; its older coverage tables say that they were made with fixed SDs), the introduction, lavaan (robust and clustered fits, fixed variances) and those that print default results; README; NEWS: rerun default P_med intervals, above all for strong effects or a small contrast; the known problem of 0.12.0 is repaired; `CLAUDE.md`.

## Evidence

2,000 simulated data sets per row, 1,000 draws, 95% intervals of P_med, simulation error about 0.5 points near 95% and up to 0.8 for the low values. In the row with `X:M`, `b` is the slope at the treated level, and the interaction is 0.5. Our own code for the formulas, not the package.

| Model | a, b | Rows | P_med | Fixed (now) | Drawn | Width |
|---|---|---:|---:|---:|---:|---:|
| Gaussian | 0, 0 | 100 | .50 | 99.8 | 99.8 | 1.01 times |
| | 0, .4 | 50 | .50 | 96.0 | 96.0 | 1.02 |
| | .4, .4 | 100 | .54 | 94.2 | 94.6 | 1.01 |
| | 1, 1 | 100 | .69 | 93.4 | 93.9 | 1.03 |
| | 1, 3 | 100 | .75 | 92.8 | 94.1 | 1.05 |
| | 2, 1 | 100 | .84 | 92.8 | 95.2 | 1.09 |
| | 2, 3 | 20 | .91 | **88.2** | 93.0 | 1.11 |
| | 2, 3 | 50 | .91 | 90.0 | 94.6 | 1.15 |
| | 2, 3 | 100 | .91 | 90.7 | 95.1 | 1.17 |
| | 2, 3 | 1000 | .91 | **89.3** | 94.6 | 1.19 |
| | 3, 3 | 100 | .98 | **83.8** | 94.7 | 1.34 |
| Gaussian with `X:M` | 2, 3 | 100 | .91 | 89.8 | 94.6 | 1.17 |
| Binary mediator | 1, .5 | 200 | .53 | 94.8 | 94.9 | 1.01 |
| | 2, 1 | 100 | .62 | 94.6 | 95.0 | 1.03 |
| | 3, 2 | 100 | .77 | 93.8 | 94.6 | 1.03 |
| | 3, 2 | 400 | .77 | 95.0 | 95.8 | 1.03 |
| Binary outcome | 1, 1 | 200 | .60 | 95.2 | 95.2 | 1.00 |
| | 2, 1.5 | 400 | .74 | 95.3 | 95.8 | 1.02 |

- The package itself shows the same fault (1,000 data sets per row, 100 rows): 91% at .84 and 90% at .91 for the default method, against 94% for the nonparametric bootstrap and 94% to 95% for `"mbco"`.
- **With a binary variable the gain is small or none.** The change is still right there, and one rule for all is simpler to state.
- **Without an effect** intervals get 1% to 2% wider, and coverage stays.
- **A small contrast hides the fault.** With `a = b = 3`, a treatment with SD .5 and a contrast of .2, P_med is only .66, and coverage is 83.8% fixed, 94.5% drawn (4,000 data sets; Codex: 82.2% and 93.6%). The size of P_med is no guide, so the warning does not use it, and NEWS gives no limit either.
- **Real lavaan fits,** 1,500 data sets per row, simulation error about 0.6 points:

| Fit | Rows | Fixed (now) | Drawn | Width |
|---|---:|---:|---:|---:|
| plain, 2, 3 | 100 | 88.6 | 93.2 | 1.17 times |
| plain, small contrast (above) | 100 | **83.6** | 93.4 | 1.40 |
| outcome variance known, 2, 3 | 100 | 89.7 | 95.0 | 1.16 |
| one label for both variances, 2, 1 | 100 | 93.4 | 95.7 | 1.09 |
| `"MLR"`, residuals from t with 6 df, 2, 3 | 200 | **83.9** | 93.3 | 1.32 |
| 60 clusters of 5, 2, 3 | 300 | 90.7 | 93.3 | 1.10 |
| `"fiml"`, 30 outcomes missing, 2, 1 | 100 | 91.2 | 93.9 | 1.10 |

- **Limits.** The evidence is for models that hold, with the same residual variance in all arms. With unequal variances the interval can become too wide or stay too narrow: 40 rows, 10 treated, mediator SDs 1.3 and .7 gave 93.9% fixed and 97.2% drawn; Codex's other cases went from 84% to 91% and from 44% to 49%. With an omitted confounder no interval is right. With fewer than about 5 degrees of freedom it stays below 95% (Codex: 90% to 92%). The help says this in one sentence.

## Acceptance

1. **The factors,** 20,000 draws, coefficients without spread: `df * sigma*^2 / sigma^2` has the mean and variance of chi-square with the `df` of its equation to within 4%, and its 5%, 50% and 95% quantiles to within 3%; the two are uncorrelated. In a data set with covariates, 12 rows and one missing outcome (`df` 9 and 7). Wrong versions that must fail: fixed SDs, `n` for `df`, one `df` for both, one factor for both.
2. **Each draw** of P_med and of the natural indirect effect equals one computed apart from the same random numbers: every row of the first table, an SEM fit, both levels of `outcome_treatment`, logit and probit, a reversed contrast.
3. **What stays** in the table above stays to the last digit, with a seed, and what moves does move. `scripts/compare-builds.R` checks it against the build before, with a list of the fields that may move per model and method; anything else is a fault. The script needs two repairs first: some calls labeled as seeded run without a seed, because they share their arguments, and `--simulate` switches the new build only.
4. **SEM:** the `df` of plain, `"wishart"`, `"MLR"`, clustered, weighted, bootstrap and `"fiml"` fits and of three `fit_sem()` fits equal `2 sigma^4 / se^2` from lavaan or medfit itself; `M ~~ 1*M` and `Y ~~ 1*Y` keep that SD and draw the other, without a warning; labeled and equal variances; data removed; a labeled parameter that matches nothing.
5. **The warning** appears for each reason in the list, also at a P_med of .55, and never for `lm()` fits with records or for known variances.
6. **Edge cases:**

| Case | Result |
|---|---|
| one `df` missing | that SD fixed, warning; the other drawn |
| `df` of 1 | drawn |
| `df` of 0 | that SD fixed, warning, or today's stop |
| a residual SD of 0 | as today |
| a contrast of 0 | P_med .5 in every draw, as today |
| a coefficient that `lm()` left out | not counted in `df`, or today's stop |
| nearly dependent predictors (draws from the design) | drawn, factors after the coefficients |
| medfit 0.21.3, no records | `n_obs`; with missing values: fixed, warning |
| a result saved by 0.12.0 | prints as before |

7. **Coverage once with the package,** 2,000 different data sets each, missing intervals count as misses. It fails with a coverage below 93.0 or above 97.0, or a mean width more than 10% from this simulation: Gaussian .4, .4 (0.0917), 2, 3 (0.1004) and 3, 3 (0.0396), `X:M` (0.1000), binary mediator 3, 2 (0.1502), each with 100 rows, binary outcome 2, 1.5 with 400 rows (0.0739), and the small contrast.
8. **Manuscript comparison:** all rows with `evaluator = "simulate"` are equal in both builds, compared directly, because the script's exit status does not cover them.
9. Older tests that assert fixed SDs are changed, not removed: `test-evaluator.R`, `test-nie.R`, `test-parity-gate.R`. The records of earlier coverage studies stay as they are, and their scripts (`scripts/coverage-exact/`) say which version they need.
10. Full test suite with medfit 0.21.3 and the current one, help and site built, `R CMD check --as-cran`, one review of the code by Codex.

## Decisions for the author

1. **`evaluator = "simulate"` keeps the SDs fixed** (recommended). Its purpose is to give the results of 0.8.0, and the comparison with the manuscript uses it. Its help then says that its P_med intervals are too narrow for strong effects. The alternative is to draw them there too, which gives up that purpose.
2. **All model types with a Gaussian variable** (recommended), or only those with two Gaussian variables, where the fault is large.

## For the manuscript

If it reports default intervals of P_med for strong effects, or recommends the default method for them, they are too narrow. This spec changes nothing in the manuscript's repository.

## Review log

**Rev 2, Codex (same settings): NOT READY,** 4 major and 3 minor findings. The major ones were checked with own simulations or lavaan fits, and all hold.

- **Major:** (1) the check of rev 2 whether an SEM is "plain" let robust and clustered fits through; (2) the warning above .7 missed serious undercoverage at .66; (3) one fixed variance froze both; (4) the fallback for the degrees of freedom could be wrong. Codex proposed to keep SEM fits fixed until medfit records how a model was fitted. **Rev 3 does something simpler:** the standard errors of the variances are already in every SEM extract, of medfit 0.21.3 too, and they answer (1) and (3) without a check of the kind of fit and without a change in medfit. (2): the warning no longer looks at P_med. (4): stricter, and it warns.
- **Minor:** limits with unequal variances are stated; the table of what stays; missing tests, scripts and numbers.

**Rev 1, Codex (astra 6.3, medium): NOT READY.** It confirmed the draw for ordinary regressions, the table, and that no common case gets clearly worse.

- **Major, all repaired:** SEM fits with fixed or constrained variances would have been drawn too; the degrees of freedom need the rows of each equation (repaired, although the effect is small: see "Rows and coefficients"); acceptance test 3 claimed too much, and the comparison script has two faults.
- **Minor, repaired:** the bound on how much the estimate moves held for averages only; wording about the natural indirect effect; details of the simulation; tests and texts that were missing from the list.
