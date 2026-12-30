# SPEC: several mediators with correlated residuals

Status: rev 3. **Approved by the author on 2026-12-30,** with the recommended decisions 1 to 4. Codex reviewed rev 1 and rev 2 (both NOT READY). Rev 3 repairs the findings on rev 2; Codex has not reviewed it. See the review log.

## Problem

With several mediators, probmed treats the mediators' residuals as independent. They often are not: a common cause, or one mediator that affects another, correlates them. Then

- **P_med is wrong,** because its formula leaves the covariance out. In our simulations the bias was up to 0.085.
- **Intervals are mostly too narrow, sometimes too wide,** because the default method draws the `a` paths as if they were independent across mediators.
- **lavaan fits without `M1 ~~ M2` are worse:** their standard errors of the `b` paths assume independent mediators too. In one fit with correlations of .6 to .7 they were 0.069 to 0.076 instead of 0.103 to 0.106. `pmed()` does not warn about this.

0.12.0 warns about the first two. This spec repairs all three.

**A second fault, found in the review of rev 1:** the default method keeps the residual standard deviations fixed over its draws. Its P_med interval is then too narrow when the effect is strong, also with independent residuals. **One mediator has this fault too** (decision 2).

## What stays the same

- **The estimand.** P_med for several mediators sets *all* of them to their treated or their control levels. The two worlds are independent; within a world the mediators are one vector, whose covariance belongs in the formula. The manuscript defines P_med for one mediator only, so nothing there changes.
- **The indirect effect** `sum(a * b)`: its estimate stays, apart from simulation error; its intervals change.
- One mediator, and all numbers of `"mbco"` (decision 1).

**One mediator that affects another.** The formula then includes the path through both, and it is right for the set of mediators together when the models are linear and additive, the mediator models have the treatment and baseline covariates only, the residuals are jointly normal with the same covariance at both treatment levels, and the usual assumptions about confounding hold. It does not give the effect of one path alone.

## Changes

**1. P_med uses the residual covariance** in `"plugin"`, `"parametric_bootstrap"` and `"nonparametric_bootstrap"`:

`P_med = Phi( delta * a'b / sqrt(2 b' Omega b + 2 sigma_y^2) )`, with `Omega_ij = sigma_i * sigma_j * r_ij`.

`sigma` comes from the extract, as today. *(Replaced on 2026-12-30: each model's own residuals with trace divisors, see the end.)* **`r` is the correlation of the residuals when every mediator is regressed on the treatment and all covariates of all mediator models together.** With the same covariates in each model these are the usual residuals. With different ones the usual residuals give a correlation that is too small (.58 for a true .8 with 10 covariates per model and 40 rows); these do not. The nonparametric bootstrap computes `Omega` again in every resample. A resample whose correlation is undefined counts as failed (`"nonfinite"`) for P_med and the indirect effect together, under the 99% rule of today.

**2. The default method draws from this matrix:**

| Block | `lm()` extract, and SEM extract with ordinary standard errors | SEM extract with robust, clustered or bootstrap standard errors |
|---|---|---|
| `a`, standard errors | the extract's | the extract's matrix as it is, |
| `a`, correlations | `r_ij * w_i'w_j / (|w_i| |w_j|)`, where `a_j = w_j' M_j` is least squares | with a warning |
| `b` | `lm()`: the extract's; SEM: that of the refitted outcome model | |
| `a` with `b` | 0 | |

- The matrix in the first column is positive semidefinite. `a` and `b` are uncorrelated because least squares is unbiased for `b` given the mediators.
- **Which SEM extracts:** the refitted models must reproduce the `a` paths, the `b` paths and the residual SDs (`.pmed_parallel_require_reproducible()`). In addition, for SEM extracts, each squared SD must be the residual sum of squares divided by `n`, `n - 1` or `n - p`, within 0.1%; today's check accepts everything between. If not, change 4 applies.
- **Ordinary standard errors:** each `a` standard error equals that of least squares, with `n`, `n - 1` or `n - p`, within 0.01%, and no `a` estimate is correlated with a `b` estimate (below 1e-6). Everything else counts as robust.
- **Why not keep the extract's matrix for ordinary SEM fits:** it is right only when the model estimates `M1 ~~ M2`, and a covariance fixed at 0.0001 cannot be told from an estimated one.
- **Why keep it for robust ones:** clustered standard errors were three times as large as the ordinary ones in our example, and dropping them would make a wrong result out of a right one. The warning says that these standard errors are used as they are, and to put `M1 ~~ M2` in the model: with `estimator = "MLM"` and no `M1 ~~ M2`, the `b` standard errors are wrong.

**3. The default method also draws the residual scales,** after the coefficients:

- *(Replaced for different covariates per model, see the end; `nu` there is not a rank.)* `Omega* = D W D / nu`, with `W ~ Wishart(nu, r)`, `D` the mediator SDs, and `nu` the number of rows minus the rank of the common regression of change 1. When `nu` is less than the number of mediators, `W` is a sum of `nu` products of normal draws; below 3, change 4 applies.
- `sigma_y*^2 = sigma_y^2 * chi^2(n - p) / (n - p)`, with the rows and the rank of the outcome model.

The scales are drawn independently of the coefficients. For the `a` paths this is exact when the mediator models have the same covariates; otherwise, and for the `b` paths, it is an approximation, which the simulations support.

**4. When the correlation or the matrix is not available,** `pmed()` gives the numbers of 0.12.0 and warns, as today. All stops of today stay stops.

| Case | `"plugin"`, default | `"nonparametric_bootstrap"`, `"mbco"` |
|---|---|---|
| `lm()` extract whose refit disagrees | stop, as today | stop, as today |
| no data in the extract | 0.12.0 numbers, warning | stop, as today |
| factor or `poly()` covariate in a mediator model | 0.12.0 numbers, warning | stop, as today |
| factor in the outcome model only | repaired | stop, as today |
| mediator models that use different rows (missing values) | 0.12.0 numbers, warning, if today's checks do not stop it | as today |
| fewer than 3 degrees of freedom for `r` | 0.12.0 numbers, warning | nonparametric: failed resamples, as in change 1 |
| SEM extract that least squares does not reproduce | 0.12.0 numbers, warning | stop, as today |

If the matrix of change 2 is not available, P_med is not repaired either: both or none.

The warning now also says that P_med and the interval can be wrong, and how to avoid it: include the data, enter a factor as 0/1 columns, or, for a SEM, fit the same equations with `lm()`.

**5. Order of the work.** The covariance is computed once, before the method runs, without moving the random numbers. The coefficients are drawn before the scales.

**6. Results.** In `diagnostics$parallel`:

- `residual_covariance`: `"data"`, or `"independent"` for `"mbco"` and in the cases of change 4;
- `draw_matrix` (default method only): `"extract"` (also with robust standard errors), `"extract+correlation"` or `"least_squares"`;
- `estimate_independent_residuals` and `estimate_with_residual_correlation` stay: both plug-in values, not means of draws;
- `se_ratio` and `interval_too_narrow`: `"mbco"` only.

`print()` says "independent residuals assumed" only when that is so. An incomplete bootstrap falls back to the corrected plug-in value. Results saved by earlier versions print as before.

**7. Warnings.** "P_med would be ..." and "the interval is probably too narrow" remain for `"mbco"` only, and now recommend the default method. The help says that `"mbco"` assumes independent residuals also when no warning appears. The part of `.parallel_se_ratio()` for SEM extracts goes.

**8. Texts.** Help of `pmed()` and `PmedResult`; the articles on parallel mediation (derivation, boxed formula, table, limitations), on choosing an interval and on troubleshooting; NEWS; `CLAUDE.md`. NEWS: rerun results with several mediators. **Some intervals get narrower,** for example with negative correlations: that is right, not a fault.

**Also to change:** `.outcome_spread()` in `R/fit-stop.R` sets a tolerance for rounding from the independent formula. With `b` paths that almost cancel and `r` near 1 the true spread is far smaller, so it takes the smaller of the two. Rows are matched by name, because `na.exclude` keeps rows without a residual. The NIE interval follows from the draws (`R/nie.R`) and needs tests only. `test-pmed-parallel.R`, `test-parallel-residual-check.R` and the simulator in `helper-parallel.R` assert the old behavior.

## Evidence

Simulated data, 2,000 data sets per row, 1,000 draws, 95% intervals. Simulation error: 0.5 points near 95%, up to 1.1 for the low values. The simulation has its own code for the formulas; it does not call the package. NIE / P_med coverage of the default method:

| Mediators, rows | r | a, b | Now | Repaired | Width of the repaired NIE interval |
|---|---:|---|---:|---:|---:|
| 2, 100 | .3 | 0, .4 | 93 / 93 | 96 / 96 | 1.11 times |
| 4, 100 | .5 | 0, .4 | 83 / 83 | 95 / 95 | 1.45 |
| 4, 100 | .5 | .5, .4 | 84 / 79 | 95 / 96 | 1.40 |
| 4, 30 | .5 | .5, .4 | 91 / 91 | 95 / 95 | 1.22 |
| 4, 100 | -.2 | .5, .4 | 98 / 93 | 96 / 96 | 0.85 |
| 4, 100 | .5 | .5, 0 | 99 / 99 | 98 / 98 | 0.90 |
| 3, 100 | .5 | .5, 1.5 | 83 / 69 | 95 / 94 | 1.40 |
| 8, 30 | .5 | .4, .3 | 89 / 89 | 96 / 96 | 1.26 |
| 8, 100 | .5 | .4, .3 | 76 / 62 | 95 / 96 | 1.72 |
| 4, 100, own covariate per mediator | .5 | .5, .4 | 86 / 79 | 95 / 95 | 1.38 |
| 4, 30, own covariate per mediator | .5 | .5, .4 | 91 / 90 | 96 / 96 | 1.22 |
| **strong:** 2, 100 | .6 | 2, 3 | 87 / **27** | 94 / 94 | 1.25 |
| **strong:** 4, 100 | .5 | 1, 1 | 80 / **23** | 95 / 94 | 1.51 |
| 4, 100 | 0 | 0, .4 | 96 / 96 | 96 / 96 | 1.00 |
| 4, 100 | 0 | .5, .4 | 96 / 95 | 96 / 95 | 1.00 |
| 4, 30 | 0 | .5, .4 | 96 / 96 | 96 / 96 | 0.99 |

- **With independent residuals the repair costs almost nothing:** the same coverage; P_med intervals are 1% to 4% wider.
- **P_med bias** (mean of the draws) falls from as much as 0.085 to at most 0.009 with 100 rows. With 30 rows it is up to 0.017, also with independent residuals, where today's is 0.021.
- **Nonparametric bootstrap** (separate run, 400 draws): its NIE interval is right today. With the full covariance its P_med coverage rises from 86 to 94 (3 mediators, `b = 1.5`), 88 to 95 (r = -.2) and 90 to 94 (4 mediators, r = .5).
- **SEM fits.** Two mediators, `a = (.8, -.8)`, `b = (.1, .2)`, 100 rows, with approximate standard errors of a lavaan fit without `M1 ~~ M2`. NIE coverage, in a separate run with fixed scales (which do not matter for the NIE):

| r | Now | Repaired, but with the extract's `b` block | Repaired |
|---:|---:|---:|---:|
| .5 | 86 | 87 | 95 |
| .7 | 76 | 78 | 95 |

- **Many different covariates per mediator** (2,000 data sets per row, r and coverage of the repaired method):

| Mediators, rows, covariates each | True r | Usual residuals: r, NIE / P_med | Common regression: r, NIE / P_med |
|---|---:|---:|---:|
| 2, 40, 10 | .8 | .58, 94 / 95 | .79, 95 / 95 |
| 2, 60, 10, strong effect | .8 | .66, 93 / 93 | .80, 94 / 96 |
| 4, 100, 5 | .5 | .47, 95 / 94 | .50, 95 / 95 |
| 4, 60, 5 | 0 | .00, 96 / 96 | .00, 96 / 96 |

- **Real lavaan fits,** one data set with 500 rows. Ordinary, observed-information, `"GLS"` and Wishart fits have the standard errors of least squares to within 0.01%, once the divisor is known; `"MLR"`, `"MLM"` and clustered ones differ by 0.008% to 220% and have `a`-`b` correlations of .02 or more. The two tests together told them apart in all 28 fits.
- **Fixed scales** (change 3), P_med coverage with fixed / drawn scales: 88 / 95 (2 mediators, `a = 2`, `b = 3`), 92 / 94 (4 mediators, `a = b = 1`), 95 / 95 with weak effects.
- **One mediator, the package itself** (0.12.0 in `dev`, 100 rows, 1,000 data sets per row, 1,000 and 500 draws, simulation error up to 1 point), P_med:

| a, b | P_med | Default | Nonparametric | `"mbco"` |
|---|---:|---:|---:|---:|
| .4, .4 | .54 | 94 | 94 | 95 |
| 1, 1 | .69 | 95 | 95 | 96 |
| 1, 3 | .75 | 94 | 94 | 95 |
| 2, 1 | .84 | 91 | 94 | 94 |
| 2, 3 | .91 | 90 | 94 | 95 |

More rows do not help: with 400 rows the last line gave 90 for the default in our own simulation, and 95 with drawn scales.

- The formula for the covariance of the `a` paths agrees with 200,000 simulated data sets with different covariates per model (0.0357 against 0.0355), for a known `Omega`.
- **Not simulated:** repeated samples of real lavaan fits, residuals that are not normal, more than 8 mediators.

## Acceptance

Tests use fixed seeds; a simulated value must be within 4 simulation errors of the formula, and the wrong version named with it must be outside.

1. **P_med** equals a simulation of two independent worlds with correlated mediators, also when one mediator affects another. Wrong version: the independent formula. With `r = 0` and with one mediator the formula gives today's value to 1e-12.
2. **`r`** with a true .8, 10 covariates per model and 40 rows averages .8. Wrong version: the usual residuals.
3. **The matrix for the draws** equals the formula, computed separately, with different covariates per model. Wrong versions: no `a` correlations; no `b` block for a SEM.
4. **The scales:** for fixed `b`, `nu * b'Omega*b / b'Omega b` has the mean, variance and quantiles of chi-square with `nu` degrees of freedom, and the outcome variance likewise. Wrong versions: fixed scales, another divisor.
5. **SEM, same matrix:** an `lm()` extract and lavaan fits without `M1 ~~ M2`, with it fixed at 0, with some covariances and with all.
6. **SEM, own matrix and warning:** `"MLR"`, `"MLM"`, bootstrap and clustered standard errors.
7. **SEM, 0.12.0 numbers and warning:** a covariance fixed at 0.5 with a true .85, an outcome variance fixed inside today's band, equality constraints that do not hold in the data, `"fiml"` with missing values.
8. **Edge cases:** correlations of .999999 and -.999999, `b` paths that cancel, units that differ by 1e6, mediators in another order, a contrast of 0 and a negative one, `nu` below the number of mediators, a resample with an undefined correlation, an incomplete bootstrap, `confint()` at another level. Each has an expected number or an expected warning class.
9. **No other change:** `scripts/compare-builds.R` shows differences only with several mediators and not in the numbers of `"mbco"`; the release plan lists each kind, and any other is a fault. One mediator is compared before its own repair (decision 2).
10. **Coverage once with the built package,** not in the tests: 2,000 different data sets each for rows 2, 3, 5, 13 and 15 of the table, for the row with 2 mediators and 40 rows, and for real lavaan fits without `M1 ~~ M2` (opposite signs, r = .7). Missing intervals count as misses. It fails with a coverage below 93.0, a mean width more than 10% from that of the simulation here, or more than 1% of intervals missing. If the true coverage is 94%, a number fails by chance about 3% of the time.
11. Full test suite with medfit 0.21.3 and the current one, test coverage as `CLAUDE.md` requires, help pages and site built, `R CMD check --as-cran`, and one adversarial review of the code by Codex.

## Decisions for the author

1. **`"mbco"` keeps its model, with independent residuals** (recommended). Its estimate and its interval must come from the same model, so its P_med will differ from that of the other methods, with a warning. The alternatives are to give no interval when the correlation is clear, or to wait for an MBCO with free covariances, which is a new method with a spec of its own.
2. **The same repair of the scales for one mediator comes as a short spec of its own, in the same release** (recommended). It changes the P_med interval of nearly every default result with Gaussian variables, so it needs its own checks, but users then rerun once. The alternative is to leave it for later and list it as a known problem.
3. **0.12.0 is released first, and both repairs become 0.13.0** (recommended). 0.12.0 is finished, and its NEWS would list both faults as known problems. The alternative is one release with everything.
4. **No argument to get the old numbers back** (recommended). The old estimate stays in the diagnostics.

## Not in this spec

- MBCO with free covariances.
- Factor and `poly()` covariates: today they cannot be rebuilt from the extract, which also stops the nonparametric bootstrap and `"mbco"`.
- Residual covariances stored in medfit's extracts. They would solve the case without data. That is work in medfit and needs the author's permission.
- Binary mediators or outcomes with several mediators.

## Review log

**Rev 1, Codex (astra 6.3, medium): NOT READY.** It confirmed the formula for P_med, the covariance of the `a` paths and that the matrices are positive semidefinite.

- **Critical, both confirmed and repaired.** The rule for SEM extracts accepted a covariance fixed at a wrong value (now one matrix for all that least squares reproduces). The fixed scales make P_med intervals too narrow with strong effects (now change 3; rev 1 had tested weak effects only).
- **Major, all accepted:** the assumptions when one mediator affects another; weights on all rows of each model; the whole matrix per kind of extract; the SEM cases; a rounding error and unclear labels in the evidence (all rows rerun with the final method); places in the code that were missing; stops of today in the fallback table; acceptance tests that contradicted each other or could not fail.

**Rev 2, Codex: NOT READY.** The fixes for rev 1 hold in the cases it named. Two new critical findings, both confirmed and repaired in rev 3:

- **Different covariates per mediator** made the estimated correlation too small. The build first took it from a common regression (replaced, see the end), which also settled the degrees of freedom of change 3.
- **Clustered standard errors** would have been replaced by ordinary ones without a warning. Now robust standard errors are recognized and kept.

Major, accepted: SEM variances fixed inside today's band; mixed simulation runs and one rounding error in the tables; a table of fallback cases; the rounding tolerance; acceptance tests with expected values and wrong versions. Not done: mediator models that use different rows get the old numbers and a warning, not a repair.

## Built (2026-12-30)

- **Factors are included,** by the author's decision of 2026-12-30. The spec said that they cannot be rebuilt from the extract. A factor that is a column of the data can be: the refit check of `pmed()` rebuilds its design and compares coefficients, standard errors and residual SDs with the extract. A design that passes is used. A factor made in the formula (`factor(arm)`) and `poly()` cannot be rebuilt and fall under change 4. The nonparametric bootstrap and `"mbco"` still stop for factors.
- **Change 3 needs no Wishart draw.** Each draw has its own `W`, independent of its `b`, so `b'Omega*b` is exactly `b'Omega b` times a chi-square variable over its degrees of freedom (with the same covariates in each model; see the end for the others). Same distribution, no matrix, no lower limit from the number of mediators.
- **Ordinary standard errors** are compared with the residual SD of the fit, not with that of the refit, so a covariance fixed by hand near its estimate counts as ordinary. The rule sorted 840 lavaan fits (7 kinds of standard error, 40 to 400 rows) without a fault. Codex built data in which a robust fit passes for an ordinary one; then the matrix of least squares is used.
- **Coverage with the package** (acceptance 10; 2,000 data sets per row, no interval missing; NIE / P_med): rows 2, 3, 5, 13 and 15 of the table 94.9 / 94.9, 95.3 / 95.8, 95.6 / 95.6, 94.9 / 95.2, 96.9 / 96.9; 2 mediators with 40 rows and 10 covariates each 94.6 / 94.9; lavaan without `M1 ~~ M2`, opposite signs, r = .7: 93.8 / 93.6. All pass.
- **Review of the build by Codex: FAIL, 2 major and 4 minor, all fixed with tests.** Resamples that the common regression fits exactly gave a correlation of rounding noise: a resample now needs 3 more distinct rows than the rank of that regression, or it fails. Models without an intercept were refitted with one: the designs that the refit check confirms now come first. Minor: a predictor that `lm()` left out, extracts without predictor names, a missing `draw_matrix`, and texts.
- **Planted faults:** 11 of 12 caught; the twelfth (designs with factors used without the refit check) has a test since.
- **Coverage of the nonparametric bootstrap with the package** (1,000 data sets per row, 300 draws; NIE / P_med): row 3 95.4 / 95.5, row 4 94.9 / 95.3, row 7 (3 mediators, b = 1.5) 92.5 / 93.2, 2 mediators with 100 rows and 5 covariates each 94.5 / 93.7. Simulation error 0.7 to 0.8 points.
- **Recheck by Codex: FAIL, 1 major and 1 minor, both fixed with tests.** Models without an intercept and with centered variables passed the check of the refitting methods, which then added an intercept; `"nonparametric_bootstrap"` and `"mbco"` now stop for them, as the help says. That fault is older than this work. Minor: a mediator that the covariates of another model predict exactly has no residual correlation. Not reviewed again.

**Change 1 corrected before the merge (2026-12-30): the correlation no longer comes from one regression on all covariates together.** medfit's session found that this is wrong when a covariate affects a mediator whose model leaves it out. That model is still valid for the indirect effect, but the covariate then belongs to its residual, and the common regression takes it out. The error does not go away with more rows. Now `Omega_ij = e_i'e_j / tr(P_i P_j)`, with the residuals and the residual projection of each model (medfit's proposal). With the same covariates everywhere nothing changes. `nu` is the smallest trace; a matrix that is not positive semidefinite gets its negative eigenvalues set to 0. 1,600 data sets per row, NIE / P_med coverage:

| Mediators, rows | Covariates | True covariance | Common regression: covariance, coverage | Traces: covariance, coverage |
|---|---|---:|---:|---:|
| 2, 100 | each model leaves out 2 that matter | .8 | 2.39, 97 / 97 | .80, 95 / 95 |
| 2, 1000 | the same | .8 | 2.40, 98 / 95 | .80, 94 / 94 |
| 2, 100, strong | each leaves out 3 that matter, r = -.6 | -.6 | -1.47, **86 / 59** | -.60, 95 / 95 |
| 3, 1000 | two models leave out the same one | 1.3 | .60, 94 / 93 | 1.30, 95 / 95 |
| 2, 40 | 10 each, none left out | .8 | .79, 94 / 94 | .79, 94 / 94 |
| 2, 24 | 8 each, none left out | .8 | .77, 95 / 95 | .77, 95 / 95 |
| 6, 60 | 6 each, none left out | .5 | .49, 95 / 95 | .50, 95 / 95 |

The matrix had to be corrected in 5% and 19% of the data sets with 40 and 24 rows, never in the others. The reviews of rev 2 and of the build did not find this fault.

**Change 3 corrected as well (2026-12-30), found by Codex in its review of that correction.** With different covariates per model the estimate of `Omega` is not a Wishart matrix, and one chi-square with the smallest trace is too certain when paths of opposite sign cancel most of the variance. The draws now come from the distribution of the estimate itself: new Gaussian errors with the estimated covariance, projected as the residuals were, with the same trace divisors and the same correction to a positive semidefinite matrix (`.draw_mediator_variance()`). With the same covariates everywhere it stays the chi-square of before. Two mediators, 60 rows, 5 covariates each, `a = (.8, .2)`, `b = (1, -1)`, outcome SD .3; coverage of P_med by the 95% interval of the package, 2,000 data sets per row; Codex's numbers for the smallest trace:

| True r | Smallest trace | Now | Now, same covariates |
|---:|---:|---:|---:|
| .80 | 93.5 | 94.7 | 95.0 |
| .90 | **90.8** | 95.7 | 94.8 |
| .95 | **86.5** | 96.6 | 95.1 |

Traces within rounding of a whole number are now rounded, because three degrees of freedom could count as fewer than three.
