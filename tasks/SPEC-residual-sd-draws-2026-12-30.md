# SPEC: the default method draws the residual standard deviations, one mediator

Status: **rev 5 (2026-12-31).** Not built. Decisions 1 and 2 were approved on 2026-12-30. The author agreed on 2026-12-31 to find an SEM variance by its name only; rev 5 tightens that rule after four reviews. Decision 3 was taken on 2026-12-31. It follows decision 2 of `tasks/SPEC-correlated-mediators-2026-12-30.md`: a short spec of its own, in the same release (0.13.0).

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
  - Rows: the length of `row_names` in the record that medfit keeps per equation since 0.27.0 (`equations`). Not `data_rows`, which was `NULL` for the outcome model when `extract_mediation()` got no `data`; and not `n_obs`, which was 60 there for an outcome model with 59 rows (one missing value). Coefficients: the estimates named `m_...` or `y_...` that are not `NA`; `a`, `b` and `c_prime` repeat some of them and do not count. Without a record, or without `row_names` in it, the rows are `n_obs`, but only if the stored data have that many rows, hold both the mediator and the outcome, and have no missing value: data stored without `data =` can be the mediator model's alone and then look complete. Otherwise the SD stays fixed, with the warning below.
- **SEM fits (lavaan and `medfit::fit_sem()`):** the fit has its own standard error for each residual variance, in the covariance matrix from which the coefficients are drawn. Today the method draws these variances and ignores them. Now it uses them: `df = 2 (est / se)^2`, and the drawn normal value is turned into the chi-square value at the same quantile, so that it stays positive. The upper half is computed from the upper tail, so that a large normal value cannot give `Inf`.
  - Plain fits give `df = n`; robust, clustered, bootstrap and weighted fits bring their own uncertainty. It is an approximation that has the mean and variance of the fit's estimate. Fits with missing values (`missing = "fiml"`) do not get here: `pmed()` stops for them, as today.
  - **Which variances are drawn.** The estimate named `M~~M` or `Y~~Y` (with the names of the variables), if it equals `sigma^2` to a relative 1e-6, its standard error is above 0, and `df` is above 2. The standard error is looked up by position, after `.vcov_in_order()`. Nothing is searched by value: with `Y ~~ 1*Y` and a balanced treatment of -1 and 1, `X~~X` is 1 as well.
  - **All others stay fixed, with the warning, and the other equation is still drawn:** a labeled variance (`M ~~ v*M` is stored as `v`), a variance that the model fixes (`Y ~~ 1*Y` is not stored), one on a bound (standard error 0), and one with a standard error as large as itself, where the chi-square value collapses toward 0. The extract does not tell the first two apart.
  - **Known limits, stated in the help:** the draws ignore bounds, as the normal draws do today, and constraints that tie a variance to another parameter hold only approximately. Two variances set equal without a label move together.
  - No random number is added for these fits.
- **Warning** (class `probmed_fixed_residual_sd`), whatever P_med is, when an SD is not drawn: no usable rows, fewer than 1 degree of freedom (`lm()` and `glm()`), or an SEM variance that fails the rule above. One warning per call, after the draws succeed, that names the equations. Text for SEM fits: the extract does not show whether this residual variance was estimated or fixed by the model; it was held constant; that is right if the model fixes it, and otherwise the P_med interval can be too narrow. It does not advise to remove a label or to free a variance.
- **Stops of today stay:** a covariance matrix with missing values, two estimates with one name (`M ~~ v*M` with `Y ~~ v*Y` in lavaan), and a lavaan extract whose `sigma` is not its named variance.
- **A residual SD of 0** stays 0, without a warning of its own.
- **What moves for a given seed:**

| | |
|---|---|
| P_med of the default method, its interval and draws, when at least one SD is drawn and the contrast is not 0 | moves |
| Natural indirect effect, Gaussian mediator and binary outcome | moves |
| Natural indirect effect with a Gaussian outcome; the coefficient product and its interval; two binary variables | stays |
| All other methods; several mediators; `evaluator = "simulate"` (decision 1) | stays |
| Random numbers drawn after `pmed()`, with or without a seed | move for `lm()` and `glm()` fits when an SD is drawn, otherwise stay |

- **The estimate** of the default method is the mean of its draws. On average over data sets it moved by at most 0.0025 in the simulation; in a single data set it can move more (0.007 in one with 20 rows).
- Diagnostics: `diagnostics$residual_sd`, a character vector with the names `m` and `y`, Gaussian equations only, with the values `"drawn"` or `"fixed"`. With `evaluator = "simulate"` there is no draw, no warning and no such entry. Results of earlier versions do not have it, and still print.
- Texts: help of `pmed()` and `PmedResult`; the articles on choosing an interval (the row on strong effects that 0.12.0 added goes; its older coverage tables say that they were made with fixed SDs), the introduction, lavaan (robust and clustered fits, fixed variances) and those that print default results; README; NEWS: rerun default P_med intervals, above all for strong effects or a small contrast; the known problem of 0.12.0 is repaired; the development section now says "With one mediator the default method still keeps them fixed" and recommends other methods, which goes; `CLAUDE.md`; the comment "held fixed across parametric replicates" in `R/compute-bootstrap.R`.

## Evidence

2,000 simulated data sets per row, 1,000 draws, 95% intervals of P_med, simulation error (one standard error) about 0.5 points near 95% and up to 0.8 for the low values. In the row with `X:M`, `b` is the slope at the treated level, and the interaction is 0.5. Our own code for the formulas, not the package.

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
- **Real lavaan fits,** 1,500 data sets per row, simulation error about 0.6 points near 95% and up to 0.95 for the low values. The rows with one label for both variances and with `"fiml"` are gone: `pmed()` stops for both.

| Fit | Rows | Fixed (now) | Drawn | Width |
|---|---:|---:|---:|---:|
| plain, 2, 3 | 100 | 88.6 | 93.2 | 1.17 times |
| plain, small contrast (above) | 100 | **83.6** | 93.4 | 1.40 |
| outcome variance known, 2, 3 | 100 | 89.7 | 95.0 | 1.16 |
| `"MLR"`, residuals from t with 6 df, 2, 3 | 200 | **83.9** | 93.3 | 1.32 |
| 60 clusters of 5, 2, 3 | 300 | 90.7 | 93.3 | 1.10 |

- **Second simulation of the SEM rule (rev 4),** new code, 1,500 data sets per row, 1,000 draws, no failed fit:

| Fit | Rows | Fixed (now) | Drawn | Width |
|---|---:|---:|---:|---:|
| plain, small contrast | 100 | 81.6 | 92.9 | 1.40 times |
| `"MLR"`, t with 6 df (variance 1.5), 2, 3 | 200 | 86.4 | 92.5 | 1.21 |

  The first row agrees with the table above. The second has a narrower gain than there (1.32); the scale of the t errors there is not recorded, so the two may not be the same design.
- **SEM fits stay below 95%, far below with few rows for the number of covariates.** Their residual variances and standard errors do not count the estimated coefficients. Plain fits, `a = 2`, `b = 3`, 4,000 data sets, by the formulas (Fable found it with its own simulation, with nearly the same numbers):

| Rows, covariates | SEM fixed (now) | SEM drawn | `lm()` drawn |
|---|---:|---:|---:|
| 100, 0 | 89.1 | 93.9 | 94.2 |
| 40, 4 | 83.1 | 88.5 | 94.2 |
| 20, 3 | 77.4 | 82.3 | 92.7 |

  So for SEM fits the fault gets smaller, and is not repaired. NEWS and the lavaan article say so, and recommend `lm()` fits for small samples.
- **Limits.** The evidence is for models that hold, with the same residual variance in all arms. With unequal variances the interval can become too wide or stay too narrow: 40 rows, 10 treated, mediator SDs 1.3 and .7 gave 93.9% fixed and 97.2% drawn; Codex's other cases went from 84% to 91% and from 44% to 49%. With an omitted confounder no interval is right. With fewer than about 5 degrees of freedom it stays below 95% (Codex: 90% to 92%). The help says this in one sentence.

## Acceptance

1. **The factors,** 20,000 draws, coefficients without spread: `df * sigma*^2 / sigma^2` has the mean and variance of chi-square with the `df` of its equation to within 4%, and its 5%, 50% and 95% quantiles to within 3%; the two are uncorrelated. In a data set with covariates, 12 rows and one missing outcome (`df` 9 and 7). Wrong versions that must fail: fixed SDs, `n` for `df`, one `df` for both, one factor for both.
2. **Each draw** of P_med and of the natural indirect effect equals one computed apart from the same random numbers: every row of the first table, an SEM fit, both levels of `outcome_treatment`, logit and probit, a reversed contrast.
3. **What stays** in the table above stays to the last digit, with a seed, and what moves does move. `scripts/compare-builds.R` checks it against the build before, with a list of the fields that may move per model and method; anything else is a fault. The script needs repairs first: calls share their arguments, so some labeled as seeded run without a seed, and all `X:M` calls use `outcome_treatment = "x_ref"`; `--allow` permits new fields but not changed values; and `--simulate` switches the new build only.
4. **SEM:** the `df` of plain, `"wishart"`, `"MLR"`, clustered, weighted and bootstrap fits and of three `fit_sem()` fits equal `2 (est / se)^2` from lavaan or medfit itself. Checked on 2026-12-31 with medfit 0.29.0 and lavaan 0.7.4, from the extract alone: 100 and 100 (plain), 104.7 and 110.6 (`"MLR"`), 99 and 99 (`"wishart"`); `fit_sem()` 60 and 60, 62.8 and 64.1 (`se_type = "sandwich"`) with 60 rows. Drawn also without data. **Fixed, with the warning, and the other equation drawn:** `Y ~~ 1*Y`, also with a covariate path or `X~~X` equal to 1; `M ~~ v*M`; an active bound; a standard error as large as the estimate; a `fit_sem()` extract with an edited `sigma_y`, which runs without a message today. `Y~~Y` drawn with the standard error of the right row when the covariance matrix has no names. The stops listed above still stop.
5. **The warning** appears once for each reason in the list, also at a P_med of .55, once when both equations are fixed, and never for `lm()` fits with records or with `evaluator = "simulate"`.
6. **Edge cases:**

| Case | Result |
|---|---|
| one `df` missing | that SD fixed, warning; the other drawn |
| an outcome missing, `lm()` fits, no `data` argument | the outcome's `df` from its own rows |
| `df` of 1 | drawn |
| `df` of 0 | that SD fixed, warning, or today's stop |
| a residual SD of 0 | as today |
| a contrast of 0 | P_med .5 in every draw, as today |
| a coefficient that `lm()` left out | not counted in `df`, or today's stop |
| nearly dependent predictors (draws from the design) | drawn, factors after the coefficients |
| medfit 0.21.3, no records | `n_obs`; with missing values, or without the outcome in the stored data: fixed, warning |
| a result saved by 0.12.0 | prints as before |

7. **Coverage once with the package,** 2,000 different data sets each, 1,000 draws, missing intervals count as misses. The script with the designs and the seed is committed before the run. It fails with a coverage below 92.5 or above 97.0, or a mean width more than 10% from the reference. Gaussian designs: 100 rows, treatment 0 and 1 in equal numbers, residual SDs 1, no covariates; `a`, `b` of .4, .4 (0.0923), 2, 3 (0.1003), 3, 3 (0.0397), 3, 3 with a contrast of .2 (0.0541), and `X:M` (0.1002). These widths are from a new simulation (rev 5) and agree with those of rev 3 to within 1%. Binary mediator 3, 2 with 100 rows and binary outcome 2, 1.5 with 400 rows: the intercepts behind the old widths (0.1502, 0.0739) are not recorded, so the script computes its references from the formulas first.
8. **Manuscript comparison:** all rows with `evaluator = "simulate"` are equal in both builds, compared directly, because the script's exit status does not cover them.
9. Older tests that assert fixed SDs are changed, not removed: `test-evaluator.R`, `test-nie.R`, `test-parity-gate.R`. The records of earlier coverage studies stay as they are, and their scripts (`scripts/coverage-exact/`) say which version they need.
10. Full test suite with medfit 0.21.3 and the current one, help and site built, `R CMD check --as-cran`, one review of the code by Codex.

## Decisions for the author

1. **`evaluator = "simulate"` keeps the SDs fixed** (recommended). Its purpose is to give the results of 0.8.0, and the comparison with the manuscript uses it. Its help then says that its P_med intervals are too narrow for strong effects. The alternative is to draw them there too, which gives up that purpose.
2. **All model types with a Gaussian variable** (recommended), or only those with two Gaussian variables, where the fault is large.
3. **SEM fits in 0.13.0, by the rule above** (accepted 2026-12-31, after the reviews). Without it their intervals stay as they are: 77% to 89% in the last table, against 82% to 94%. The alternative (Codex Astra) is to change only `lm()` and `glm()` fits until medfit records where each variance comes from, because a name is no proof. The case that still passes needs a path with the label `"M~~M"` whose estimate equals the variance to 6 digits.

## Also in 0.13.0

Decided on 2026-12-31, see `docs/decisions/ADR-006-sem-residual-variances.md`:

- **A fix for standardized lavaan extracts,** in a commit of its own. `.sem_standardized_stop()` also stops when `a_path` or `b_path` differs from the coefficient with its name. Test: the model with the labels `m_X`, `y_M`, `y_X` and both variances labeled stops with the default method, and the same model without `standardized = TRUE` still gives its value.
- **A stated covariance of 0 between two mediators** gets a short spec of its own.

## For medfit, used if it is ready in time

A record per residual variance would let labeled variances be drawn and end the warning for fixed ones: the position in `@estimates`; free, fixed, or on a bound; whether another equation shares it or a constraint ties it; and whether the extract is standardized. Intervals of models with a labeled variance then change once more, with the same version of probmed; NEWS says so at that time. The author wants it in the same medfit release as `residual_cov`. 0.13.0 uses it if it is on medfit's `dev` in time; the rule by name stays for extracts without it.

## For the manuscript

If it reports default intervals of P_med for strong effects, or recommends the default method for them, they are too narrow. This spec changes nothing in the manuscript's repository.

## Review log

**Rev 5, 2026-12-31.** Rev 4 was reviewed by Codex (astra 6.3, medium) and Neon (xhigh, source text only): both NOT READY. Fable reviewed the two reviews: ready after repairs. The name-only rule was reviewed by Codex (BROKEN) and Neon (keep the design, change the rule).

- **Confirmed and repaired:** a value can match the wrong parameter (rule of rev 4 dropped); the name must agree with `sigma^2`, because `fit_sem()` extracts have no other check; `n_obs` can hide missing outcomes; shared labels and `"fiml"` stop before any draw; the warning for a missing standard error could never appear; the random numbers move with a seed too; the coverage test had no design; the comparison script has more faults; SEM fits stay far below 95% in small samples (Fable; both others missed it).
- **Taken from the review without a run of our own:** no draw when `df` is 2 or less (Neon, derived).
- **Not adopted:** constraint-preserving draws, guards against overflow near 1e154, renaming of shared labels, repair of covariance matrices with missing values, a statistical rule for borderline coverage. They guard edited or extreme extracts, or change no number that matters.

**Rev 4, own check against the merged code, 2026-12-31** (no outside review). The rule for SEM fits holds. Changed: where the rows come from (`data_rows` can be `NULL`), a standard error of 0, the contradiction about labels (decision 3), a sentence in NEWS that would become wrong. Added: a second simulation, and that SEM fits stay about 2 points low. Both repairs of `scripts/compare-builds.R` in acceptance 3 are still needed.

**Rev 2, Codex (same settings): NOT READY,** 4 major and 3 minor findings. The major ones were checked with own simulations or lavaan fits, and all hold.

- **Major:** (1) the check of rev 2 whether an SEM is "plain" let robust and clustered fits through; (2) the warning above .7 missed serious undercoverage at .66; (3) one fixed variance froze both; (4) the fallback for the degrees of freedom could be wrong. Codex proposed to keep SEM fits fixed until medfit records how a model was fitted. **Rev 3 does something simpler:** the standard errors of the variances are already in every SEM extract, of medfit 0.21.3 too, and they answer (1) and (3) without a check of the kind of fit and without a change in medfit. (2): the warning no longer looks at P_med. (4): stricter, and it warns.
- **Minor:** limits with unequal variances are stated; the table of what stays; missing tests, scripts and numbers.

**Rev 1, Codex (astra 6.3, medium): NOT READY.** It confirmed the draw for ordinary regressions, the table, and that no common case gets clearly worse.

- **Major, all repaired:** SEM fits with fixed or constrained variances would have been drawn too; the degrees of freedom need the rows of each equation (repaired, although the effect is small: see "Rows and coefficients"); acceptance test 3 claimed too much, and the comparison script has two faults.
- **Minor, repaired:** the bound on how much the estimate moves held for averages only; wording about the natural indirect effect; details of the simulation; tests and texts that were missing from the list.
