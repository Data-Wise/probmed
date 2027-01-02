# SPEC: probmed 0.14.0, correlated mediators: follow the model, say what was assumed

Status: rev 5, **approved by the author for building on 2027-01-01** (build now, add medfit's flag when it lands), 2027-01-01 (medfit's session read rev 1: no conflict with `dcccd603`; its comments are in; an adversarial review of rev 3 found three blockers, and changes 1 to 4 and 7 are rewritten). Decisions: `tasks/GRILL-release-0.14.0-2027-01-01.md`. It adds to
`tasks/SPEC-stated-zero-covariance-sem-2027-01-01.md` (built, in `dev`) and replaces part of its change 5.

## Principle

Whether the mediators covary is the user's design decision. `pmed()` follows the model, says what it assumed, and reports what the data show. "Covary" always means the **residual** covariance: what is left
after each mediator's own predictors. It is not about identification: the joint effect and P_med need no unmeasured confounding of the mediators with the *outcome*, which this covariance cannot show.

## Problem

| # | Today | Effect |
|---|---|---|
| 1 | Where least squares does not reproduce a lavaan fit, `pmed()` takes the residuals as independent even when the model has `M1 ~~ M2`: missing data (FIML), **mediators with different covariates**, constraints, weights, GLS | 95% intervals of P_med held the true value in 71% of simulated data sets with FIML, and in 87.5% with different covariates (100 rows) |
| 2 | The same for standardized lavaan extracts with several mediators | P_med .83 instead of .78 (known problem in NEWS) |
| 3 | Some pairs stated as 0 and others estimated, or a covariance fixed at another number: independent residuals, with a warning. Some pairs stated as 0 and others not mentioned: the 0 is ignored without a message | P_med is not that of the model |
| 4 | A stated 0 that the data contradict is noticed only when P_med moves by more than .01 | with no effect of the treatment and a correlation of .5, 89% coverage with two mediators and 77% with four, mostly without a message |
| 5 | The same warning also appears for true zeros | in 33% of data sets with 50 rows, 46% with 30 |
| 6 | A stated 0 that cannot be checked gives no message | |
| 7 | The default method runs for standardized extracts with several mediators, but its intervals are too narrow even when the correlation is right | 88% coverage, against 97% for the same data unstandardized (300 data sets, 200 rows, a = b = 1, correlation 0). In 0.13.0 with medfit 0.31.0 |

## Change

**1. Which residual correlation P_med uses.** For lavaan and `fit_sem()` fits with medfit's record (`extract@residual_cov$pairs`), all pairs come from **one** source, never from two:

| The model states | `pmed()` uses for all pairs |
|---|---|
| every pair, each as 0 | 0 (built) |
| every pair, not all as 0 (estimated, fixed at a number, some as 0) | the model's values, `correlation` |
| not every pair, and none as 0 or fixed | the correlation in the data (decision 1): the present calculation where least squares reproduces the fit, otherwise `sample_correlation` |
| some pairs as 0 or fixed, others not at all | every method stops and names the missing lines (decision 4) |

- A pair counts as stated when the record says `stated = TRUE`, or `status` is `"fixed"` or `"estimated"`. Where medfit's `reason` says that latent variables add to the covariance, every method stops (found in the code review): the extract's residual SDs leave that part out, and P_med would be wrong.
- **The present calculation stays wherever least squares reproduces the fit** and no pair is stated as 0 or fixed. It gives today's numbers; for estimated pairs they equal the model's.
- If `sample_correlation` is `NA` for a pair (FIML, `conditional.x = TRUE` outside the present calculation), the model's fitted values are used for all pairs, so an unstated pair has lavaan's 0. A warning names the pair and the two lines that state it.
- If a needed `correlation` is `NA`, all pairs are taken as uncorrelated, with today's warning and medfit's `reason`.
- Extracts without a record (two-level, or saved by medfit 0.30.0 or older) and `lm()`/`glm()` fits keep the present calculation.
- `"mbco"` still assumes uncorrelated residuals. `"nonparametric_bootstrap"` still stops where least squares does not reproduce the fit, so it never meets a mixture or a fixed value.
- **Paths fitted under an unstated 0:** with different covariates or constraints, P_med then joins these paths with a correlation from the data. The help says so.

**2. What the default method draws from.** The same correlation as P_med, in every draw.

- Where least squares reproduces the fit, or every pair is a stated 0: unchanged.
- Otherwise: the covariance matrix of the fit, the correlation of change 1 held fixed, the residual SDs held fixed, and the warning `probmed_fixed_residual_sd`, as now.
- If medfit's record of the variance sources is on its `dev` in time, the variances are drawn from it, together with the paths; that gets a section of its own here first. No rule by names is added for it.
- With ordinary maximum-likelihood standard errors and an unstated pair, the matrix of the fit assumes the 0. Only then a warning says that the interval does too.

**3. Notes on a stated 0.** Class `probmed_stated_zero_covariance`, at most one warning per call, for either reason:

- **P_med moves:** by more than .01 when the stated zeros are replaced by the observed correlations, *and* these are beyond chance. Test: $\sum T_{ij} r_{ij}^2$ **over the pairs stated as 0** against $\chi^2$ with their number as degrees of freedom, at 5%. $T_{ij} = \operatorname{tr}(Q_i Q_j)$ comes from the
  mediator models' predictors in the data, and $r_{ij}$ from the residuals of their least-squares fits, so neither needs a fit that least squares reproduces.
- **The interval is probably too narrow:** the rule of `"mbco"` (`se_ratio` above 1.05, `z` above 2.33), where every pair is a stated 0 and least squares reproduces the fit. Only for the default method with ordinary standard errors, and for `"mbco"`. This narrows decision 2 of the grill ("every method"): robust
  standard errors and the nonparametric bootstrap take the covariance from the data. A covariance that makes the interval too *wide* gives no warning.
- **Clustered or weighted data:** the test assumes independent, unweighted rows. With 30 clusters and true zeros it rejected 9% of data sets for an intraclass correlation of .2 and 27% for .5. With robust or clustered standard errors or weights the warning says that the test does not count them, and does not say "beyond chance".

**4. A stated 0 that cannot be checked** gets a short warning (class `probmed_unchecked_zero_covariance`): "The covariance of 0 was used as stated. The data could not confirm it: <reason>." This is for missing values in the mediator models, extracts without data, and mediator models that cannot be rebuilt.

**5. The printed result always has one line** for several mediators, by `diagnostics$parallel$residual_covariance`:

| Value | Line |
|---|---|
| `"stated_zero"` | Mediator residuals: uncorrelated, as stated in the model. |
| `"model"` | Mediator residuals: covariances as in the model (largest \|r\| = .48). |
| `"data"` | Mediator residuals: correlation from the data (largest \|r\| = .48). |
| `"data"`, and a lavaan model left a pair out | the same, then: The model does not state every pair. |
| `"independent"` | Mediator residuals: taken as uncorrelated, then the reason (`"mbco"` assumes it; or it could not be computed). |

The diagnostics have the p-value of the test and the pairs it covers.

**6. Wording.** Warnings state facts: what was assumed, what the data show, what would change. They do not call a stated 0 wrong, tell the user to change what the model states, or present the 0 as an identification assumption. The warning on robust standard errors no longer advises `M1 ~~ M2` when the model states a 0. This changes two articles that say the 0 is
"probably wrong" (`troubleshooting.qmd`, `parallel-mediation.qmd`).

**7. Standardized lavaan extracts with several mediators: every method except `"plugin"` stops** (decision 2), as with one mediator. Now the default method runs with medfit 0.31.0.

- `"plugin"` stays and uses the recorded correlation.
- The message says how to get the same P_med with an interval: extract without `standardized = TRUE`, and give the contrast in units of the treatment, that is, multiply `x_value - x_ref` by the SD of the treatment. Checked with complete data: P_med is the same to 1e-15 with lavaan's SD (divisor n), and differs by .0003 with `sd()` and 200 rows. With sampling weights it needs the weighted SD.
- **Recognition.** medfit's planned flag, when the release that 0.14.0 requires has it. Otherwise two exact signs; a raw extract never stops by accident:
    - a pair with a correlation other than 0: the record keeps `covariance` in the units of the data, so `covariance / (s1 * s2)` equals `correlation` in a raw extract (to 1e-6) and not in a standardized one. Right in all 24 models tried, also with FIML on z-scored columns;
    - no correlation other than 0: the `a` paths and the mediators' residual SDs are five times closer to least squares on the standardized columns than on the columns, and more than 1% away from the latter. The outcome equation is not used: lavaan standardizes `Y` by the SD that the model implies, which a 0 between
      correlated mediators changes. (Changed in the build; the draft asked for exact agreement, which found only 3% to 16%.)
- **Tried with 600 raw and 600 standardized extracts** of models without any covariance, 50 or 100 rows: no raw one stopped. Found: 88% to 100% with FIML, equal paths and complete data; 27% with weights, 50 rows and no effects; 0% to 58% for columns that have an SD of 1 already, where the two scales nearly agree. medfit's planned flag closes the gap.
- One mediator keeps its present rules, labels included. (Changed by the author in the last section: a stop.)

**8. medfit.** `DESCRIPTION` requires the first medfit release with the record, once it is published. Reading stays guarded, because saved extracts can lack it.

**9. Documentation.** Help and articles: residual covariance against sampling variability against confounding, in half a page; P_med changes when a covariate that only predicts the outcome enters the model, so compare it only between analyses with the same covariates;
NEWS gives the setting of its coverage numbers.

## Evidence for the rules

| Rule | Result |
|---|---|
| Recorded correlation, FIML, `M1 ~~ M2`, a = b = 1, correlation .5, SDs fixed (500 data sets, 1,000 draws) | coverage 92.2% with 300 rows and 93.0% with 100 |
| Standardized, `M1 ~~ M2` in the model, the same | 86.4% with 200 rows and 87.0% with 50; 84.6% with a correlation of 0. Drawing paths and variances together gave 91% to 93%; not chosen |
| `M1 ~~ M2`, different covariates, 100 rows (400 data sets) | coverage 93.8%; today 87.5% |
| Change 1 in 24 models with three mediators (equal or different covariates, FIML, z-scored FIML; six sets of statements) | P_med equals that of lavaan's estimates whenever every pair is stated; today's number wherever least squares reproduces the fit and no pair is a stated 0 or fixed |
| Test "beyond chance", 20 settings (two or four mediators, 20 to 300 rows, equal and different covariates) | rejects a true 0 in 3.4% to 5.5%. Finds a correlation of .5 in 96% of data sets with two mediators and 50 rows, .3 in 57%, .2 in 27% |
| Rule "too narrow" (200 data sets per setting) | 100% in three settings with a correlation of .5, at most .5% in two with 0 |

So decision 3 of the grill has a price: with 50 rows, a true correlation of .3 goes unmentioned by the first rule in four of ten data sets. The printed line and the diagnostics still show it.

## Who sees other numbers

Lavaan and `fit_sem()` models with several mediators and

- `M1 ~~ M2` in the model, where least squares does not reproduce the fit: FIML, mediators with different covariates, equality constraints, weights, GLS. In the review's examples P_med moved from .755 to .725, .758 to .727, .749 to .720 and .755 to .725 for the last four;
- the same fits without the line, except FIML: .756 to .726 and .791 to .763 in two examples;
- a mixture of stated zeros and estimated pairs, or a fixed covariance;
- standardized extracts: `"plugin"` changes, the default method stops.

Others keep their numbers, and only messages change.

## Not in this spec

Correlated residuals in `"mbco"`; a covariance between a mediator and the outcome; effects through single mediators; mixtures for `lm()` fits; a note about the units of standardized results, until medfit marks such extracts.

## Acceptance

1. **Every pair stated, not all 0:** P_med equals the value computed from lavaan's own estimates to 1e-8: two to four mediators, estimated, fixed and mixed, equal and different covariates, FIML, constraints, GLS, weights, labels, `M2 ~~ M1`. **Pairs left out:** it equals the value from the residuals of the data, computed apart. Each draw of the default method
   uses the same correlation as P_med. Planted errors that must fail: two sources in one matrix; `correlation` for an unstated 0; `"fixed"` read as 0; the draws with another correlation than the estimate.
2. Every call outside the list of changed models gives today's numbers to the last digit (comparison script, `dev` against the build), warnings compared too.
3. Standardized extracts with two and three mediators stop for every method except `"plugin"` by each of the two signs, and the hidden cases are documented by a test. **No raw extract stops:** z-scored columns, FIML, weights, constraints, paths near 0, 50 rows. The call that the message recommends gives the P_med of `"plugin"` on the standardized extract to
   1e-8 for complete data and every pair stated.
4. Each of the two rules of change 3 gives its warning alone, both together give one, and a covariance that widens the interval gives none. No warning of the second kind with robust standard errors or the nonparametric bootstrap.
5. A model with some stated zeros and a missing line stops for every method and names exactly the missing lines. Each value in the table of change 5 has its line, and no two lines contradict each other. `NA` correlations, no data, a missing record and an extract saved by medfit 0.30.0 run or stop with a message that names the reason.
6. Coverage once with the package, 1,500 data sets: the FIML row at least 90.5%; four mediators, no effect, correlation .5, stated 0: a warning in at least 95% of data sets.
7. Full suite, `R CMD check --as-cran`, one review of the code.

## Decisions for the author

1. **A lavaan model without the line `M1 ~~ M2`: use the correlation from the data and always say so. Decided by the author on 2027-01-01.** medfit keeps lavaan's 0 and warns; this is the one deliberate difference between the packages, and the help names it. Not chosen: follow the fitted 0
   (61% to 83% coverage at a correlation of .5, two mediators, a = b = 1).
2. **Standardized extracts with several mediators: stop, except for `"plugin"`. Decided by the author on 2027-01-01,** against the recommendation to repair the intervals. It replaces the wish of 2026-12-31 to allow such extracts. Not chosen: joint draws (91% to 93% coverage); a warning.
3. **Release together with the stated 0** that is already in `dev`, after medfit's next release (recommended, as decided in the grill).
4. **Some pairs stated as 0 or fixed, others not mentioned** (three or more mediators, for example only `M1 ~~ 0*M2`): **stop, and name the missing lines. Decided by the author on 2027-01-01.** Before, the 0 was ignored without a message. The comparison behind it: 400 data sets per row, 200 rows, three mediators, a = b = .6, coverage of P_med in percent.

   | Truth | Stop, then the two lines added | 0 kept, rest from the data | All from the data | Fitted model as it is |
   |---|---:|---:|---:|---:|
   | all correlations 0 | 96 | 95 | 96 | 96 |
   | the 0 is right, others .5 | 94 | 95 | 94 | 78 |
   | the 0 is not right, all .5 | 84 | 91 | 96 | 69 |
   | the 0 is not right, all .7 | 77 | 87; not a correlation matrix in 42% | 95 | 61 |

5. **Clustered or weighted data:** warn by the same test, with the caveat (change 3). Decided by the author on 2027-01-01. Not chosen: no warning; a cluster-robust test.

## Build (2027-01-01)

- Code: `R/model-covariance.R` (the record, the stop, the source of the correlation, the test, recognition), `.pmed_parallel_residual_check()`, printing. Tests: `test-model-covariances.R`.
- **Differences from the text above.** "Independent" in the existing warnings of `"mbco"` and of a correlation that is not available stays. The new class `probmed_unstated_covariance` is for a pair without a line where the interval or P_med uses lavaan's 0. `"nonparametric_bootstrap"` has a stop of its own where least squares reproduces the paths of a model
  that holds or ties covariances.
- **Comparison with `dev`,** 256 calls: with `dcccd603` the 160 calls outside the list of changed models give identical numbers, and with medfit 0.31.0 all 256 do, warnings included.
- **Coverage with the package,** 1,500 data sets each: FIML with `M1 ~~ M2`, 200 rows, 92.3%; `M1 ~~ M2` and other covariates for each mediator, 100 rows, 92.1%; four mediators, no effect, correlation .5, every 0 stated, 300 rows: 78.8%, and the note appears in every data set.
- **Planted errors:** 18, all caught after two tests were tightened.
- **Code review** (fresh reviewer): four findings, all fixed with a test. `lm()` fits never got the note on a too narrow interval, and their warning spoke of clusters, because medfit labels their standard errors `"n - p"`. A latent variable behind the mediators gave a wrong P_med and a stop with the wrong reason. An estimated covariance that
  differs in the third digit from that of least squares switched methods. Raw fits with fixed residual variances could be taken for standardized ones. Left: of 120 simulated raw fits each, 1 with a path fixed at a number and 2 without intercepts still stop by mistake; medfit's flag (`residual_params$standardized`, planned) ends that.
- **Review of those fixes** (fresh reviewer, after the merge): three faults, fixed with a test each. Standardized extracts of columns that all have the same SD (T scores) ran, because their paths are the same on both scales. The nonparametric bootstrap ran for a held value near the covariance of the data (few rows) and did not keep it. `lm()` fits with `"HC3"` or
  a `vcov_fun` never got the note on a too narrow interval, although their matrix has the 0. A latent variable behind one of several mediators was left; the next section closes it.

## The record of the variances (2027-01-01)

medfit's dev has `residual_params` since `eae12dc0` (its ADR, RC-25 to RC-27): `standardized`, and a table with the position, status and latent part of each residual variance and covariance. Asked for by the author ("Build it"). Without the record, everything stays as above. Tests: `test-residual-params.R`.

- **Standardized or raw:** the mark decides, for one and several mediators. The comparison of numbers remains for extracts without it. A message (`probmed_standardized_units`) says what the contrast counts.
- **Latent variables:** every method stops when one adds to the residual variance of a mediator or the outcome.
- **Variances by position:** labels do not hide them. One that the model fixes, or that constraints hold, stays constant without a warning; on a bound or computed by lavaan it stays constant with one.
- **Several mediators, covariances from the fit:** with `W` the residual covariance matrix and `V` the covariance matrix of its estimates, each draw has `T = b'Wb`, moved by `g'(W* - W)` with `g` the derivative of `T` (`b_i^2`, `2 b_i b_j`), drawn with the paths. The value is
  the chi-square at the same quantile, with `df = 2 T^2 / (g'Vg)`, so `T` stays positive. For normal residuals `df` is the number of rows for every `b`. Held entries do not move, tied ones move together.
- **Correlation from the data** (a pair without a line, least squares does not reproduce the fit): the fit's `V` belongs to a model with a 0 there, so one chi-square with the smallest `df` of the variances.
- **Coverage,** 1,500 data sets, 1,000 draws, strong effects, the same data with and without the record: other covariates for each mediator, 100 rows, 94.5% (93.5%); FIML, 200 rows, 94.3% (92.9%); zeros stated, FIML, 150 rows, 95.1% (94.2%); one mediator with labeled variances, 60 rows, 93.1% (90.9%).
- **Coverage with a pair left out:** three mediators, other covariates, 100 rows, only `M1 ~~ M2` in the model: 90.6%, before 88.7%. The fit's standard errors assume a 0 for the other pairs; `probmed_unstated_covariance` says so, in 97% of these data sets. With every pair stated: 95% of 300 data sets.
- **Review** (fresh reviewer): the calculation held. Fixed: a suggestion to write `M1 ~~ Y`, which is not identified; no warning for a covariance on its bound.
- **Standardized extracts of one mediator stop for every method but `"plugin"`,** also when the model's labels are medfit's names (`m_X`, `y_X`, `y_M`). Before, the default method ran, and its 95% intervals held the true value in 90% of 400 data sets with a strong effect. Decided by the author on 2027-01-01, for extracts with and without the record.
