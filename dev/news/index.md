# Changelog

## probmed (development version)

No changes yet.

## probmed 0.14.0

Several mediators: P_med follows what your model says about the
covariance of the mediators’ residuals, and the output says what was
assumed. **Results of some lavaan and `fit_sem()` models change. Rerun
those with several mediators, with a label on a residual variance, or
standardized.**

**probmed now needs medfit 0.32.0 or later,** which records what a model
says. CRAN has an older medfit.
[`install.packages()`](https://rdrr.io/r/utils/install.packages.html)
from r-universe and `pak::pak("Data-Wise/probmed")` install the right
one; the home page has both commands. Extracts saved by an older medfit
still work, without these records.

- **A covariance that the model estimates is used (`M1 ~~ M2`).**
  Before,
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  took the residuals as independent, with a warning, whenever least
  squares did not reproduce the lavaan fit. That happened with **other
  covariates for each mediator**, missing values (`missing = "fiml"`),
  equality constraints, weights, and `estimator = "GLS"`. In our
  simulations 95% intervals of P_med held the true value in 87.5% of
  data sets with other covariates for each mediator (100 rows), and in
  71% with missing values; now in 94% to 95% of both. Where such a fit
  has no line for a pair, the correlation in the data is used, except
  with missing values.
- **A covariance that the model holds at a value is used too.** With
  `M1 ~~ 0*M2` for every pair, P_med and its intervals use uncorrelated
  residuals, as they already do for
  [`lm()`](https://rdrr.io/r/stats/lm.html) fits with
  `residual_cov = M1 ~~ 0*M2`. A 0 for some pairs beside estimated ones,
  and a fixed value such as `M1 ~~ 0.2*M2`, give the P_med of the fitted
  model. Before, the correlation in the data replaced the 0, or the
  residuals counted as independent.
- **A model that holds some pairs at a value and does not mention others
  now stops** and names the missing lines. Before, the 0 was ignored
  without a message.
- **A latent variable without indicators of its own that a mediator or
  the outcome loads on now stops** (`F =~ 1*M1 + 1*M2`, `F =~ 1*Y`): the
  residual SDs of the extract leave its part out, so P_med was wrong. If
  the latent variable has no other role, leave it out, and for two
  mediators write `M1 ~~ M2` instead. A latent variable that *predicts*
  the mediators and has its own indicators (`M1 ~ X + F`) runs, and
  P_med is then given that variable.
- A lavaan model without any such line gives the same results as before,
  from the correlation in the data, and the output now always says so.
  medfit keeps lavaan’s 0 there, so its interval for the same indirect
  effect can differ; write the line, and both agree.
- **Notes on a 0 that you state,** in one warning of the class
  `probmed_stated_zero_covariance`, also for
  [`lm()`](https://rdrr.io/r/stats/lm.html) fits:
  - P_med would move by more than 0.01, **and** the correlation in the
    data is more than chance explains. Before, small samples gave this
    warning often for a right 0: in 33% of our simulated data sets with
    50 rows.
  - New: the interval is probably too narrow although P_med stays the
    same. Without an effect of the treatment, two mediators and a
    correlation of .5, the 95% interval held P_med in 89% of data sets,
    and in 77% with four mediators, mostly without a message.
  - New class `probmed_unchecked_zero_covariance`, when the data cannot
    confirm the 0.
- **Standardized lavaan extracts with several mediators now stop for
  every method except `"plugin"`.** With medfit 0.31.0 the default
  method ran, but its intervals were too narrow: 88% of them held the
  true P_med, against 97% for the same data unstandardized. **Rerun such
  results:** extract without `standardized = TRUE` and multiply the
  contrast by the standard deviation of the treatment. `"plugin"` now
  uses the correlation of the residuals, which repairs a known problem
  of 0.13.0. medfit’s mark decides what is standardized.
- **Standardized lavaan extracts with one mediator now stop in the
  default method also when the model’s labels are medfit’s names**
  (`m_X`, `y_X`, `y_M`); without these labels they stopped already. The
  intervals were too narrow: 95% intervals held the true value in 90% of
  400 simulated data sets with a strong effect. Extract without
  `standardized = TRUE`, as above.
- **New message for standardized extracts** (class
  `probmed_standardized_units`): `x_ref` and `x_value` count standard
  deviations of the treatment, so the default contrast is not one group
  against the other.
- **The default method draws the residual variances and covariances of
  every lavaan and `fit_sem()` fit** that medfit records them for.
  Intervals of these models change:
  - several mediators where least squares does not reproduce the fit (as
    in the first point, or a stated 0 with missing values). The
    variances stayed fixed before;
  - a variance with a label, such as `M ~~ v*M`, also with one mediator.
    It stayed fixed, with a warning. In our simulation of a strong
    effect with 60 rows, 95% intervals held the true value in 91% of
    data sets, now 93%.
  - A variance that the model fixes stays fixed, now without a warning.
    One on a bound stays fixed with the warning
    `probmed_fixed_residual_sd`, as do all of these in extracts made
    with medfit 0.31.0 or older.
- `diagnostics$parallel$residual_covariance` has the new value
  `"model"`; also new are `zero_pairs`, `zero_test_p` and
  `unstated_pairs`.

### Known problems

- **`"mbco"` with several mediators assumes uncorrelated residuals** and
  warns when that matters.

## probmed 0.13.0

Corrected P_med and intervals for several mediators, and wider default
intervals with one mediator. **The results of the default method change,
and with several mediators those of `"plugin"` and
`"nonparametric_bootstrap"` too. Rerun them.** `"mbco"` limits stay the
same.

- **Several mediators: P_med and the default intervals now use the
  correlation of the mediators’ residuals. Rerun such results.** Before,
  the residuals were treated as independent. In our simulated data P_med
  was then wrong by up to 0.085. With four mediators, 100 rows and a
  correlation of .5, the default 95% interval held the true indirect
  effect in 80% to 84% of data sets, and the true P_med in 23% (strong
  effect) to 83% (no effect). Now it is 94% to 96%. Some intervals
  become narrower, for example with negative correlations; that is
  right. `"mbco"` still assumes independent residuals, so its P_med can
  differ from that of the other methods. It warns when P_med would move
  by more than 0.01 or its interval is probably too narrow.
- **One mediator: the default method now draws the residual variances
  too, so its P_med intervals change. Rerun such results,** above all
  for strong effects or for a small contrast of the treatment. The
  residual SDs were kept fixed, and the intervals were too narrow: with
  100 rows and a true P_med of .91, the 95% interval held it in 91% of
  simulated data sets, and in 84% for a true value of .98; now it is
  about 95%. Without an effect, intervals get 1% to 2% wider. The
  estimate is the mean of the draws and moves a little. This repairs a
  known problem of 0.12.0.
  - Unchanged: the other methods, `evaluator = "simulate"` (it keeps the
    SDs fixed, to repeat the results of 0.8.0), models with a binary
    mediator and a binary outcome, and the natural indirect effect,
    except for a Gaussian mediator with a binary outcome.
  - **lavaan and `fit_sem()` fits improve too, but stay too narrow in
    small samples,** because their variances and standard errors do not
    count the estimated coefficients: with a strong effect, the
    intervals held the true value in 94% of data sets with 100 rows, 89%
    with 40 rows and four covariates, and 82% with 20 rows and three.
    Use [`lm()`](https://rdrr.io/r/stats/lm.html) fits there.
  - New warning of the class `probmed_fixed_residual_sd` when a residual
    SD stays fixed: for a lavaan or `fit_sem()` model that labels a
    residual variance or fixes it (the extract does not tell these
    apart; for a fixed one nothing is wrong), and for
    [`lm()`](https://rdrr.io/r/stats/lm.html) fits when an extract from
    medfit before 0.27.0 does not show the number of rows.
    `diagnostics$residual_sd` says `"drawn"` or `"fixed"` for each
    equation.
- **The default method with several mediators also draws the residual
  variances.** It kept them fixed, which made P_med intervals too narrow
  for strong effects. Results change also when the mediators are not
  correlated: P_med intervals were 1% to 4% wider there in our
  simulations.
- **lavaan fits with several mediators need no `M1 ~~ M2`.** Without it,
  lavaan’s standard errors of the paths from the mediators to the
  outcome are wrong. The default method now uses those of least squares
  when it can reproduce the fit. It keeps robust, clustered and
  bootstrap standard errors, with a new warning (class
  `probmed_parallel_robust_se`) that the model should then include the
  residual covariances. For clustered data the draws of the residual
  variances still assume independent rows.
- **A residual covariance that you state as 0 in medfit is respected.**
  medfit after 0.31.0 takes
  `extract_mediation(..., residual_cov = M1 ~~ 0*M2)`. When every pair
  of mediators has such a 0, P_med and its intervals use independent
  residuals, and the default method draws each residual variance with
  the degrees of freedom of its own model.
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  warns (class `probmed_stated_zero_covariance`) when P_med with the
  observed correlation differs by more than 0.01: with a true
  correlation of .5, the default interval held P_med in only 80% of our
  simulated data sets. This works for
  [`lm()`](https://rdrr.io/r/stats/lm.html) and
  [`glm()`](https://rdrr.io/r/stats/glm.html) fits; a 0 in a lavaan or
  `fit_sem()` model is still replaced by the correlation in the data.
- When the correlation is not available, `"plugin"` and the default
  method give the numbers of before and warn;
  `"nonparametric_bootstrap"` and `"mbco"` stop for most of these
  models, as before. This happens without data in the extract, with
  [`poly()`](https://rdrr.io/r/stats/poly.html) or a factor made in the
  formula, such as `factor(arm)`, in a mediator model (make it a column
  of the data), and for a lavaan fit that least squares does not
  reproduce. The last case also gives this warning for
  `estimator = "GLS"` without `M1 ~~ M2`.
- `"nonparametric_bootstrap"` with several mediators needs the
  correlation in every resample, unless it is stated as 0. With few rows
  and many covariates, some resamples have too few distinct rows for
  that and count as failed, and with more than 1% of them the interval
  is missing. Use the default method there.
- `"nonparametric_bootstrap"` and `"mbco"` with several mediators stop
  for every [`lm()`](https://rdrr.io/r/stats/lm.html) model without an
  intercept, as the help says. With centered variables they ran, with an
  intercept added.
- `diagnostics$parallel` has the new `residual_covariance` (`"data"`,
  `"independent"` or `"stated_zero"`) and, for the default method,
  `draw_matrix`. `se_ratio` and `interval_too_narrow` are there only
  with `"mbco"`.
- **Standardized lavaan extracts with labels gave wrong results.**
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  works with `extract_mediation(standardized = TRUE)` only for
  `method = "plugin"` and stops for the other methods, because medfit up
  to 0.30.0 keeps the raw covariance matrix. Labels could hide such an
  extract: with several mediators, labels on all residual variances were
  enough, and with one mediator the paths also needed the labels `m_X`,
  `y_M` and `y_X` (for a treatment `X` and a mediator `M`). The default
  method then mixed two scales without saying so: in one example P_med
  was 0.987 instead of 0.773, in another the interval was much too wide.
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  now stops for these too. Only a few constructed cases stay hidden,
  such as a model whose paths are all exactly 0. **Rerun such results**
  without `standardized = TRUE`.
- **Two mediator models with different reference arms now stop.** With a
  factor treatment of three or more arms, the coefficient `armB` can
  mean B against A in one mediator model and B against C in another,
  when their contrasts differ.
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  added the two effects: in our example P_med was 0.20 instead of 0.80.
  Results are right when all models have the same contrasts. This needs
  medfit 0.27.0 or later, which records the contrasts.
- **Standardized lavaan extracts from medfit 0.31.0 with one mediator
  and the labels `m_X`, `y_M` and `y_X`** ran with
  `"nonparametric_bootstrap"` and `"model_bootstrap"`, which refit the
  data in their own units, so the interval depended on the units of the
  treatment. They now stop; the default method is right for them. An
  extract also stops when such a label names another parameter, as in
  `M ~ X + m_X*C`; its interval was for the wrong path.
- **medfit 0.31.0** standardizes the covariance matrix of such an
  extract too. With it, the default method also runs for standardized
  extracts with several mediators, but without the correlation of their
  residuals (see Known problems), and `x_ref` and `x_value` then count
  standard deviations of the treatment. It also stops by itself for a
  mediator model of a transformed mediator, such as `log(M)`, and for a
  mediator in another mediator’s model.

### Known problems

- **`"mbco"` with several mediators assumes independent residuals.** It
  warns when that changes P_med by more than 0.01 or makes the interval
  much too narrow. Use the default method then.
- **Standardized lavaan extracts with several mediators:**
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  cannot use the correlation of the residuals there. It assumes that
  they are independent and warns. With a correlation of .68, P_med was
  0.83 instead of 0.78. Standardize the columns before fitting the model
  instead, and extract with `standardized = FALSE`.
- **lavaan and `fit_sem()` fits in small samples:** the default P_med
  intervals stay too narrow for strong effects, as described above.
- **Extracts made by medfit before 0.27.0** do not record contrasts, so
  mediator models with different reference arms are not found there.

## probmed 0.12.0

MBCO intervals for several mediators, and a warning for correlated
mediators. No estimate changes, and with one mediator nothing changes.

- **New limits for `method = "mbco"` with several mediators**
  ([\#248](https://github.com/data-wise/probmed/issues/248)). The old
  search could miss, so an interval could be too narrow although its
  status was `"ok"`, or missing. The new one gives a limit only when it
  finds that no accepted value lies beyond it by more than 1e-4 of the
  interval width; this is proved in exact arithmetic, and rounding is
  allowed for by estimates. Otherwise the interval is missing and the
  result says why. **Rerun such results.** The limits change, in our 78
  simulated data sets by up to 6% of the width; the estimates do not. In
  those data the new search took 0.25 seconds instead of 8. Very small
  samples (10 rows or fewer), and P_med with nine or more mediators, can
  take half a minute and still give no interval.
- **The natural indirect effect now has an MBCO interval with several
  mediators.** Results saved by earlier versions keep the note that
  their limits can be too narrow.
- **New warning: intervals that are too narrow because the mediators’
  residuals are correlated.** P_med for several mediators is computed as
  if their residuals were independent, and so are the intervals of
  `"mbco"` and, for [`lm()`](https://rdrr.io/r/stats/lm.html) fits, of
  the default method. With four mediators, 100 rows and a correlation of
  .5, 95% intervals of the default method and of `"mbco"` for the
  natural indirect effect held the true value in only 81% to 83% of
  simulated data sets, and in most of them without an effect earlier
  versions gave no warning. No number changes; the warning recommends
  `"nonparametric_bootstrap"` for the natural indirect effect, which
  held it in 94% to 95%. It appears for the default method and `"mbco"`,
  when the correlation makes the standard error of the indirect effect
  more than 5% larger and chance is an unlikely reason;
  `diagnostics$parallel` has `se_ratio` and `interval_too_narrow`. For
  an SEM fit with robust, clustered or bootstrap standard errors the
  default method cannot tell, and both are `NA` when
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  recognizes such standard errors. The warning that P_med itself moves
  by more than 0.01 appears with every method, as before.
- `diagnostics$pmed` and `diagnostics$ie` of parallel `"mbco"` results
  no longer have the statuses `"truncated"`, `"profile_failure"` and
  `"root_check_failed"`. A missing interval has the status `"failed"`,
  with a `reason` and a `code`.

### Known problems

A repair of all three is planned for the next version.

- **P_med intervals of the default method, `"parametric_bootstrap"`, are
  too narrow for strong effects,** because it keeps the residual
  standard deviations fixed. With one mediator, 100 rows and a true
  P_med of .84 and .91, its 95% interval held the true value in 91% and
  90% of simulated data sets, and more rows do not help. Up to about .75
  it was 94% to 95%. Use `"nonparametric_bootstrap"` or `"mbco"` for
  strong effects. The interval for the natural indirect effect is not
  affected.
- **Several mediators with correlated residuals: P_med itself is
  wrong,** by up to 0.085 in our simulated data, with every method. With
  a strong effect the P_med interval of the default method then held the
  true value in only 23% to 27% of data sets.
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  warns, with every method, when the correlation changes P_med by more
  than 0.01, and gives the plug-in P_med with the correlation in
  `diagnostics$parallel$estimate_with_residual_correlation`.
- **lavaan fits with several mediators and without `M1 ~~ M2`:** the
  standard errors of the paths from the mediators to the outcome are
  wrong, and so are the default intervals. No warning says so; those
  about correlated residuals can appear, but they do not count this
  error. Include the residual covariances in the model.

## probmed 0.11.1

A patch release. It finds more models for which
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
gave a wrong P_med. All other results stay the same.

- **[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  stops when the covariates contain the product of treatment and
  mediator only together,** such as `H <- X * M + C` in a model that
  also has `C`. Before, P_med was wrong without a message: 0.537 instead
  of 0.601 in our example. This applies to all methods, to the formula
  interface and to extracts, to parallel models and to
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
  ([\#219](https://github.com/data-wise/probmed/issues/219)). **Rerun
  results of models with a covariate that you built from the treatment
  and a mediator,** with `X * M` in the outcome formula instead. The
  check needs at least 10 more distinct rows of data than the model has
  coefficients. Rarely, covariates match the product by chance, when
  some combinations of their values are rare;
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  then stops too.
  [`?"pmed-formula"`](https://data-wise.github.io/probmed/dev/reference/pmed-formula.md)
  lists the products that are still not found.
- **`log(M)` as the mediator’s response:**
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  already stops for such an extract when medfit 0.27.0 or later made it.
  With an earlier medfit, including the one on CRAN, and a mediator
  model that
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  cannot refit, such as one with `poly(C, 2)`, the result can be wrong.
  The warning now says so
  ([\#247](https://github.com/data-wise/probmed/issues/247)).
- **lavaan fits with sampling weights and
  `method = "nonparametric_bootstrap"`:** the warning about the
  unweighted refits now also appears when the weights change the
  residual standard deviations and not the paths
  ([\#219](https://github.com/data-wise/probmed/issues/219)). The
  numbers do not change.
- **Documentation.** The articles say that `evaluator = "simulate"`
  gives results close to those of 0.8.0 and not equal ones, that a
  product of treatment and mediator must not be entered as a covariate,
  and what the warnings above mean.

## probmed 0.11.0

Models with nearly dependent predictors, or with a mean far from 0
compared with its spread, such as a time stamp or a Julian day.

- **The default method now computes most binary models that stopped in
  0.10.1,** and it no longer gives a wrong interval for a binary model
  without covariates whose treatment or mediator has an extreme mean
  (the known problem of 0.10.1), or for a Gaussian model with `X:M`
  whose treatment has one. **Rerun such results.** When the covariance
  matrix of the fit has lost its accuracy, the coefficients are drawn
  from the data’s design instead. Seeded results also change, within
  simulation error, for a few models near the limit of that rule, which
  0.10.1 still computed from the covariance matrix. All other default
  results keep their numbers. With a robust or edited covariance matrix,
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  stops instead of ignoring it, unless the edit is no larger than the
  rounding error of that matrix (about 1e-6 of a variance). A fit
  without an intercept that comes from
  [`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
  cannot be confirmed and stops too, for a few models that 0.10.1 still
  computed (a binary outcome and, in our example, a mediator with a mean
  of 5e6 and SD 1): center the variable or use the formula interface.
- **Rerun other results of binary models with such predictors** if
  `"nonparametric_bootstrap"` or `"model_bootstrap"` gave missing
  limits, if
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  stopped because of separation, or if it did not finish. The check for
  separation could fail, find separation that was not there, miss it, or
  run without end. The new one is faster for large data and says
  `"unchecked"` when it cannot decide; it gave no wrong answer in our
  16,000 test designs, but it can still be wrong in extreme data. It can
  report separation that is not there when the outcomes overlap by only
  about a millionth of a predictor’s range and two predictors agree to
  about 9 digits, or when one value is 1e15 times the others. It can
  miss separation when two predictors agree to 13 digits.
- **Some binary models lose the limits of the two refitting
  bootstraps,** because the new check cannot decide: when one value of a
  predictor is about 1e7 times the others or more, or when the outcomes
  overlap only slightly and two predictors are nearly equal.
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  now says so, with a warning or a stop. Center or remove such
  predictors, or use the default method.
- **New stops,** for all methods:
  - the variables are so nearly dependent, or so far from 0, that the
    coefficients of the fit are not accurate (class
    `probmed_error_inaccurate_fit`). Some right fits stop too, such as
    powers of a calendar year up to the fifth. A model whose variables
    the extract does not store is not checked;
  - a binary model did not converge (class
    `probmed_error_not_converged`). Before, only
    [`glm()`](https://rdrr.io/r/stats/glm.html) warned. Beside a
    continuous mediator this needs medfit 0.29.0 or later: earlier
    versions, including the one on CRAN, record such an outcome model as
    converged.
- When a lavaan fit stops with “‘Sigma’ is not positive definite”, the
  message names the likely cause.
- A binary outcome that the extract does not store, because
  [`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
  got two fitted models and no `data`, stops with that remedy. Before,
  it stopped with “‘x’ must be an array of at least two dimensions”.
- The separation check needs lpSolve 5.6.18 or later.

### Known problems

- **Several mediators with `method = "mbco"`:** the limits can still be
  too narrow or missing when paths are near zero
  ([\#248](https://github.com/data-wise/probmed/issues/248)). In small
  samples (about 10 to 50 rows) with strongly correlated mediators,
  P_med limits can also be too narrow although their status is `"ok"`.
  Compare them with `"parametric_bootstrap"`.

## probmed 0.10.1

A patch release with a fix for the default method,
`"parametric_bootstrap"`. It draws the coefficients in a way that keeps
its accuracy when their standard errors are very different.

- **Results of the default method change slightly for every model,**
  about as much as with another seed. The other methods give the same
  results as before.
- **Rerun default results when**
  - the standard deviations of the variables differ by a factor of about
    10,000 or more, or about 1,000 or more in a model with `X:M`;
  - the treatment, the mediator or a covariate has a mean far from 0
    compared with its spread, such as a time stamp in seconds or, in a
    binary model, a Julian day;
  - covariates are nearly dependent.

  Their interval, estimate and indirect effect could be wrong without a
  warning, in all earlier versions. This includes models with several
  mediators; we saw it there in lavaan fits.
- **New stop:** with a binary mediator or outcome, the default method
  stops when the covariates are too nearly dependent, for example a raw
  Julian day and its square. The fit itself has then lost the needed
  accuracy. Center such covariates before forming squares, or remove a
  covariate that repeats another. Some models whose interval would be
  right also stop, for example with a raw year, its square and its cube.
  A treatment or mediator with a mean far from 0 can cause the same
  stop, although the message names covariates: center it.
- A Gaussian lavaan fit with nearly dependent covariates stops more
  often with “‘Sigma’ is not positive definite”. Remove a covariate that
  repeats another.

### Known problems

- **Binary models without covariates:** a treatment or mediator with an
  extreme mean compared with its spread, such as a time stamp in seconds
  that varies by a few seconds, can still give a wrong interval of the
  default method without a warning. Center it.
- **Several mediators with `method = "mbco"`:** the limits can still be
  too narrow or missing when paths are near zero
  ([\#248](https://github.com/data-wise/probmed/issues/248)). Compare
  them with `"parametric_bootstrap"`.

## probmed 0.10.0

A minor release about the plots of the sensitivity analysis. No function
or argument is removed, and no estimate, interval or other number
changes.

### Sensitivity plots

This concerns the plots of
[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
results.

- **New:
  [`ggplot2::autoplot()`](https://ggplot2.tidyverse.org/reference/autoplot.html)**
  for the trace, contour and range plots. It returns a ggplot that you
  can change. It needs ggplot2 and medfit 0.28.0 or later, which is not
  on CRAN yet: `remotes::install_github("data-wise/medfit@v0.28.0")`,
  then restart R. The Data-Wise r-universe also has it.
- **[`plot()`](https://rdrr.io/r/graphics/plot.default.html) looks
  different with medfit 0.28.0 or later,** which it then uses for the
  drawing: the contour plot has a color scale, whose colors cover the
  range of most values, and no gray lines. With an older medfit the
  drawing keeps its look, but the new titles and legend, the
  crossing-point fix, and a note when the threshold is not reached in
  the grid apply there too.
- **A small figure can now stop.** With medfit 0.28.0 or later,
  [`plot()`](https://rdrr.io/r/graphics/plot.default.html) stops with a
  message when the notes do not fit, for example in a figure less than 3
  inches high or in small panels. Use a taller figure.
- Titles and legends use plain words. For example “P_med if the two
  draws are correlated” replaces “P_med with A5 relaxed (Gaussian
  cross-world coupling)”. The subtitle names the assumption.
- The legend of the trace and range plots is outside the plot when there
  is room. It could hide part of a curve.
- The new contour plot draws the threshold as an exact line, also where
  it is steep.
- The trace plot no longer covers a curve with crossing points when the
  effect is zero.

### Documentation

- The help page of
  [`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
  has a usage section.

### Known problems

- **Several mediators with `method = "mbco"`:** the limits can still be
  too narrow or missing when paths are near zero
  ([\#248](https://github.com/data-wise/probmed/issues/248)). Compare
  them with `"parametric_bootstrap"`.
- **Wrong default results:** `"parametric_bootstrap"`, the default, can
  give a wrong interval, estimate and indirect effect without a warning,
  in this and all earlier versions. Its random draws lose accuracy when
  - the standard deviations of the variables differ by a factor of about
    10,000 or more, or about 1,000 or more in a model with `X:M`. For
    example, a mediator with a standard deviation of 1e6: 13 of 25
    simulated intervals had a limit off by more than 10% of the interval
    width;
  - the treatment, the mediator or a covariate has a mean far from 0
    compared with its spread, such as a time stamp in seconds or, in a
    binary model, a Julian day;
  - covariates are nearly dependent.

  Fixed in 0.10.1. **In this version and earlier ones, rescale and
  center such variables** (for example, income in thousands, days since
  the start of the study), or use `"nonparametric_bootstrap"` or, for
  Gaussian models, `"mbco"`. If covariates are nearly dependent or a
  mean is extreme, remove or center such variables instead: those two
  methods can then stop or return missing limits. This includes models
  with several mediators; we saw it there in lavaan fits. (Corrected
  after the release: the text in 0.10.0 was too narrow and named the
  wrong cause.)

## probmed 0.9.0

A minor release. No function or argument is removed.
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
now computes P_med exactly instead of simulating it, for the plug-in and
the three bootstraps with one mediator
([\#190](https://github.com/data-wise/probmed/issues/190)). **This
changes results.** `evaluator = "simulate"` gives the results of 0.8.0,
apart from the bug fixes below.

### Changed results

This concerns one mediator with `"plugin"`, `"parametric_bootstrap"`
(the default), `"nonparametric_bootstrap"` or `"model_bootstrap"`.
`"mbco"` and models with several mediators keep their numbers.

- **P_med intervals of the parametric and nonparametric bootstraps get
  narrower in large samples, and conclusions can change.** Simulation
  added noise to every draw. At N = 1000 many intervals that included
  0.5 now exclude it, most often with a binary mediator. For example,
  \[.4964, .5155\] became \[.5003, .5124\] in one data set with a binary
  mediator and outcome. The intervals now agree with those of the
  natural indirect effect, which 0.8.0 already computed exactly.
- **With no effect, more intervals exclude 0.5 by chance, as they
  should.** With a binary mediator and N = 1000, the simulated intervals
  of these two bootstraps excluded 0.5 in 0.1% to 0.2% of the data sets
  of our study instead of 5%. The exact ones do so in 4.6% to 4.9%.
- **A simulation study of the exact intervals** is in the article
  “Choosing a confidence interval”. At N = 250 and 1000 their coverage
  is .933 to .959, except for one design in which they are too wide
  (.98). The lowest value is the default method’s, with a Gaussian
  mediator and N = 1000.
- P_med estimates move slightly: the plug-in usually by less than 0.01,
  bootstrap estimates by much less.
- Parametric bootstrap: with the same seed, the indirect effect and the
  natural indirect effect (NIE), with their draws and intervals, are
  identical to 0.8.0.
- Nonparametric and model bootstraps: with the same seed, the indirect
  effect and the NIE also change, within bootstrap error, because the
  simulation used random numbers between the refits. So do the model
  bootstrap’s P_med intervals.
- Code that runs after
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  without its own seed can get other random numbers. A plug-in now draws
  none.
- A Gaussian lavaan model without a direct effect now gives a
  nonparametric bootstrap interval. It stopped with “no valid draws”,
  because the simulation needed a direct effect, which cancels in P_med.

### New features

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  has the argument `evaluator`: `"exact"` (default) or `"simulate"`.
  `"simulate"` stops for `"mbco"` and for several mediators, which
  always computed P_med from a formula.
- `n_sim` matters only with `evaluator = "simulate"`. A call that sets
  `n_sim` without `evaluator` runs the exact calculation and says so.
- [`print()`](https://rdrr.io/r/base/print.html) and
  [`summary()`](https://rdrr.io/r/base/summary.html) say how P_med was
  computed, and `@diagnostics$evaluator` and `@diagnostics$n_sim` record
  it. Results saved by older versions print as before.
- The bootstraps are faster in small samples, the parametric bootstrap
  most. The other two refit the models for every draw, so they gain
  little from 5,000 rows on.

### Bug fixes

- Integer coefficients and treatment levels no longer overflow in
  products such as `a * x_value`.
- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  stops when a binomial family has another inverse link than its name
  says. 0.8.0 gave a wrong NIE for such a model.
- `evaluator = "simulate"` stops before the seed when `n_sim` is too
  large to count the pairs, and names the largest value.
- A fit whose P_med or product of paths is not finite stops with a clear
  message.

## probmed 0.8.0

A minor release:
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
also reports the natural indirect effect, and its results have
[`confint()`](https://rdrr.io/r/stats/confint.html) and
[`as.data.frame()`](https://rdrr.io/r/base/as.data.frame.html) methods.
No function or argument is removed. P_med estimates, intervals and
seeded draws are unchanged from 0.7.6.

### New features

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  now reports the **natural indirect effect** (NIE) on the response
  scale, `E[Y(x, M(x))] - E[Y(x, M(x*))]`, for the treatment contrast
  that P_med uses
  ([\#191](https://github.com/data-wise/probmed/issues/191)). It is a
  risk difference for a binary outcome, and in the outcome’s units for a
  Gaussian one. It works for every model that
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  accepts, averages over the observed covariates, and uses no random
  numbers. `PmedResult` has four new properties: `nie_estimate`,
  `nie_ci_lower`, `nie_ci_upper` and `nie_boot_estimates`.
  `diagnostics$nie` gives the interval’s status and the reason when a
  method that gives intervals reports none.
  - All existing estimates, intervals and seeded draws are unchanged.
  - **Large data take longer** with a Gaussian mediator and a logistic
    outcome model: with 1,000 draws, about 3 seconds instead of 1 for
    5,000 rows, and about 40 seconds instead of 1 for 50,000.
  - For a binary outcome the true values satisfy `NIE = 2 * P_med - 1`.
    The printed ones differ slightly, because P_med is simulated and the
    NIE is not.
  - **Parallel mediators with `method = "mbco"` get no NIE interval**,
    because the limits of that method can be too narrow
    ([\#248](https://github.com/data-wise/probmed/issues/248)). The NIE
    estimate is given. Use a bootstrap for an interval.
  - A simulation study of the intervals is in the article “Choosing a
    confidence interval”: coverage is .939 to .963 at N = 250 and 1000
    when the outcome is not rare. With a 5% outcome or N = 50, some
    methods often give no interval.
- New methods for `PmedResult`
  ([\#195](https://github.com/data-wise/probmed/issues/195)):
  - [`confint()`](https://rdrr.io/r/stats/confint.html) returns the
    intervals of P_med and the NIE. At another `level` it uses the
    bootstrap draws; `"mbco"` results must be rerun with `ci_level`.
  - [`as.data.frame()`](https://rdrr.io/r/base/as.data.frame.html)
    returns one row for P_med and one for the NIE, with the interval,
    level and method.

  Both warn about MBCO limits that were not verified, and about P_med
  limits from `"mbco"` with several mediators
  ([\#248](https://github.com/data-wise/probmed/issues/248)).
  [`confint()`](https://rdrr.io/r/stats/confint.html) also warns, with
  the reason, when a requested interval is not reported.

### Changed output

- [`print()`](https://rdrr.io/r/base/print.html) and
  [`summary()`](https://rdrr.io/r/base/summary.html) show the NIE and
  its unit below P_med. The product of coefficients follows only where
  it can differ from the NIE: a binary mediator or outcome, or a
  contrast other than 1 (and for parallel `"mbco"`, whose old limits
  stay visible).
- For parallel `"mbco"` they now say that the limits can be too narrow
  in small samples with strongly correlated mediators
  ([\#248](https://github.com/data-wise/probmed/issues/248)).
- Results saved by older versions still print, with no NIE.

### Bug fixes

- Treatment levels stored as integers more than 2,147,483,647 apart no
  longer stop `method = "mbco"`, parallel mediators or
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md).

## probmed 0.7.6

A patch release; no public function or argument is added or removed.
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
and
[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
now stop for more models that they would compute wrongly, and for models
fitted with weights or an offset when medfit recorded them. **Rerun
results from the kinds of model named below.** Estimates, and seeded
draws and intervals, are unchanged for models that still run.

### Bug fixes

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  now stops for five kinds of [`lm()`](https://rdrr.io/r/stats/lm.html)
  or [`glm()`](https://rdrr.io/r/stats/glm.html) extract that it does
  not support and for which P_med was usually wrong
  ([\#247](https://github.com/data-wise/probmed/issues/247)). The
  message names the variable and says what to use instead:
  - **A factor covariate that is not coded by level indicators**, such
    as one with sum contrasts, when the mediator or the outcome is
    binary. Use the default contrasts or the formula interface. A
    sum-coded covariate in a Gaussian model still runs, because it
    cancels.
  - **A stored product of the treatment and a mediator inside another
    term of the outcome model**, such as `poly(XM, 2)`, `I(XM^2)` or
    `C:XM` with `XM <- X * M`. For a linear interaction in a Gaussian
    model with one mediator, use `X * M` in the formula interface. The
    formula interface stops for such a term too.
  - **A mediator model for a transformed mediator**, such as
    `log(M) ~ X`, when the extract names `M`. This needs the record that
    medfit 0.27.0 or later makes. Another spelling of `M`, such as
    `I(M)`, or `factor(M)` for a binary mediator, runs when a refit
    confirms the model.
  - **In a parallel model, a factor treatment whose coefficient is not
    the difference between two arms**, such as one with sum contrasts.
    An example gave 0.454 instead of 0.592. Treatment contrasts, arms
    coded -0.5 and 0.5, and other codings that give such a difference
    still run. A model with sum contrasts also stops when `x_ref` and
    `x_value` were set to its codes.
  - **A parallel mediator model without an intercept and with a
    coefficient for every arm**, such as `M1 ~ 0 + arm`. An example gave
    0.811 instead of 0.592.

  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
  stops for the second and the third kind. **Rerun results from such
  models**, also when an earlier medfit made the extract.
- The stop for a product entered as its own covariate
  ([\#219](https://github.com/data-wise/probmed/issues/219)) now also
  works in a parallel model whose treatment is made in the formula, such
  as `factor(X)`, or has contrasts such as (-0.5, 0.5).
- Not detected:
  - two numeric arm indicators (`0 + control + active`);
  - a product plus another covariate (`H <- X * M + C`) inside a term;
  - a product when the extract does not hold its column (pass `data` to
    [`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md));
  - a mediator that was transformed in the data under the same name;
  - a product stored in a column of a matrix covariate;
  - factors coded by a contrast function that is not one of those in the
    stats package, when only its name is stored.
- Not detected without medfit’s record, that is, with a medfit before
  0.27.0:
  - a transformed mediator response in a model that cannot be refitted,
    such as one with a [`poly()`](https://rdrr.io/r/stats/poly.html)
    term;
  - an ordered treatment (`arm.L`);
  - contrasts set in the fit: `lm(contrasts = )`,
    `options(contrasts = )` or `C(arm, contr.sum)`;
  - a coefficient for every arm when the extract holds no data, or when
    the arms are made in the formula, as in
    `0 + ifelse(X == 1, "b", "a")` or `0 + cut(dose, 2)`
    (`0 + factor(X)` is detected);
  - other contrasts of a factor `arm` when the data also hold a numeric
    column with the name of its coefficient, such as `arm1`.
- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  and
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
  now stop for an extract whose models medfit recorded as fitted with
  weights or an offset, and name the model
  ([\#219](https://github.com/data-wise/probmed/issues/219)). medfit
  0.27.0 or later makes this record for
  [`lm()`](https://rdrr.io/r/stats/lm.html) and
  [`glm()`](https://rdrr.io/r/stats/glm.html) models. An extract made by
  an earlier version is checked as before, by a refit. The new stop
  finds three kinds of model that ran:
  - a binary model with constant weights, which only gave a warning
    about the covariance matrix;
  - a weighted or offset model that cannot be refitted from the stored
    data, such as one with a
    [`poly()`](https://rdrr.io/r/stats/poly.html) term, which only gave
    a warning;
  - a model with an `X:M` term whose outcome model has weights or an
    offset too small for the refit to notice.

  **Rerun results from such models**, also when an earlier medfit made
  the extract: fit the models again without weights and without an
  offset.
- Weights that are all 1 (within 1e-8) are accepted, also in a mediator
  model that goes with an `X:M` term, which stopped before. Only an
  offset that is exactly 0 in every row is accepted.
- When an extract cannot be refitted but medfit recorded no offset and
  no weights other than 1, the warning and
  [`print()`](https://rdrr.io/r/base/print.html) say so.
  `@diagnostics$refit_recorded` is `TRUE` in that case.
- lavaan extracts have no such record. Sampling weights in a lavaan
  model are still not detected, except that the nonparametric bootstrap
  warns when its refit has other paths
  ([\#219](https://github.com/data-wise/probmed/issues/219)).

### Known problems

- With parallel mediators, a P_med interval of `method = "mbco"` can be
  **too narrow although its status is `"ok"`**
  ([\#248](https://github.com/data-wise/probmed/issues/248)). The search
  can stop at a local best fit. A review found this mostly in small
  samples (about 10 to 50 rows) with strongly correlated mediators: in
  one case the upper limit was 0.36, while 0.87 also fits the data. It
  found none in 2,066 simulated data sets with at least 20 rows and
  mediator correlations up to 0.8. In such data, compare the interval
  with `method = "nonparametric_bootstrap"`. The interval for the
  indirect effect can be cut short or missing when the paths are small.
  Neither is new in this version.

## probmed 0.7.5

A patch release; no public function or argument is added or removed. It
corrects `method = "mbco"` limits for models with one mediator and adds
two warnings. **Rerun one-mediator `method = "mbco"` results** when the
residual variance of the mediator is close to 1, as in standardized data
with a weak treatment-to-mediator path, when an interval is missing, or
when you report the interval for the indirect effect and both paths are
small. Point estimates, and seeded draws and intervals of the other
methods, are unchanged for models that still run.

### Bug fixes

- A cause of wrong or missing `method = "mbco"` intervals for P_med with
  one mediator is fixed
  ([\#251](https://github.com/data-wise/probmed/issues/251)). When the
  residual variance of the mediator was close to 1, the search for the
  limits hardly moved from its starting point. In a data set with 8 rows
  the lower limit was 0.467 instead of 0.454, marked as verified; in
  standardized data with a weak first path and 5,000 or 20,000 rows the
  interval was sometimes missing. It could also be missing when the
  contrast from `x_ref` to `x_value` was very small compared with the
  spread of the treatment.
- `method = "mbco"` with one mediator now computes the limits of the
  indirect effect directly from the likelihood ratio
  ([\#248](https://github.com/data-wise/probmed/issues/248)). They could
  be cut short, missing or slightly wrong when both paths were small. In
  a data set with paths of 0.001 and 100 rows the interval was
  \[-0.0017, 0.0017\]; it is now \[-0.0195, 0.0198\]. A second
  calculation checks both limits. If the two disagree, no interval is
  given and `result@diagnostics$ie$reason` says why. That part of the
  diagnostics no longer has `scan_spacing` and `root_tolerance`, because
  it no longer scans candidate values.
- `method = "mbco"` with one mediator gives no interval when the
  residuals are only rounding error, as in a perfect fit.
- `method = "mbco"` now stops for a lavaan or
  [`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html)
  model with one mediator that fixes one of the two paths, such as
  `M ~ 0*X`, because it estimates both paths. Before, such a model could
  run when the free estimate was almost equal to the fixed value.
- In parallel models,
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  now warns when it cannot check for correlated mediator residuals
  ([\#247](https://github.com/data-wise/probmed/issues/247)), for
  example with a factor or [`poly()`](https://rdrr.io/r/stats/poly.html)
  covariate, a factor treatment or no stored data. Before, it skipped
  the check without a warning. The estimate assumes independent
  residuals: in one example with a factor covariate P_med was 0.767, and
  0.977 with the correlation counted. The check itself and the estimates
  are unchanged.
- `method = "nonparametric_bootstrap"` now warns when it refits a
  different model than the lavaan or
  [`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html)
  model with one mediator, for example one with sampling weights
  ([\#219](https://github.com/data-wise/probmed/issues/219)) or with
  intercepts or paths fixed at a value
  ([\#243](https://github.com/data-wise/probmed/issues/243)). The
  message gives the a and b paths of both. The results do not change.
  For such a model use `method = "parametric_bootstrap"` with an extract
  made with `standardized = FALSE`. The warning appears when changing
  the two paths alone, at the residual standard deviations of the refit,
  would move P_med by more than 0.01.

### Known problems

- With parallel mediators, the interval calculations of
  `method = "mbco"` are unchanged: P_med limits can be slightly off with
  the status `"ok"` (in one data set with 50 rows a lower limit was off
  by about 0.0015), and the interval for the indirect effect can be cut
  short or missing when the paths are small
  ([\#248](https://github.com/data-wise/probmed/issues/248)).
- In a parallel model without an intercept and with a separate indicator
  for every arm, such as `M1 ~ 0 + arm`, P_med is wrong: the treatment
  coefficient belongs to one group and is not a difference between arms.
  Fit the mediator models with an intercept and a reference arm. This is
  not new in 0.7.5.
- The check for correlated residuals adds an intercept to an
  [`lm()`](https://rdrr.io/r/stats/lm.html) model fitted without one, so
  its correlation can be wrong there. This is not new in 0.7.5.
- The new warning of the nonparametric bootstrap does not find clusters
  or fixed residual variances, or changed paths that would move P_med by
  0.01 or less. `method = "model_bootstrap"` also refits without weights
  or fixed terms and does not give this warning.
- For parallel lavaan and
  [`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html)
  models, the check for correlated residuals refits with free intercepts
  and slopes. It can miss a correlation, or report a wrong one, in a
  model that fixes them or sets them equal. It also ignores sampling
  weights. For [`lm()`](https://rdrr.io/r/stats/lm.html) models it does
  not see an offset that leaves the a paths and the residual standard
  deviations unchanged.
- `method = "nonparametric_bootstrap"` stops with “no valid draws” for a
  lavaan model with one mediator whose outcome equation leaves out the
  treatment.
- The three kinds of
  [`lm()`](https://rdrr.io/r/stats/lm.html)/[`glm()`](https://rdrr.io/r/stats/glm.html)
  extract listed under 0.7.4
  ([\#247](https://github.com/data-wise/probmed/issues/247)) and
  clustered lavaan models are unchanged.

## probmed 0.7.4

A patch release; no function or argument is added or removed. It
corrects results for lavaan and
[`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html)
extracts, and stops when a Gaussian model has no residual standard
deviation, as in an object pooled with missingmed. **Rerun
single-mediator results from 0.7.3 and earlier** that used
`method = "nonparametric_bootstrap"` or `"model_bootstrap"` on a lavaan
or
[`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html)
extract, also if the variables were centered. Results from
[`lm()`](https://rdrr.io/r/stats/lm.html)/[`glm()`](https://rdrr.io/r/stats/glm.html)
extracts that hold their residual standard deviations and from the
formula interface are unchanged.

### Bug fixes

- The nonparametric and model bootstraps now refit lavaan and
  [`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html)
  extracts with an intercept
  ([\#243](https://github.com/data-wise/probmed/issues/243)). These
  extracts carry no intercept coefficient, so both equations were
  refitted through the origin. For variables that were not centered, the
  nonparametric bootstrap gave a wrong estimate and interval, and the
  model bootstrap gave an interval that was too narrow. Centered
  variables gave slightly wrong intervals, mostly in small samples. The
  other methods and parallel mediators were not affected. A model with
  an intercept fixed at 0 is now refitted with a free intercept, which
  is not the fitted model: use `method = "parametric_bootstrap"` for it.
  The extract does not record the constraint, so
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  cannot detect it.
- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  now stops for a lavaan extract made with `standardized = TRUE`, for
  every method except `"plugin"`
  ([\#241](https://github.com/data-wise/probmed/issues/241)). Such an
  extract holds standardized paths with the raw data and covariance
  matrix. The nonparametric bootstrap returned a wrong P_med (the
  unstandardized one if the data were centered), and with parallel
  mediators the default method gave a wrong interval. For an interval,
  standardize the columns before you fit the model and extract with
  `standardized = FALSE`. A standardized extract stops even when the
  columns already had unit variance. Two cases are not found: parallel
  mediators whose residual variances are all labeled or fixed, and a
  model whose paths are labeled `m_X` and `y_M` (for treatment `X` and
  mediator `M`) and whose residual variances are labeled.
- `method = "model_bootstrap"` now stops for a lavaan or
  [`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html)
  extract with covariates and names them
  ([\#242](https://github.com/data-wise/probmed/issues/242)). It
  returned an estimate with a missing interval. Use one of the other
  interval methods.
- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  now stops when a Gaussian mediator or outcome model has no residual
  standard deviation. It used 0 instead. With neither, as in an object
  pooled with missingmed, every simulated P_med was 0 or 1 by the sign
  of the indirect effect: `method = "plugin"` returned exactly 0 or 1,
  and the default method returned the share of positive draws, with an
  interval such as \[1, 1\] or \[0, 1\]. With one missing, P_med was
  wrong too. **Do not use a P_med computed from a pooled object with a
  Gaussian mediator or outcome model.**
  `method = "nonparametric_bootstrap"` still runs for a lavaan or
  [`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html)
  extract that holds its data, because it takes the standard deviations
  from its refits. `"mbco"` already stopped.

### Known problems

- Three kinds of
  [`lm()`](https://rdrr.io/r/stats/lm.html)/[`glm()`](https://rdrr.io/r/stats/glm.html)
  extract give a wrong P_med with only the warning that
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  “could not check this extract”
  ([\#247](https://github.com/data-wise/probmed/issues/247)). This is
  not new in 0.7.4.
  - A binary outcome with a factor covariate that has sum contrasts: use
    the formula interface.
  - A stored product of the treatment and the mediator inside
    [`poly()`](https://rdrr.io/r/stats/poly.html) or a spline: use
    `X * M` in the outcome formula of the formula interface.
  - A mediator model for `log(M)` with a
    [`poly()`](https://rdrr.io/r/stats/poly.html) covariate, when the
    outcome model uses `M`:
    [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
    does not support this model.
- `method = "mbco"` can give a wrong P_med interval, marked as verified,
  or no interval when the residual variance of the mediator (residual
  sum of squares over the number of rows) is within about 0.0001 of 1,
  as in data simulated or scaled to have that variance. The largest
  errors found in a limit were 0.05 with 8 rows, 0.02 with 10 and 0.001
  with
  50. In 263 ordinary simulated data sets the largest error found in a
      lower limit was 0.0001, and with parallel mediators limits were
      off by up to 0.0007. To check a result, multiply the mediator and
      the outcome by constants such as 1.7 and 2.3 and fit again: P_med
      must not change. This is not new in 0.7.4.
- The `method = "mbco"` interval for the indirect effect can be wrong
  when both paths are small
  ([\#248](https://github.com/data-wise/probmed/issues/248)). Most often
  it is cut short or missing, which `result@diagnostics$ie$status` shows
  as `"truncated"` or `"failed"`; in a few data sets one limit was
  slightly wrong with the status `"ok"`. With paths of 0.001 and 100
  rows it was \[-0.0017, 0.0017\] instead of \[-0.0195, 0.0198\]. Use a
  bootstrap interval for the indirect effect. This is not new in 0.7.4.
- `method = "nonparametric_bootstrap"` ignores the sampling weights of a
  single-mediator lavaan or
  [`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html)
  model, so its estimate and interval are those of the unweighted model
  ([\#219](https://github.com/data-wise/probmed/issues/219)).
  `"model_bootstrap"` keeps the weighted estimate, but its interval can
  be too narrow. Use `"parametric_bootstrap"`, for `fit_sem()` with
  `se_type = "sandwich"`. This is not new in 0.7.4.
- For a lavaan model fitted with `cluster =`, every interval method
  except `"parametric_bootstrap"` treats the rows as independent, with
  no message about the clusters, so its interval can be much too narrow.
  This is not new in 0.7.4.

## probmed 0.7.3

A patch release; no function or argument is added or removed. More
extracts that gave a wrong P_med now stop, and some additive models that
stopped now run. Seeded results of the other models are unchanged.

### Bug fixes

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  and
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
  now stop for an extract whose model has the treatment or the mediator
  inside a term such as `X * poly(C, 2)`, `X * factor(G)` or `I(M > 0)`
  ([\#233](https://github.com/data-wise/probmed/issues/233)). `X * C`
  and `I(M^2)` already stopped, but the coefficient names of these terms
  were not recognized. The functions used the main effect alone and
  returned a P_med that is wrong for these models, with at most a
  general warning. The estimate was not affected when the only such
  terms were treatment terms in a Gaussian outcome model, but these stop
  too. The message now says what to do about a listed term. Three cases
  are still not found: a column that you computed yourself, such as
  `XC <- X * C`; a term that names the variable in a string, such as
  `I(get("M")^2)`; and, in an extract without stored data, a term built
  from the factor behind the treatment, such as `I(arm == "B"):C` with
  treatment `armB` (extract with `data =`).
- The same check now stops the formula interface for a factor treatment
  `arm` whose data also hold its dummy column `armB`, when the model has
  a term such as `factor(arm):C` (`arm:C` already stopped). A row in
  which `armB` disagrees with `arm` hides such a term, so check the
  dummy column. With treatment `armB`, two valid kinds of term stop as
  well, because they use the variable behind the treatment:
  `I(arm == "C")` (store that indicator as a column `armC` and use it)
  and `armC * C` (it runs only if `arm` is not in the data).
- An additive model with a factor level that contains the name of the
  treatment or the mediator after a colon, such as `:X` or `1:M`, no
  longer stops as if it had an interaction. Five cases stop because the
  coefficient name has two readings or cannot be read. The first three
  stopped before, except for a few levels with other symbols, such as
  `a-:X`; some of the others are new stops:
  - an extract with such a level and a term that keeps
    [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
    from refitting the model, such as `poly(C, 2)` or `factor(L)`:
    rename the level, or use the formula interface;
  - a factor with such a level that interacts with a term whose columns
    cannot be rebuilt, such as `K * poly(C, 2)`: rename the level;
  - a factor with a level `a` listed before a level `a:X`: rename the
    level;
  - an extract without stored data and a level with the treatment or the
    mediator after a colon, such as `arm 1:X`: rename the level, or
    extract with `data =`;
  - a factor that your own function makes in the formula, with such a
    level, for example `q:X`, `Type: X` or `1:X:2`: store the factor as
    a column of `data`.
- An extract without stored data whose treatment is a numeric column
  named like `dose.L` now stops when the model also has a covariate
  `dose`, because the name reads as a contrast of an ordered factor.
  Extract with `data =`. An ordered treatment `ord` with three or more
  levels stops as well, because its other contrasts, such as `ord.Q`,
  use the treatment. Store the contrasts as numeric columns `ord.L` and
  `ord.Q` and use those.
- The parametric bootstrap now pairs the covariance matrix of an extract
  with its estimates by name. It paired them by position, so an extract
  edited to hold a matrix in another order gave a wrong interval. A
  matrix whose names do not match the estimates stops. Extracts made by
  [`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
  are not affected.
- An extract edited so that its treatment-by-mediator marker names
  another term, such as a covariate, now stops.

## probmed 0.7.2

A patch release; no function or argument is added or removed. It makes
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
stop, instead of returning a wrong or unchecked P_med, for more kinds of
input, and closes a way for text in the data to be run as R code. Seeded
results of the models that still run are unchanged.

### Security

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  and
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
  no longer run text from the data as R code. They rebuild model columns
  from their names, and a name such as `Gyes` holds a factor level. A
  level written as R code could be run for
  [`lm()`](https://rdrr.io/r/stats/lm.html),
  [`glm()`](https://rdrr.io/r/stats/glm.html) and parallel extracts, in
  a parallel model, in an interaction such as `G:C`, or in a term such
  as `factor(G)`. The name of the outcome column in a parallel model
  could be run too. This affects 0.7.1 and matters only for data from a
  source you do not trust. A level found in the stored data is now
  compared and never evaluated. The only text that is evaluated is a
  plain call, such as `log(C)`, `I(C^2)` or `splines::ns(C, 3)`, that
  uses nothing but a fixed list of base, stats and splines functions.
  None of them can change files, options or your variables; the
  random-number functions on it can only draw random numbers. A bare
  extract with another kind of term, such as `poly(C, 2)[, 1]`, `C%%2`
  or a call of your own function, can no longer be rebuilt from its
  name: the methods that need the column stop, and the others warn that
  the extract could not be checked. Add the term to `data` as its own
  column. The formula interface keeps the fitted design and is not
  affected. More interactions can be rebuilt than before, such as `G:C`
  for a factor `G`, so some extracts that could not be checked against a
  refit now are.

### Calls that now stop

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  now checks every extract with a treatment-by-mediator interaction
  before computing, not only a bare `InteractionMediationData` (GitHub
  [\#216](https://github.com/data-wise/probmed/issues/216)). Before, an
  extract that carried the internal `X:M` marker skipped the check, so
  an edited formula result’s `@source_extract`, or a marker and saved
  design copied onto another fit, returned P_med for a model other than
  the one its data reproduce. The strict check of 0.7.0 (every
  coefficient, both residual SDs and both covariance blocks) now runs
  once per call for the formula interface, a bare
  `InteractionMediationData` and a marked `MediationData` alike; a
  non-Gaussian model or a binary mediator also stops there. On a formula
  result’s saved design an outcome model without an intercept is
  accepted, as the formula interface already accepted it. `X:M` results
  now record `@diagnostics$refit_verified`, `refit_reason` and
  `refit_vcov_agrees`. Estimates, intervals, bootstrap draws and
  `ie_estimate` of unedited fits are identical to 0.7.1 under all five
  methods, with and without a seed, for the formula interface (additive
  and `X:M`) and a bare `InteractionMediationData`.

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  now checks a parallel extract under every method (GitHub
  [\#218](https://github.com/data-wise/probmed/issues/218)). Before, the
  plug-in and the parametric bootstrap returned P_med for a parallel
  model fitted with case weights, without a stop or a warning; only the
  nonparametric bootstrap and MBCO stopped. Every coefficient and
  residual SD of an [`lm()`](https://rdrr.io/r/stats/lm.html) or
  [`glm()`](https://rdrr.io/r/stats/glm.html) extract is now compared
  with an unweighted refit of its stored data, as for a single mediator.
  These inputs now stop under the plug-in and the parametric bootstrap
  too: weights, an offset, an edited extract, and models fitted to
  different rows (a value missing in one mediator only; drop the
  incomplete rows before fitting). A parallel extract that cannot be
  checked (lavaan, no stored data, a
  [`poly()`](https://rdrr.io/r/stats/poly.html) term) runs with a
  warning. Results record `@diagnostics$refit_verified` and
  `refit_reason`. An outcome or mediator model with a transformed
  response, such as `lm(log(Y) ~ X + M1 + M2)`, stops as well, because
  the extract stores `Y` and not `log(Y)`; before, only the
  nonparametric bootstrap and MBCO stopped. Add the transformed variable
  to `data` as its own column and use its name. Estimates and intervals
  of other unweighted fits are unchanged.

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  now stops for a parallel extract with a term that carries part of the
  effect outside the `a` and `b` paths: a transformed treatment in a
  mediator model, such as `lm(M1 ~ X + I(X^2))`, a transformed mediator
  in the outcome model, such as `I(M1^2)`, or one mediator as a
  predictor of another. An interaction of a factor or logical treatment
  with a covariate in a mediator model, such as `lm(M1 ~ arm * age)`,
  stops too. Before, the plug-in and the parametric bootstrap, and for
  many of these models every method, returned a wrong P_med, usually
  without a warning (0.542 instead of 0.652 in one example with
  `arm * age`). A transformed treatment in the outcome model still runs,
  because it cancels. A column built by hand, such as `X2 <- X^2`, is
  not found, and neither is `I(d[["X"]]^2)`. For an ordered treatment (a
  coefficient such as `o.L`) with three or more levels, refit with
  `factor(o, ordered = FALSE)`.

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  and
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
  now stop when a covariate of the outcome model equals the product of
  the treatment and a mediator in the data, up to a linear function of
  them (GitHub
  [\#219](https://github.com/data-wise/probmed/issues/219)). Calls that
  returned a value before now stop: with a hand-built column such as
  `XM <- X * M`, the column was held fixed while the mediator varied, so
  P_med was wrong (0.5505 instead of 0.5917 on the data of the issue).
  Rescaled and centered products are found under any name, for the
  formula interface and for [`lm()`](https://rdrr.io/r/stats/lm.html),
  [`glm()`](https://rdrr.io/r/stats/glm.html), lavaan and parallel
  extracts. For a Gaussian outcome and one mediator, use the formula
  interface, `Y ~ X * M + ...` (the mediator and outcome must be
  continuous). When the sample or a treatment group is very small, a
  covariate can match the product by chance, and the call then stops
  too.
  [`` ?`pmed-formula` ``](https://data-wise.github.io/probmed/dev/reference/pmed-formula.md)
  lists the forms that are not found.

- The formula interface of
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  now stops unless the response of `formula` and of `formula_m` is a
  column of `data` (GitHub
  [\#216](https://github.com/data-wise/probmed/issues/216)). With
  `log(Y) ~ X * M + C` the nonparametric bootstrap refitted the raw `Y`
  and returned a wrong interval; an additive model with a transformed
  response already stopped, with a message that pointed to the formula
  interface. `d$Y ~ ...`, `I(Y) ~ ...` and a response taken from the
  calling environment now stop too. Add the variable to `data` and use
  its name (a backticked name such as `` `log y` `` is accepted).

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  now stops when `weights`, `offset` or `subset` is passed to it (GitHub
  [\#228](https://github.com/data-wise/probmed/issues/228)). These are
  arguments of [`lm()`](https://rdrr.io/r/stats/lm.html) and
  [`glm()`](https://rdrr.io/r/stats/glm.html), not of
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md);
  before, the formula interface and the extract methods ignored them
  without a warning, so a call with `weights =` returned the unweighted
  estimate. The error says that weighted P_med is not supported and that
  a subset should be passed as `data`.

### Other fixes

- A lavaan extract with a treatment-by-mediator interaction (`X:M`) now
  stops with a message that says it is not supported and names the
  formula interface (GitHub
  [\#219](https://github.com/data-wise/probmed/issues/219)). Before, it
  listed missing coefficients.

- The checks that
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  and
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
  run on an extract no longer move the random-number stream, and neither
  does `method = "mbco"` on an extract (GitHub
  [\#223](https://github.com/data-wise/probmed/issues/223)). Before, a
  model term that draws random numbers advanced the stream when a check
  rebuilt it, so the checks changed the result of an unseeded call.
  Fitting such a model, and refitting it in a bootstrap, still draws
  random numbers. Seeded results are unchanged; unseeded results change
  only for models with such a term. The refit error also names a
  possible cause that it did not mention: a logical covariate `L`, whose
  coefficient is called `LTRUE`, beside a data column that is itself
  named `LTRUE`.

- [`plot()`](https://rdrr.io/r/graphics/plot.default.html) on a result
  without bootstrap draws now names the bootstrap methods for that kind
  of model, including `"model_bootstrap"` for a single mediator, and
  what they need (GitHub
  [\#195](https://github.com/data-wise/probmed/issues/195)). When
  `"model_bootstrap"` ran and every draw failed, the error says so and
  points to `@diagnostics$failures` and `@diagnostics$n_valid`; before,
  it told the reader to run a bootstrap.

### Known limitation

- For a single mediator, an extract passed to
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  or
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
  with a term such as `X * poly(C, 2)`, `X * factor(G)` or `I(M > 0)`
  can still return a wrong P_med, with at most a general warning (GitHub
  [\#233](https://github.com/data-wise/probmed/issues/233); already in
  0.7.1). The formula interface of
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  stops for these terms, except for a factor treatment `arm` whose data
  also hold its dummy column `armB`. Use models without such terms.

### Documentation

- The website and help pages were reviewed and corrected. The articles
  now say that
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  compares treatment 1 with treatment 0 unless `x_ref` and `x_value` are
  set, state the causal assumptions, and describe which methods work for
  lavaan and standardized extracts.
  [`?extract_mediation`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
  documents its main arguments and has an example.

- [`?pmed_probability_sensitivity`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
  and the sensitivity article now say how `range_class_a` relates to the
  Makarov (1982) bounds, with the full reference (GitHub
  [\#194](https://github.com/data-wise/probmed/issues/194)). For a
  positive mediated effect the lower endpoint equals the Makarov lower
  bound given covariates, which is approached but not attained within
  class A; for a negative effect the same holds for the upper endpoint
  and the Makarov upper bound. The help page and the NEWS entry of 0.6.2
  described the range as the one over all couplings, where the bound is
  attained. The numbers are unchanged.

- A new article, “Using probmed with medfit”, lists the medfit classes
  that
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  accepts and those it does not, compares the formula interface with a
  bare extract, and describes the refit check, the stop for weighted
  fits and the known limits, with a link to the matching medfit article
  for each route. The Integrate menu gains a “medfit documentation” link
  to medfit’s site, and
  [`?extract_mediation`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
  links to medfit’s articles on extraction and on each model type
  (GitHub [\#221](https://github.com/data-wise/probmed/issues/221)).

## probmed 0.7.1

- Patch release of bug fixes in how
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  and
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
  check that an extract describes the model fitted to its stored data
  (GitHub [\#209](https://github.com/data-wise/probmed/issues/209),
  [\#210](https://github.com/data-wise/probmed/issues/210)). No
  function, argument or data set is added or removed. Some inputs that
  0.7.0 accepted now stop, because their P_med described a model other
  than the one their stored data reproduce (details below). Typical
  cases are a bare additive extract fitted with case weights, an
  [`offset()`](https://rdrr.io/r/stats/offset.html) or `subset =`, or
  while a base function such as
  [`log()`](https://rdrr.io/r/base/Log.html) was redefined, and a
  formula result whose saved design was altered. For inputs that pass
  the check, seeded estimates, intervals, bootstrap draws (mean and SD)
  and `ie_estimate` matched those of 0.7.0 exactly under all five
  methods in a check of eleven fits (formula and bare extracts;
  additive, binary-mediator, binary-outcome, `X:M` and parallel models),
  as did
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
  on three of them.
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  does not yet refit-check a marked `X:M` extract, such as a formula
  result’s `@source_extract` (GitHub
  [\#216](https://github.com/data-wise/probmed/issues/216)).

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  now checks a bare additive
  [`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
  against an unweighted refit of its stored data (GitHub
  [\#209](https://github.com/data-wise/probmed/issues/209)). Before, an
  outcome model fitted with `weights =` or an
  [`offset()`](https://rdrr.io/r/stats/offset.html) returned P_med for a
  different model without an error. Each equation is refitted with its
  own family and link on the design that the computing methods rebuild,
  and every coefficient, together with each Gaussian residual standard
  deviation, is compared with the extract. A mismatch stops and points
  to the formula interface. Because medfit stores the full supplied
  data, the check usually also stops a fit with `subset =` and models
  fitted to different rows (the stored data are not the fitted sample),
  and it can stop a factor coded with a custom contrast matrix passed to
  `lm(contrasts = )`. When the check cannot be run (no stored data,
  [`poly()`](https://rdrr.io/r/stats/poly.html) terms, an ambiguous
  coefficient name, a factor with stored non-default contrasts, or an
  extract from lavaan or another non-`stats` source),
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  computes the estimate, warns once and records the reason, which
  [`print()`](https://rdrr.io/r/base/print.html) reports; no warning
  precedes an error. The check detects weights and offsets only when
  they change a compared quantity: constant weights in a binary equation
  change only its covariance, which produces a warning. The results are
  recorded in `@diagnostics$refit_verified`, `refit_reason` and
  `refit_vcov_agrees`. Estimates for extracts that pass the check are
  unchanged.

- The same check addresses GitHub
  [\#210](https://github.com/data-wise/probmed/issues/210). A bare
  single-mediator or `X:M` extract fitted while a base function such as
  [`log()`](https://rdrr.io/r/base/Log.html) was redefined in the
  session now stops under every method when the refit detects the
  changed design, instead of resampling a different model. The check
  compares refitted coefficients and residual standard deviations within
  a tolerance, not the design columns themselves. For parallel
  mediation, the refit check of each path stops the nonparametric
  bootstrap and MBCO. The plug-in and the parametric bootstrap use only
  the stored coefficients and still run; their residual-correlation
  diagnostic is now marked unchecked when the rebuilt mediator models do
  not reproduce the a paths. The stop messages name this cause.

- The refit check now also covers additive formula-interface extracts:
  an extract that carries the design saved by
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  is refitted on that design, so the saved design alone no longer
  verifies it. Under the methods that use the saved design (the
  nonparametric bootstrap, MBCO and the model bootstrap), a saved design
  that lacks a matrix, a row or a column now stops instead of being
  rebuilt from the data. The formula interface stops when a term drops
  rows from either fit (for example, a term that returns `NA`). Additive
  formula results record `@diagnostics$refit_verified`.

- [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
  now uses the same refit check as
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md).
  It no longer rejects a valid formula-interface result fitted while a
  function such as [`log()`](https://rdrr.io/r/base/Log.html) was
  redefined locally, and it now rejects a weighted bare extract with a
  factor covariate, which the old check could not test. Because it
  compares every coefficient, it also rejects an offset that moves only
  an intercept. A bare extract whose terms cannot be rebuilt (an
  unqualified non-base function such as
  [`plogis()`](https://rdrr.io/r/stats/Logistic.html), or an ambiguous
  dummy name) now runs unverified, as it does under
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md).

- A logical covariate (`LTRUE` in the model matrix) is now rebuilt from
  the stored data, so a bare extract of binary models with such a
  covariate no longer stops.

- A bare `InteractionMediationData` with a factor (default contrasts) or
  logical covariate is now checked instead of stopping; it passes when
  the refit agrees.

- The refit check of a bare extract now also compares the `c_prime` slot
  with the stored outcome coefficient of the treatment, because
  `c_prime` enters the plug-in for a binary outcome. The `a_path`,
  `b_path` and `c_prime` slots must equal their stored coefficients
  exactly, as they do in medfit’s extracts, so an edited slot stops. The
  tolerances of the check are now relative to the scale of the data: a
  fit whose outcome is on a scale of 1e-7 is judged as it would be on a
  unit scale, whereas before, weights in such a fit could pass
  unnoticed.

- Documentation: the Troubleshooting article explains the refit check,
  the messages it gives and the `refit_verified`, `refit_reason` and
  `refit_vcov_agrees` diagnostics. The articles on the `mediation`
  package and on comparing workflows no longer call
  [`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
  on a [`mediate()`](https://rdrr.io/pkg/mediation/man/mediate.html)
  object, for which it has no method; they extract from the `lm`/`glm`
  models with `data =`. The lavaan article lists all five methods and
  explains the warning for unchecked extracts, and the comparison table
  states what each route supports. The introduction shows the current
  [`print()`](https://rdrr.io/r/base/print.html) output and points to
  the calibration study.

## probmed 0.7.0

- Minor release:
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  accepts a treatment-by-mediator interaction in the outcome model of a
  Gaussian mediator and outcome, through a new argument
  (`outcome_treatment`) and a newly accepted medfit class
  (`InteractionMediationData`). No function or data set is added or
  removed. For models without the interaction, seeded estimates and
  intervals matched those of 0.6.2 exactly in a check of all five
  methods (formula interface, binary treatment, one covariate, Gaussian
  mediator and outcome, n = 300) and of the parametric bootstrap with a
  binary mediator. The one intended change for such models is that a
  formula term named `(weights)` or `(offset)` now stops (see below).

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  accepts a treatment-by-mediator interaction (`X:M`, `M:X` or
  `Y ~ M * X`) in the outcome model of a Gaussian mediator and outcome,
  under all five methods (`"plugin"`, `"parametric_bootstrap"`,
  `"nonparametric_bootstrap"`, `"mbco"` and `"model_bootstrap"`; GitHub
  [\#192](https://github.com/data-wise/probmed/issues/192)). With
  outcome model `Y = i + c' X + b M + d X M + e` (in the manuscript’s
  notation, `b = theta_2` and `d = theta_3`), fixing treatment at the
  outcome-model treatment level `h` in both potential outcomes gives the
  mediator slope `theta_M(h) = b + d * h`. The new argument
  `outcome_treatment` sets `h` to `x_value` (the default, Definition 1)
  or `x_ref`; `@diagnostics$outcome_treatment` records the rule,
  `@diagnostics$outcome_treatment_level` the value of `h` and
  `@diagnostics$interaction` that the model includes the interaction,
  and [`print()`](https://rdrr.io/r/base/print.html) and
  [`summary()`](https://rdrr.io/r/base/summary.html) report the level.
  `ie_estimate` reports the per-unit product `a * theta_M(h)` (the
  fitted product for the plug-in, MBCO and model-based bootstrap
  methods; the mean of the draw-wise products for the parametric
  bootstrap; and, for the nonparametric bootstrap, the mean of the valid
  products when at least 99% of resamples are valid); multiplying it by
  `x_value - x_ref` gives the natural indirect effect for the contrast.
  For `x_ref = 0` and `x_value = 1`, the estimates specialize to the
  manuscript’s common-variance interaction results with treatment fixed
  at 1 or at 0; a continuous treatment and a general contrast extend
  them. The outcome model has a single residual variance at both
  treatment levels; the manuscript’s arm-specific variance
  `sigma_{Y,x}^2` is not implemented. For `"mbco"`, the interaction
  column is centered at `h`, `(X - h) * M`; the interval inverts profile
  likelihood-ratio tests over candidate values of P_med, the test of
  P_med = 0.5 uses the union null `a = 0` or `theta_M(h) = 0`, and the
  second branch statistic in `@diagnostics$pmed$branch_lr` tests
  `theta_M(h) = 0`; `"model_bootstrap"` recomputes the interaction
  column from each simulated mediator, and `"nonparametric_bootstrap"`
  refits both models to each resample.
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  also accepts a medfit `InteractionMediationData` object. The
  interaction requires Gaussian identity-link models; other terms
  involving the treatment or mediator must be main effects, and weighted
  fits still stop with an error. A bare `InteractionMediationData` must
  pass a consistency check: an unweighted refit of both equations from
  its stored data must reproduce every coefficient, the covariance
  matrix and both residual standard deviations. When the refit differs
  (non-unit weights, an offset, a robust covariance matrix or a model
  without an intercept) or cannot be run (no stored data, a factor
  covariate or [`poly()`](https://rdrr.io/r/stats/poly.html) terms),
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  stops and points to the formula interface, which fits both models
  itself. As a package restriction, when the response columns are
  available, the mediator and the outcome must each be numeric with more
  than two distinct non-missing values (a linear-probability fit of a
  0/1 variable therefore stops), and a residual standard deviation that
  is not finite and positive also stops.
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
  still requires an additive model.

- [`print()`](https://rdrr.io/r/base/print.html) no longer states as
  fact that the MBCO interval covers about 1 - alpha^2 when neither path
  is individually significant; it notes that the interval may be
  conservative there and that the figure comes from additive-model
  simulations at the double null.

- The formula interface of
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  stops when a data column named `(weights)` or `(offset)` appears in a
  formula: [`glm()`](https://rdrr.io/r/stats/glm.html) would use it as
  prior weights or an offset, which the simulation core ignores. A
  Gaussian identity-link family is fitted with the standard
  [`stats::gaussian()`](https://rdrr.io/r/stats/family.html), so a
  modified `initialize` expression cannot add an offset that
  [`glm()`](https://rdrr.io/r/stats/glm.html) does not report. Estimates
  for standard families are unchanged.

- The error that `method = "nonparametric_bootstrap"` and
  `method = "mbco"` raise for a parallel fit that the refit does not
  reproduce now says so when the a and b paths match and only a residual
  SD is outside the accepted band, the pattern of a lavaan
  `estimator = "GLS"` parallel fit (or of weights constant within
  treatment groups). The check itself is unchanged: such fits still
  stop. On the package’s simulated parallel data at n = 200 (100 seeds),
  48 GLS fits stopped, and the plug-in P_med of a GLS extract differed
  from the OLS refit’s by at most 0.0022.

## probmed 0.6.2

- Patch release: documentation and internal fixes, with no function or
  data set added or removed and no change to any estimate or interval.

- Documentation: the 0.5.0 note below no longer says that
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md),
  [`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md)
  and
  [`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)
  are in v0.4.2. They first appear in 0.6.0; v0.4.2 holds the extension
  estimators,
  [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md),
  the parallel-mediation method and `multilevel_designs`. The help page
  of
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
  now states that the `range_class_a` scenario gives the Makarov (1982)
  bounds over all couplings of the two potential outcomes.

- Internal: the package defined `.onLoad()` twice (`R/aaa-imports.R` and
  `R/zzz.R`); R keeps the later definition, so behavior is unchanged,
  and the dead copy is removed. A test now fails if a second `.onLoad()`
  is added.

- Development tooling (not part of the installed package):
  `scripts/parity-manuscript.R` checks probmed against the manuscript’s
  Imagery values, and a new test file covers its pure functions.

## probmed 0.6.1

- Patch release: bug fixes in MBCO and parallel mediation, with no
  function or data set added or removed. Behavior changes to know
  about: (1) `method = "mbco"` now works with factor and transformed
  covariates (0.6.0 stopped, or for a numeric column named like a dummy
  coefficient returned a wrong interval); (2) a weighted fit whose refit
  does not reproduce the extract, and a covariate collinear with another
  to about 1e-7, now stop instead of returning an interval for another
  model; (3) `pmed_sensitivity(evalue = TRUE)` now warns (class
  `probmed_large_risk_ratio`) between a risk ratio of 1000 and 1e6 where
  0.6.0 stopped, and stops above 1e6; (4) parallel mediation fitted with
  lavaan `estimator = "GLS"` can now stop under
  `nonparametric_bootstrap` and `mbco`, because the GLS residual SDs of
  the mediators fall below the band the residual-SD refit check accepts
  (0.6.0 returned intervals for them; whether a fit stops depends on its
  sample residual correlation and the seed, and
  `likelihood = "wishart"`, `mimic = "EQS"`, ML and MLR fits pass).
  Details below.

- Fix: `method = "mbco"` with a factor or a transformed covariate. In
  0.6.0 the single-mediator MBCO took medfit’s coefficient names (`g3B`,
  `poly(z, 2)1`) as variable names when it rebuilt the two design
  matrices. A factor covariate stopped with “object ‘g3B’ not found”,
  [`poly()`](https://rdrr.io/r/stats/poly.html) stopped with a parse
  error, and a numeric data column that happened to be named like a
  dummy coefficient was used in its place: the call returned status “ok”
  with a wrong interval (on the parity covariate design, 0.6030
  \[0.5665, 0.6409\] against the correct 0.6088 \[0.5738, 0.6458\]). The
  designs now come from the fitted model matrices (formula interface)
  or, for a bare extract, from a checked rebuild that stops when it
  cannot tell a data column from a dummy or cannot rebuild a term, and
  each refit must reproduce the extract’s coefficients (relative 1e-6)
  and residual SD (the variance must lie within \[RSS / n, RSS / (n -
  p)\], widened by a relative 1e-3, which covers the lm, ML and n - 1
  conventions). A fit whose weights change the coefficients or the
  residual SD by more than these tolerances, or a design that differs
  from the fitted one, now stops instead of returning an interval for
  another model; weights that change neither pass. Numeric-covariate and
  SEM-sourced results are unchanged, except that a covariate collinear
  with another to within about 1e-7 (relative), which 0.6.0 refit with
  [`lm()`](https://rdrr.io/r/stats/lm.html) and silently dropped, now
  stops with “rebuilt mediator design is rank deficient” (a copy of a
  covariate perturbed by sd 1e-8 or 3e-8: 0.6.0 returned an interval,
  this version stops, 30 of 30 seeds each; at sd 1e-7, 21 to 23 of 30
  depending on the seeds). Parallel MBCO and the other methods were
  checked: parallel MBCO already stops on these terms through its refit
  check, and the bootstrap and model-bootstrap paths already use the
  fitted design.

- Two fixes to parallel MBCO from a Codex adversarial review. The
  continuation threshold for an optimizer start that ran out of
  evaluations is now `min(1e-6 * max(1, |best|), 1e-2)`: the uncapped
  relative form grew with the arbitrary additive constant of the
  log-likelihood and, at a log-likelihood near -1e6, discarded an
  improvement of 0.9 (a likelihood-ratio gain of 1.8) that could reverse
  a rejection. The outward scan now also probes the interior of a
  widened interval when its outer endpoint is not yet positive, so a
  rejection region lying strictly inside it is no longer skipped (roots
  at 11, 13 and 17 steps returned a crossing at 17 instead of 11). The
  extra probes cost evaluations whenever an endpoint lies beyond the
  first 8 steps, which the 95% endpoint of the indirect-effect scan does
  by construction (about 11.8 steps). Measured for both sides: 60
  against 44 evaluations at a crossing of 11.8 steps, 92 against 44 at
  25 steps, and roughly 50 to 60% more over random profiles (the figure
  depends on how they are drawn); on 125 simulated parallel datasets (5
  settings, 25 seeds each) the intervals and statuses were identical to
  the previous scan, with 24 to 40% more constrained fits and 26 to 45%
  more wall time. Crossings within 8 steps are unchanged, and the
  extreme 1e-12-step test grows from 92 to about 700 evaluations. A
  failed fit at an interior probe now blanks the endpoint
  (`profile_failure`) where the old scan, which did not probe that
  interval, could still return a root. A positive island narrower than
  the probe spacing is still not ruled out.

- Documentation corrections after an audit of the simulation failure
  reports. The T22 claim for `model_bootstrap` covers 8, not 7, of the
  10 cells at N \>= 250 (the report’s own table lists 8 PASS, 1 FAIL and
  1 INCONCLUSIVE). The MBCO description no longer says it “never
  undercovers”: no undercoverage failure was detected under the study’s
  decision rule, which is not a uniform guarantee. `model_bootstrap` for
  Gaussian M and Y at N = 1000 is INCONCLUSIVE and leans low (0.9345
  \[0.9228, 0.9449\]); the research record (I4) reports it about 0.011
  below the exact reference at s6/N = 1000, a figure not re-run here. No
  code changed.

- Fixes after a second adversarial review of 0.6.0. The parallel MBCO
  optimizer no longer accepts a converged local optimum when another
  start that ran out of evaluations was already better: it continues
  that start with a larger budget, and reports a failed profile (no
  interval) if it still does not converge, instead of an inflated
  likelihood ratio that could produce a wrongly verified interval. The
  refit check for the nonparametric bootstrap and MBCO now also compares
  the residual SDs, since a changed outcome scale or weights that are
  constant within treatment groups leave the OLS slopes unchanged. The
  residual variance must lie within \[RSS / n, RSS / (n - p)\], widened
  by a relative 1e-3, which covers the lm (n - p), ML (n) and n - 1
  conventions (lavaan `likelihood = "wishart"` and `mimic = "EQS"`
  report n - 1: 0 of 20 seeds stopped at each of n = 10, 20, 60, 200 and
  500), so those fits pass; the single-mediator MBCO refit uses the same
  rule. lavaan `estimator = "GLS"` parallel fits are not covered: the
  parallel model fixes the mediator residual covariance at 0, so it is
  overidentified and the GLS mediator residual variances absorb the
  sample residual correlation (the coefficients still match OLS; only
  the mediator residual SDs differ, the outcome’s is exactly the n - 1
  one). On the package’s simulated parallel data, with independent
  residuals, `nonparametric_bootstrap` and `mbco` stopped on 8 to 10 of
  20 seeds at each of n = 10, 20, 60, 200 and 500, where 0.6.0 (which
  had no residual-SD check) returned intervals for all 20 at n = 200.
  Whether a given GLS fit stops depends on its sample residual
  correlation, so it varies by seed and data set. The
  residual-correlation check refits only the mediator models, tolerates
  rows dropped by `na.omit`, and reports an undefined correlation as not
  checked; it warns only when the full-covariance probability differs
  from the independent one by more than 0.01, and always records both in
  `@diagnostics$parallel`. The widened bracket of the MBCO scan is
  probed at interior points before it is refined; a positive island
  narrower than the probe spacing is still not ruled out. The
  residual-correlation check is still reported as not checked when a
  mediator model has a factor covariate, because the mediator models are
  rebuilt from coefficient names. `pmed_sensitivity(evalue = TRUE)`
  warns above a risk ratio of 1000 and stops above 1e6 (a risk ratio of
  2000 is possible). This relaxes 0.6.0, which stopped above 1000: a
  risk ratio between 1000 and 1e6, which stopped in 0.6.0, now returns a
  result with a classed warning (`probmed_large_risk_ratio`).

## probmed 0.6.0

- Added after the 0.5.0 core-only cut (ADR-003 amendment and ADR-004,
  2026-12-15):
  [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md),
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md),
  [`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md),
  [`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md),
  the parallel-mediation method of
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  and the `multilevel_designs` data, with the articles “Sensitivity
  analysis” and “Parallel mediation”.
  [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md)
  no longer reads a `GaugePmedResult`: pass `indirect` and `total`, or
  any object that exposes them. The catalog lists only the analyses that
  ship. The other extension estimators stay out.
- Parallel inference and the E-value were hardened after an adversarial
  review. The MBCO profile for the parallel method now solves the P_med
  constraint exactly for one path, so it is smooth through the null and
  valid for a small treatment contrast (the old exact-null band made a
  fitted value reject itself, and a near-null fit could be reported as
  verified). The nonparametric bootstrap and MBCO stop when refitting
  unweighted least squares from `extract@data` does not reproduce the
  supplied paths (weights, no intercept, another estimator), and MBCO
  needs the treatment in the outcome model. When the data allow,
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  warns if mediator residuals are correlated, which the closed form
  assumes away, and records the full-covariance probability in
  `@diagnostics$parallel`. `pmed_sensitivity(evalue = TRUE)` now needs
  log risk-ratio components and `scale = "log_rr"`: a mean difference
  has no E-value, because the figure changes with the measurement units.
- Sensitivity tools are easier to use:
  [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md)
  given a `PmedResult` now points to
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md);
  a misspelled argument lists the accepted ones; printed output cites
  “P_med paper A1(ii)” instead of a source file name;
  [`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md)
  prints a compact table (it is still a data frame) and names the valid
  keys when a filter matches nothing. The Dev site build no longer fails
  on the parallel-mediation help topic.
- Parallel mediation: the bootstraps now count valid draws and withhold
  the interval (`converged = FALSE`, plugin point estimate,
  `@diagnostics`) when fewer than 99% of the requested draws are valid,
  as the single-mediator bootstraps do. A resample that loses the
  treated rows no longer shrinks the draw set silently. The joint MBCO
  interval no longer reads a failed constrained fit as a rejection: that
  endpoint, and with it the whole interval, is `NA` with a diagnostic;
  the feasibility floors scale with the data; a start that does not
  converge is no longer accepted; and each endpoint must be a sign
  change near zero, so a jump in the profile is rejected. The parallel
  bootstraps also count any aliased coefficient, covariates included, as
  a failed draw.

## probmed 0.5.0

- **Breaking:** probmed 0.5.0 is core-only. It exports
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md),
  `PmedResult` and the
  [`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
  re-export, and no longer includes the extension estimators and tools
  (`ward_residual()`, `incr_pmed()`, `incr_sensitivity()`,
  `sobol_pmed()`, `wasserstein_pmed()`, `pmedW_dr()`, `pmedW_md()`,
  `rg_flow_contrast()`, `rg_coarse_grain()`, `sinkhorn_div()`,
  `sobol_from_theta()`, `g_hat_eif()`,
  [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md),
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md),
  [`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md),
  [`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)),
  the parallel-mediation method, or the `multilevel_designs` data. The
  GitHub release v0.4.2 still contains the extension estimators,
  [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md),
  the parallel-mediation method and `multilevel_designs` (the data set
  first shipped in v0.4.0); to keep using them, run
  `devtools::install_github("Data-Wise/probmed@v0.4.2")`.
  [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md),
  [`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md)
  and
  [`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)
  are not in v0.4.2 or any earlier release; they first appear in 0.6.0.
  The entries for 0.4.2 and earlier below describe those removed
  functions. Unpublished extensions are developed outside this
  repository (ADR-003).

- Formula fits use their fitted design matrices so unused columns cannot
  mask factor indicators or transformed predictors. Cached designs
  detect analysis data changed by reference. Extracted models reject
  ambiguous columns. Qualify stats transformations in formulas for fits
  you plan to extract. Use the formula interface for custom or locally
  redefined transformations.

- Bootstrap intervals require at least two requested draws.
  Nonparametric and model bootstraps withhold intervals below 99% valid
  draws and check binary fits for separation with lpSolve on a
  column-scaled design.

- The binary recipe specifies a binomial outcome. Help distinguishes the
  path product from response-scale effects and covers all five methods.

- Package help now includes half the probability of a tie in the formula
  for `P_med`. The calculation is unchanged.

- [`print()`](https://rdrr.io/r/base/print.html) and
  [`summary()`](https://rdrr.io/r/base/summary.html) now describe how
  `P_med` counts ties. Estimates are unchanged.

## probmed 0.4.2

GitHub-only bug-fix release. Not on CRAN.

- Package help now includes half the probability of a tie in the formula
  for `P_med`. The calculation is unchanged.

- Require `medfit` 0.21.3 or later and drop the `Remotes` pin to its
  v0.20.0 tag. CRAN `medfit` 0.3.2 fails to install under S7 1.0.0, and
  0.21.3 is the CRAN version verified to install and pass the checks.

- Clarify the fixed-treatment, tie-adjusted comparison in two
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  vignettes and explain the mean-based ratio targeted by
  [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md).

- The website labels the modern estimands (`ward_residual()`,
  `incr_pmed()`, `sobol_pmed()`, `wasserstein_pmed()`,
  `rg_flow_contrast()` and their helpers) as experimental and lists what
  the repository records for each; the
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  core keeps its stable label. The “handles FIML” wording is corrected:
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  stops if the model variables have missing values, even after a FIML
  fit. A new “Where to start” page and a regrouped navbar replace the
  single flat article menu. No estimator, interval or default changes.

- Limit the website and confidence-interval guide’s MBCO coverage
  statement to the reported finite calibration design. The study’s
  absence of an undercoverage failure is not a uniform coverage
  guarantee; `near_double_null` flags only the core of the conservative
  region. No computation or calibration result changes.

- The Gaussian plug-in accepts an extracted latent mediator without an
  observed mediator column; nonparametric refitting still requires
  observed variables.

- `sobol_pmed()`: the Procedure-B interval (`ci_B1`, the default `ci`,
  and `ci_B2`) is now Studentized by `se_B`, the standard error of the
  pivot `Delta_m / sqrt(V_T)` on the `Delta_m` scale, instead of the
  `Delta_m` standard error, which ignored the sampling error of `V_T`.
  Away from the null the old interval’s coverage converged to
  `2 Phi(z rho) - 1` with `rho = se_Dm / se_B` (0.67 at nominal 0.95 in
  a binary-mediator example) rather than to the nominal level. `se_B` is
  reported in the result, is carried through `reps > 1` and the
  bootstrap, and `ci_B1`, `ci_B2` and `Pmed_upper` are capped at 1. The
  boundary test still uses `se_Dm`
  ([\#67](https://github.com/data-wise/probmed/issues/67)).

- `sobol_pmed()`: new message when Procedure B is reported near full
  mediation (`P_med >= 0.9`). At `Delta_d = R = 0` the pivot’s influence
  function vanishes, and the corrected interval under-covers nearby
  (about 0.89 at nominal 0.95 in simulation). At the exact null
  `Delta_m = 0` the corrected interval is conservative
  ([\#67](https://github.com/data-wise/probmed/issues/67)).

- `sobol_pmed()`: clarify that Procedure B uses no pre-test and that its
  coverage can vary near zero mediation.

## probmed 0.4.1 (2026-10-21)

GitHub release (not submitted to CRAN). Bug fix release.

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  now rejects missing values in the model variables before any model is
  fitted. With medfit 0.10.0 and later the extraction keeps only
  complete rows, so the previous check on the extracted data never fired
  and the mediator and outcome models could be fitted to different
  samples.

## probmed 0.4.0 (2026-10-21)

GitHub release (not submitted to CRAN). Highlights since 0.3.0: the
gauge-calibrated (`ward_residual()`), incremental (`incr_pmed()`,
`incr_sensitivity()`), Sobol (`sobol_pmed()`), Wasserstein
(`wasserstein_pmed()`) and rg-flow (`rg_flow_contrast()`) estimators and
[`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md);
the observed-data Wasserstein inference repair; MBCO diagnostics;
`method = "model_bootstrap"`; the `multilevel_designs` dataset; and the
website and README corrections. Known limitation: near an exactly zero
mediation path the binary Wasserstein point estimator has no accepted
solution (see the boundary report in `docs/reports/`); the Fieller
interval is the supported uncertainty statement there.

### Integration review

- Repair Wasserstein `method = "eif"` uncertainty: use observed-row
  influence functions through both fitted regressions and empirical
  covariates, retaining shared-corner covariance. The legacy name does
  not assert nonparametric efficiency. Gaussian-mixture and
  logistic-normal corner laws now use deterministic quadrature and
  maximum-likelihood residual variances; `n_mc` is retained but ignored.
  Point estimates and RNG consumption therefore change. Row bootstrap
  refits the same estimator. Either near-zero Wasserstein component
  triggers a diagnostic fallback, without a boundary-coverage claim.

- Declare the actual R \>= 4.1 source requirement (native pipes),
  independently of the older minimum needed to read the format-2
  datasets.

- Qualify the finite-Monte-Carlo and calibration claims: common random
  numbers reduce noise but do not eliminate parameter-dependent
  simulation error; observed coverage in a finite lattice is not a
  uniform guarantee.

### MBCO: composite-null diagnostic

- `method = "mbco"` now reports `@diagnostics$pmed$branch_lr`, the LR
  statistics for a = 0 and b = 0, and
  `@diagnostics$pmed$near_double_null`, which is `TRUE` when neither
  path is individually significant. In that case
  [`print()`](https://rdrr.io/r/base/print.html) notes that the interval
  is conservative. At the double null the chi-square(1) inversion covers
  about 1 - alpha^2: 0.997 to 0.998 in the calibration, against nominal
  0.95. A 100-point local lattice shows the minimum observed coverage
  was 0.9415, not a uniform guarantee. It stays conservative until one
  path is about 4 SE from zero, so single nulls with a weak other path
  are conservative too.
- No calibrated cutoff ships. Three candidates (pretest switches and a
  smooth blend) fixed the origin but undercovered at nearby alternatives
  (minimum coverage 0.84–0.92).
- Calibration report: the T22 claim is narrowed to the 8 PASS cells at N
  \>= 250. Gaussian M and Y at N = 1000 (boot-1-N1000) is INCONCLUSIVE,
  at 0.9345 \[0.9228, 0.9449\], and is excluded.

### MBCO: nloptr replaces `optim()`

- The constrained profiles behind `method = "mbco"` (P_med, the indirect
  effect, and the parallel-mediator interval) now minimize with nloptr:
  derivative-free BOBYQA, falling back to Subplex. Before, they used
  [`stats::optim()`](https://rdrr.io/r/stats/optim.html) (BFGS /
  Nelder-Mead). The optional nloptr dependency in Suggests is required
  for MBCO.
- Results are unchanged: on 84 single-mediator fits (double null,
  near-null, a = 0, b = 0, interior, negative a, near-boundary; with and
  without a covariate; N = 80 and 400), every interval endpoint for
  P_med and a\*b agrees with the
  [`optim()`](https://rdrr.io/r/stats/optim.html) version within 1e-11,
  with identical statuses. It runs about 1.7x slower (about 3 s per
  interval).
- The constraint itself is still handled exactly, not by a penalty or a
  general nonlinear-constraint solver. The constraint is solved for one
  path coefficient, the other coefficient and the linear nuisance terms
  are profiled in closed form, and only two variance coordinates (log
  scale) are optimized, from three starts per sign basin.

### `model_bootstrap`: Monte Carlo control (common random numbers)

- Every bootstrap draw now evaluates P_med on one shared set of uniforms
  (common random numbers), reducing independent per-draw simulation
  noise. Parameter-dependent finite-`n_sim` error can still affect
  interval width. The calibration positive control (T20) showed that
  independent noise inflated coverage to 0.977 at N = 1000; with CRN,
  coverage was 0.945.
- A shared error would instead shift the whole interval (a hopper pilot
  gave coverage 0.79 for binary M and Y at N = 1000). Each draw is
  therefore re-centered as `P_u(draw) - P_u(fit) + estimate`, with
  `P_u(fit)` evaluated on the same uniforms (a control variate). That
  pilot cell then covered 0.932 \[0.896, 0.959\] over 280 replications.
- The `model_bootstrap` point estimate uses `100 * n_sim` simulated
  pairs (one evaluation), so its Monte Carlo sd is about 0.0005 at the
  default. It changes slightly for a fixed seed; the RNG path of every
  other method is unchanged.
- Prespecified rerun of the 15 bootstrap calibration cells (T22, 2000
  reps each, `docs/reports/CALIBRATION-2026-10-14.md`): 9 PASS, 4 FAIL,
  2 INCONCLUSIVE, up from 2 / 10 / 3. Every large-N overcoverage FAIL
  now passes. The remaining FAILs are small-N or rare-outcome strata
  where intervals are often `bootstrap_incomplete`; reported intervals
  there cover 0.95–0.999. Supported claim: nominal coverage in 8 of the
  10 cells at N \>= 250. It excludes a rare (5%) binary outcome at N =
  250 (FAIL) and Gaussian M and Y at N = 1000 (INCONCLUSIVE, leaning low
  at 0.9345 \[0.9228, 0.9449\]).

### Opt-in model-based bootstrap (`method = "model_bootstrap"`)

- New opt-in method: simulate M \| X, C and then Y \| X, M\*, C from the
  fitted models on the observed rows, refit both equations on the same
  rows (coefficients and residual scales re-estimated jointly), and
  recompute P_med, standardized over the original covariate rows for
  binary models. The estimate is the fitted-model plug-in; the
  percentile interval needs at least 99% valid draws (finite, converged,
  not separated), otherwise both bounds are `NA` with
  `@diagnostics$interval_status = "bootstrap_incomplete"`. Failed draws
  are counted by reason, never recycled. The default method is
  unchanged.
- Known-answer check: on a Gaussian fixture the bootstrap SD is within
  20% of the delta-method SE of the closed-form P_med (coefficients and
  variances). Subsequent calibration results and limitations are
  recorded above.
- Prespecified calibration (2000 reps × 36 cells;
  `docs/reports/CALIBRATION-2026-10-14.md`): 17 PASS, 15 FAIL, 4
  INCONCLUSIVE. MBCO is nominal at single-null and non-null
  configurations and conservative (≈0.997) at and near the double null a
  = b = 0. `model_bootstrap` passes outright only for Gaussian/Gaussian
  at N ≤ 250 and for binary Y (50%) at N = 250. Its large-N overcoverage
  tracks the simulation noise from `n_sim`, and rare binary outcomes
  (5%) at N ≤ 250 mostly return `bootstrap_incomplete`. These are
  restricted claims, not a general 95% guarantee.
- README: the Poisson support claim is removed (the guard rejects it).

### Single-mediator repair, fourth batch: covariate standardization and separation

- Binary mediator and/or outcome **with covariates** is supported again,
  correctly: P_med is standardized over the observed covariate rows
  (each cross-world pair draws one analysis row and uses it in both
  arms). Before the repair, covariates were silently evaluated at 0
  under the nonlinear link. Matches independent g-computation (Bernoulli
  and Gaussian mediators) within Monte Carlo error. Gaussian additive
  models are unchanged: their covariate shifts cancel. Both bootstraps
  standardize over the original rows.
- The nonparametric bootstrap refits on design matrices rebuilt from the
  stored data, which fixes refits with factor covariates (medfit stores
  dummy-column names such as `Fb`, which a rebuilt formula could not
  evaluate).
- Separation: a deterministic linear-programming check (Konis 2007;
  needs the suggested package `lpSolve`) runs on every binary equation.
  A separated original fit stops with an informative error; the status
  is recorded in `@diagnostics$separation` (`"unchecked"` without
  `lpSolve`). The nonparametric bootstrap records
  `@diagnostics$separated_draws` without changing its legacy estimate
  policy.

### Single-mediator repair, third batch: support guards and controls

- Unsupported models now fail early with an informative error, before
  any random draw: families other than gaussian(identity),
  binomial(logit) and binomial(probit) (e.g. Poisson, which was
  simulated as Bernoulli or crashed with NAs); interactions and
  transformed treatment/mediator terms (`X:M`, `I(M^2)`);
  [`offset()`](https://rdrr.io/r/stats/offset.html); rank-deficient
  designs; missing values in model variables (the nonparametric
  bootstrap would have resampled dropped rows); non-numeric
  treatment/mediator; binomial responses not coded 0/1.
- Binary mediator or outcome **with covariates** was rejected in this
  batch (the core evaluated covariates at 0); the fourth batch replaces
  the rejection with standardization.
- `n_sim` is now an explicit, validated argument of
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  and reaches the core on the plug-in and both bootstrap paths (the
  bootstraps ignored it). `n_boot`, `ci_level`, `seed`, `x_ref` and
  `x_value` are validated too. Parallel P_med is closed form and does
  not use `n_sim`.
- Covariance validation: medfit’s joint `vcov` is block diagonal, exact
  for the factorized sequential likelihood; an independent stacked
  sandwich confirms the cross block vanishes under correct specification
  and detects it under misspecification
  (`docs/reports/COVARIANCE-VALIDATION-2026-10-14.md`).

### Single-mediator repair, second batch

- Signed P_med profiles explore both compatible coefficient signs using
  positive variance coordinates and an analytic conditional b-profile.
  Both profile methods check optimizer convergence and reconstructed
  likelihoods.
- MBCO point estimates now use ML SSE/n residual variances, matching the
  free likelihood. Earlier point estimates used residual-df variances.
- Single-mediator interval inversion reports root, truncation,
  disconnected set, and failure diagnostics in `PmedResult@diagnostics`.
  Failed profiles no longer become fabricated rejection statistics. Only
  verified P_med roots set `converged = TRUE`.
- A full bounded-domain scan detects sampled re-entry; narrow components
  below its resolution can remain undetected. Parallel mediation retains
  its legacy inversion path. No coverage claim follows from these
  repairs.
- Near the null, each sign basin of the P_med profile has an a ~ 0 and a
  b ~ 0 branch; the profile now starts from both. Without the b ~ 0
  start, 1-2.5% of weak-effect intervals came back missing (root
  verification refused a spurious profile jump). After the fix, 0 of
  3,200 simulated P_med intervals failed (`inst/sim/mbco_na_rate.R`).
- Standardization, support/separation guards, broader bootstrap
  uncertainty, calibration, and external code review remain pending.

### Single-mediator repair, first batch

- Explicit `seed` now reaches the plug-in estimator, matching the
  bootstrap reset-and-advance RNG convention.
- Both Gaussian MBCO exact-null likelihoods maximize over `{a = 0}` and
  `{b = 0}`. Near-zero non-null targets no longer use an exact-null
  shortcut.
- Regression fixtures check both preferable null branches with
  covariates. These fixes do not establish coverage calibration.
  Subsequent work is recorded in the second-batch entry above.

### `weak_id` no longer warns; bootstrap arm and gates re-measured with correct weights

- Re-measured after the weight fix below (`inst/sim/boot_gates_check.R`,
  `inst/sim/boot_gates_calibrate.R`,
  `inst/sim/results/boot_gates_postfix.csv`;
  `docs/specs/FINDINGS-2026-08-22-postfix-bootstrap-gates.md`; 4 cells ×
  200 datasets × B = 200 against exact truth):
  - **Bootstrap (percentile) arm:** coverage 0.905 / 0.930 / 0.920 in
    the continuous / binary / intermediate cells (Wald 0.935 / 0.970 /
    0.910) at the same width as Wald; bootstrap SD unstable for binary
    `Y` (CV 2.2). No longer “~1.00”; never better than the default. Kept
    as an option.
  - **A2 `weak_id` cannot be calibrated to coverage:** at every
    threshold from 1.2 to 3, flagged draws cover as well as unflagged
    (0.94–0.95 vs 0.94–0.97). The width ratio tracks bootstrap
    instability, which `oe_regular` already flags; beyond A1 it catches
    2 of 98 near-null draws. `ward_residual()` **no longer issues a
    warning** on `weak_id`; the field, ratio and threshold (still 3) are
    kept and [`print()`](https://rdrr.io/r/base/print.html) reports the
    ratio as a “bootstrap/Wald width discrepancy”. Docs rewritten
    (`weak_id`, `weak_id_ratio_threshold`, `se_method`, vignette).
  - **A1 `oe_regular` stands:** flagged near-null draws over-cover (0.99
    at a median Wald width 8.7× \|W\|); near-null draws that pass it
    cover 0.90 — the local-to-zero regime no sample gate separates; use
    the Fieller set.

### Bug fix: corner-EIF inverse-probability weights were one constant per fold

- `.corner_fit()` — the cross-fit corner influence engine behind
  `ward_residual()`, `incr_pmed()` and `sobol_pmed()` — built its
  weights as `pa <- function(z) ifelse(z == 1, p1, 1 - p1)`.
  [`ifelse()`](https://rdrr.io/r/base/ifelse.html) returns a result
  shaped like its **test**, and `z` is a scalar, so `pa(a)` was `p1[1]`:
  the propensity of the **first test row** of the fold, applied to every
  row. The mediator-density proxy `qa()` had the same defect. Shipped in
  `10b41aa` (PR [\#8](https://github.com/data-wise/probmed/issues/8)),
  copied into `pmedW_dr()` (`R/wasserstein-pmed.R`) and into the HPC
  standalone `inst/sim/gauge_coverage_standalone.R`; all three fixed.
  Point estimates were not visibly biased (the EIF is triply robust and
  the outcome / projection models were correctly specified) but the
  influence function was not the efficient one and its variance depended
  on which row happened to land first in each fold.

- **What the fix changes, measured** (`inst/sim/se_shipped_check.R`,
  exact truth, 250 datasets per cell, n = 800; numbers are median
  se/empSD, CV of the se across datasets, Wald coverage):

  | cell | `reps = 1` | `reps = 10` | oracle |
  |----|----|----|----|
  | continuous, strong ID | 0.89 / 0.23 / **0.936** | 0.91 / 0.22 / **0.936** | 0.87–0.90 / 0.18 / 0.940 |
  | binary, strong ID | 0.99 / 0.33 / **0.972** | 0.97 / 0.32 / **0.968** | 0.95 / 0.31 / 0.972 |
  | intermediate (s = 0.5, τ = 0.4) | 0.95 / 0.29 / 0.912 | — | 0.90 / 0.25 / 0.964 |
  | near-null (s = 0.2) | non-regular (CV 3.4) | — | non-regular (CV 8.8) |

  The single-partition estimator’s empSD is now 0.063 vs oracle 0.056
  (continuous) and 0.121 vs 0.122 (binary) — before the fix it was 0.121
  and 0.175. The default analytic Wald interval is calibrated in the
  regular cells; `reps > 1` buys little; near the null the ratio is
  non-regular for every estimator, as before.

- **Superseded.** Every coverage figure the package reported before this
  entry was produced with the bug: the 2,000-rep grid
  (`gauge_boot_coverage_nsim2000.csv`: Wald ~0.85–0.90, percentile
  ~1.00), the 48,000-rep `weak_id`/`oe_regular` validation grid, and PR
  [\#33](https://github.com/data-wise/probmed/issues/33)’s variance
  decomposition (next section). The “fold-split noise” those diagnosed
  was the bug — a different first row per partition is a different
  constant weight per partition. The bootstrap arm and both gates have
  **not** been re-measured with the fix; their documentation says so. A
  full-sample-nuisance se for `reps > 1` was built on this branch as the
  “fix” for the apparent se instability, measured, and dropped once the
  real cause was found (`.corner_fit_full()` stays as a deterministic
  test probe; `inst/sim/se_candidates{,2,3}.R`, `se_bootstrap_reps.R`
  record the search).

- Tests: row-order invariance of the full-sample corner means (fails on
  the old weights), pinned post-fix values, and the `reps > 1` se
  construction rebuilt by hand.

- **Second fix, exposed by the first: `incr_pmed()`’s g-score term.**
  Term II of the influence function multiplied `A - g(C)` by the
  **per-row** `a_med`/`a_dir`, which carry the corner EIF’s
  inverse-probability noise; the orthogonality correction needs their
  conditional means given `C`. With the old constant-per-fold weights
  this looked calibrated (se/empSD 1.07 / 1.11 / 1.14 at δ = 0.5 / 1 /
  2, inside the test’s band); with correct weights it inflated to 0.97 /
  1.15 / **1.40**. Now projected linearly on the covariates (the same
  device as `eta` in `.corner_phi()`): 0.94 / 0.95 / 0.97. The weight
  fix alone also made `incr_pmed()` ~1.5x more efficient (empSD of
  `P_med^delta` 0.083 → 0.055 at n = 1000). Point estimates unchanged by
  the projection (Term II is mean-zero).

- **`sobol_pmed()` docs corrected** (`?SobolPmedResult` “Coverage near
  the boundary”, `?sobol_pmed` `reps` / `se_method`, the boundary
  [`message()`](https://rdrr.io/r/base/message.html)): the near-null
  story — fold-split ~80% of `Var(Delta_m_hat)`, analytic se ~0.8× so
  Procedure B covered ~0.85, refit bootstrap as the remedy — was the
  weight bug. Re-measured against exact truth in six cells
  (`inst/sim/sobol_shipped_check.R`,
  `inst/sim/results/sobol_postfix_summary.csv`,
  `docs/specs/FINDINGS-2026-08-22-sobol-pmedw-postfix.md`): the
  `Delta_m` se is exact (0.99, CV 0.08) at every effect size, the
  estimator is at oracle efficiency, and the default Procedure-B
  interval covers 0.952–0.996; the bootstrap se is now 0.84–1.05×
  (slightly narrower at the transition). The boundary message no longer
  recommends `se_method = "bootstrap"`. `pmedW_dr()` re-measured too:
  the fix cut its sampling variance ~25% with no bias; its `dr`
  bootstrap is calibrated (0.93–1.00); unchanged.

### Simulation findings (PR [\#33](https://github.com/data-wise/probmed/issues/33)) — superseded by the weight fix above

- **Where `ward_residual()`’s variance comes from, and why its analytic
  se under-covers** — `inst/sim/phi_decomposition.R`, results in
  `inst/sim/results/phi_decomp_summary.csv`, full account in
  `docs/specs/FINDINGS-2026-08-22-phi-decomposition.md`. The coverage
  grid’s `se/empSD = 0.65-0.83` was a **skewness artifact of an unstable
  se**, not a biased formula: with the DGP’s true nuisances plugged into
  the same corner EIF the se is exact and coverage nominal. In the
  grid’s regular cells the single-partition estimator’s excess variance
  is **fold-split noise** (`.corner_fit()` redraws the partition every
  call); `reps > 1`, already shipped, brings the point estimate to
  oracle efficiency for continuous `Y` (n=800: empSD 0.121 → 0.057 vs
  oracle 0.056). Coverage stays ~0.88 only because the se estimator has
  CV 0.5–0.8 across datasets (oracle 0.17) — a better se for the
  `reps > 1` estimator was the open item. \[All of this measured the
  pre-fix weights; see the bug-fix entry above.\] Near the null even the
  oracle se explodes: the ratio is non-regular there, which is exactly
  what `oe_regular` flags. Binary `Y` with a small `OE` is a transition
  regime where `reps = 10` halves the variance but does not reach the
  oracle.

- Docs corrected accordingly (`se_method`, `weak_id`, `oe_regular`; the
  gauge-residual vignette). Two citation fixes: the `weak_id` gate is a
  scale-only **adaptation** of Zhan (2026)’s bootstrap-vs-asymptotic
  idea, not his statistic (a Kolmogorov–Smirnov test for linear IV); and
  the bootstrap-consistency result of Lin and Han (2026) holds the
  nuisances fixed and does **not** cover the package’s
  refit-per-resample bootstrap, which the docs had claimed. The
  user-facing warnings no longer cite either.

- `AGENTS.md` and the `gauge_sim_out` scratch directory are now
  `.Rbuildignore`d (they raised a top-level-files NOTE in
  `R CMD check`).

### Documentation

- `ward_residual()` / `GaugePmedResult`: document what the `weak_id`
  flag does and does **not** tell you. Two things a user needs and the
  docs did not say:
  1.  **an absent flag does not buy nominal coverage** — independently
      of the flag, the Wald interval for `W` is anti-conservative
      everywhere (~0.88 across the 16,000-rep coverage grid, never
      nominal in any cell), so `weak_id = FALSE` at best means “not the
      worst tail of an already sub-nominal default”.
      `se_method = "bootstrap"` is the safer arm, but know what it
      costs: the percentile interval covered **1.00** in all 8 cells —
      uncalibrated in the safe direction, i.e. wide enough to be
      uninformative near the null. **Neither arm is nominal**; pick the
      error you can live with. (2) The flag trades sensitivity for
      specificity — but read the magnitudes as indications, not
      measurements. A 120-draw pilot (`inst/sim/pilot/weak_id_pilot.R`),
      conditioning per draw, gives false alarms `flag | oe_snr >= 3` of
      **0/58** (exact 95% CI `[0.00, 0.06]` — bounded near 6%, *not*
      shown to be zero) and detection `flag | oe_snr <= 1.2` of **12/28
      = 0.43** (CI `[0.24, 0.63]`), with a further 34 draws in neither
      regime. The *mechanism* is firmer than the magnitudes —
      `weak_id_ratio`’s draw-to-draw SD approaches its mean in the weak
      regime, which necessarily costs detection.
- The **\#11 validation grid ran** (48,000 reps, 24 cells,
  `inst/sim/hopper/run_weakid_validation.R`; results in
  `inst/sim/results/`, adversarially re-verified from the raw reps) and
  settled the two gates’ division of labor — differently from what the
  docs had anticipated:
  - `weak_id` (percentile/Wald width ratio ≥ 3): flagged draws do have
    worse Wald coverage in **all 24 cells**, but that separation is
    **almost entirely explained by the Wald interval’s own width** (the
    flag’s effect collapses to ~0 under a flexible width control; the
    bootstrap numerator adds nothing detectable). The docs now present
    it as a **self-contained narrowness proxy** — useful because a
    single fit offers no reference for “narrow” — not as evidence the
    bootstrap-vs-Wald comparison detects a distinct pathology. The
    threshold 3 is a **convention**: 1.75–4 were not distinguishable,
    and the grid spans one simulation design.
  - `oe_regular` (`oe_snr < 2`): its flagged draws ***over*-cover**
    (+0.10, in 22/22 qualifying cells) — as `OE → 0` the intervals blow
    up (median 21× wider than the true `|W|`) and cover everything. The
    docs now state it flags **uninformatively wide** intervals, not
    under-coverage — and note it is the *stronger* diagnostic, retaining
    an effect beyond width alone (unlike `weak_id`).

### New features

- `rg_flow_contrast()` and the `RgFlowResult` class (PR
  [\#30](https://github.com/data-wise/probmed/issues/30)) add a
  **scale-indexed proportion mediated** — the classical NIE/TE ratio
  tracked across coarse-graining scales (`rg_coarse_grain()`), with
  **cluster-robust EIF inference** for clustered data. Deliberately
  *not* a P_med variant: probmed’s first multilevel estimator. Takes raw
  clustered data plus cluster labels; whether
  [`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
  should grow a cluster slot is an open data-contract question.

- New data set `multilevel_designs` (the package’s first shipped data):
  design metadata for three clustered study designs – ECLS-K:1998-99,
  ECLS-K:2011 (kindergarten class of 2010-11), and the public
  [`mediation::student`](https://rdrr.io/pkg/mediation/man/student.html)
  teaching data – so users planning a clustered mediation analysis can
  start from documented cluster counts rather than round numbers.
  Records sampled and participating cluster counts separately, since the
  participating count (the one that describes the analyzable data) is
  well below the sampled count in both ECLS-K cohorts. Every value is
  transcribed from the public source cited in the row; the reproducible
  build script lives in `data-raw/multilevel_designs.R`. The cluster
  counts are recorded as a recruitment chain (`clusters_sampled`,
  `clusters_eligible`, `clusters_recruited`, `clusters_participating`)
  because the stages have different bases and `participating / sampled`
  is not a response rate; a `design_type` column separates the two
  probability samples from the teaching data. The data set is serialized
  with `version = 2`, so the package’s R floor is `R (>= 2.10)` rather
  than the `R (>= 3.5)` that the v3 default implies.

- `wasserstein_pmed()` and the `WassersteinPmedResult` class add the
  **Wasserstein / transport-scale proportion mediated** (`P_med^W`), an
  optimal-transport effect size decomposing the total transport cost
  into natural indirect (`NIE^W`), natural direct (`NDE^W`), and synergy
  (`G^W`) components. Supports the 1-D quantile-coupling path, an
  entropic-OT (Sinkhorn) path for multivariate mediators (`d > 1`), and
  a doubly-robust corner-LAW estimator (`method = "dr"`) with an
  automatic bootstrap-CI fallback near the `NIE^W = 0` boundary
  ([\#16](https://github.com/data-wise/probmed/issues/16),
  [\#19](https://github.com/data-wise/probmed/issues/19)).

- `ward_residual()` gains two identification diagnostics for the gauge
  residual `W = R/OE`, reported as new `GaugePmedResult` fields with
  matching [`warning()`](https://rdrr.io/r/base/warning.html)s: a
  **weak-identification flag** (`weak_id` / `weak_id_ratio`) that fires
  when the percentile CI for `W` is \>= 3x wider than the symmetric Wald
  interval — a Wald-vs-percentile divergence diagnostic (Zhan 2026) —
  and a **regularity guard** (`oe_regular` / `oe_snr`) flagging a
  near-singular denominator (`|OE|/se(OE) < 2`), where the bootstrap CI
  for `W` is not valid (Lin et al. 2026). The Wald interval is retained
  as `W_ci_wald`
  ([\#11](https://github.com/data-wise/probmed/issues/11)).

### Bug fixes

- `PmedResult` validator: the `ci_lower <= ci_upper` check was silently
  inert – an S7 validator returns only its last expression’s value, so
  with the checks written as separate `if`-blocks the bounds-order
  message was computed and discarded, and only the final `ci_level`
  check could error. The validator now accumulates all messages and
  returns them together, so a reversed confidence interval is correctly
  rejected. Found while closing a test-coverage gap on the core
  `PmedResult` print/summary/plot methods.

- `ward_residual()`: [`print()`](https://rdrr.io/r/base/print.html) for
  the weak-ID / near-singular-OE diagnostics (added above) now reports
  the threshold actually applied to the result
  (`weak_id_ratio_threshold` / `oe_snr_threshold`, retained as new
  `GaugePmedResult` fields) instead of the hardcoded defaults (“3x” /
  “\< 2”), which misreported the gate whenever a non-default threshold
  was passed to `ward_residual()`. `weak_id`/`oe_regular` also now stay
  `NA` (rather than a false-confident `FALSE`) in the degenerate case of
  a zero-width Wald interval or zero se(OE)
  ([\#11](https://github.com/data-wise/probmed/issues/11)).

- `incr_pmed()`: the g-score term of the efficient influence function
  now carries the tilt-derivative (`q'`) weight, matching the point
  estimate. Previously it used the bare corner contrasts, inflating
  standard errors with `delta` and causing confidence intervals to
  over-cover (se_ratio up to ~4.6). CIs are now calibrated across
  `delta` ([\#20](https://github.com/data-wise/probmed/issues/20)).

## probmed 0.3.0

### New features

- `ward_residual()` and the `GaugePmedResult` class add the
  **gauge-calibrated proportion mediated** for interventional/stochastic
  effects. Alongside the interventional proportion mediated
  `P_med = IIE/OE`, it reports the **gauge residual** `W = R/OE` with
  `R = OE - IDE - IIE`, the treatment-by-mediator interaction
  (non-decomposability) term. A nonzero `W` flags that the additive
  split fails and the single-number `P_med` is unreliable. Cross-fitted
  one-step estimator built on the triply-robust EIFs of the corner means
  `theta(a,a') = E[Y(a, M(a'))]`. Inference for the skewed ratios `W`
  and `P_med`: analytic sqrt(n) Wald intervals by default, or tail-aware
  **percentile** intervals via `se_method = "bootstrap"`; repeated
  cross-fitting (`reps`) to remove fold-split variance; and a
  **Fieller** confidence set that is honest about being unbounded when
  the total effect is not significant. Any two-level exposure coding is
  supported through `a0` (reference) / `a1` (comparison) — a factor,
  `{1,2}`, `{-1,1}` — with `>2` levels rejected rather than silently
  subsetted. General covariates; binary or continuous outcome.
  (feature/gauge-pmed

  - feature/gauge-bootstrap-se; companion manuscript:
    pmed-modern/01-gauge-pmed.)

- `incr_pmed()` and the `IncrPmedResult` class add the **incremental
  mediated elasticity** `P_med^delta(delta)` — the derivative-scale
  proportion mediated as a function of the treatment-tilt factor
  `delta`. Unlike a single number it is a *curve*; by the multivariate
  chain rule its direct and mediated elasticities sum to the total
  exactly (remainder zero for every `delta`), and the curve is flat at
  the classical `P_med` when there is no treatment-by-mediator
  interaction. Same cross-fitted one-step machinery as
  `ward_residual()`; ratio-identity SEs use the full efficient influence
  function including the g-score (propensity) term (Kennedy 2019, Cor. 2
  term II) with the propensity cross-fit, making the estimator
  Neyman-orthogonal in the propensity score (efficient under
  all-nuisance convergence at `n^{-1/4}`). (feature/incremental-pmed;
  companion manuscript: pmed-modern/02-incremental-pmed.)

- `incr_sensitivity()` adds per-`delta` M–Y unmeasured-confounding
  sensitivity for an `IncrPmedResult`. For each tilt factor it reports
  the additive numerator bias that zeroes the incremental mediated share
  (`tipping = -med`) and, optionally, the bias driving `P_med^delta` to
  a user `threshold` (`threshold*tot - med`). A thin wrapper over
  [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md);
  the additive-offset model is exact for the mean-based Paper 2 share.
  (feature/gauge-bootstrap-se; companion manuscript:
  pmed-modern/02-incremental-pmed, issue
  [\#4](https://github.com/data-wise/probmed/issues/4).)

- `sobol_pmed()`, `sobol_from_theta()` and the `SobolPmedResult` class
  add the **Sobol / functional-ANOVA variance share**
  `P_med^{sigma^2} = V_med / V_T` — the fraction of the
  intervention-induced outcome variance carried by the mediator pathway,
  with `V_med = c_m * Delta_m^2`. Same cross-fitted one-step corner-EIF
  machinery as `ward_residual()`. At the no-mediation boundary the
  variance share is non-regular (`V_med = c_m Delta_m^2` is degenerate
  at `Delta_m = 0`), so inference reduces to the regular contrast
  `Delta_m`. Two interval procedures: the default **Procedure B**
  (`procedure = "B"`, the image of the regular `Delta_m` Wald CI under
  the squared map — no pre-test) and the legacy gated **Procedure A**
  (`procedure = "A"`). Two further options (A-15): **`reps`** (repeated
  cross-fitting — averages the corner influence matrix over `reps` fold
  draws for a partition-reproducible point estimate) and
  **`se_method = "bootstrap"`** (nonparametric resample-and-refit se).
  Defaults (`reps = 1`, `se_method = "analytic"`) are unchanged.
  *Correction (2026-08-22):* the near-null rationale this entry
  originally gave for both options — a ~80% fold-split share of
  `Var(Delta_m_hat)` and a ~0.8x anti-conservative analytic se — was the
  corner-weight bug fixed in PR
  [\#34](https://github.com/data-wise/probmed/issues/34); see the
  “`sobol_pmed()` docs corrected” entry above. The Wald shape was always
  correct (`Delta_m_hat` approximately normal at the null); see
  `?SobolPmedResult`. (feature/sobol-pmed; companion manuscript:
  pmed-modern/03-sobol-pmed.)

## probmed 0.2.0 (2026-06-11)

### Features

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  now accepts a
  [`medfit::ParallelMediationData`](https://data-wise.github.io/medfit/reference/ParallelMediationData.html)
  object and computes the **joint** P_med for k parallel mediators — the
  probability the outcome is higher with all mediators at their treated
  levels than at their control levels:
  `Phi(delta * sum(a*b) / sqrt(2*sum(b^2*Vm) + 2*Vy))`, recovering the
  single-mediator formula at k = 1. All four methods are supported
  (`plugin`, `parametric_bootstrap`, `nonparametric_bootstrap`, `mbco`),
  with the total indirect effect `sum(a_j b_j)`. Gaussian outcome and
  mediators only. See
  [`vignette("parallel-mediation")`](https://data-wise.github.io/probmed/dev/articles/parallel-mediation.md).

- `pmed(..., method = "mbco")` adds a deterministic Model-Based
  Constrained Optimization interval (Tofighi & Kelley, 2020): a
  likelihood-ratio interval for both P_med and the indirect effect
  `a * b`, obtained by inverting the constrained-likelihood test rather
  than by resampling. Gaussian outcome and mediator (with covariates)
  and any contrast `x_ref != x_value`; seed-free and
  grid-resolution-independent. Non-Gaussian models still use the
  bootstrap methods.

### Fixes

- `print(PmedResult)` interpretation line now shows the mediation
  estimand `P(Y(1, M(1)) > Y(1, M(0)))` (manuscript Definition 1)
  instead of the stale direct-effect notation
  `P(Y_{X*, M_X} > Y_{X, M_X})`. The computed value was already correct;
  only the displayed notation was wrong. A plain-language gloss was
  added beneath it. README cached output updated to match.

## probmed 0.1.0 (2026-06-06)

First GitHub release (non-CRAN).

### Features

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  computes P_med — a scale-free probabilistic effect size for causal
  mediation — from a formula or a
  [`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
  object, with plugin, parametric-bootstrap, and nonparametric-bootstrap
  methods, alongside the indirect effect (`a * b`).

### Fixes

- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  now computes the **mediation** estimand
  `P(Y(x, M(x)) > Y(x, M(x*))) + 0.5 P(=)` (manuscript Definition 1):
  treatment held fixed, mediator varied between its treated and control
  levels with the tie term. Previously it computed a direct-effect
  contrast that depended on the direct effect `c'` and could land on the
  wrong side of 0.5. Verified against the closed form
  `Phi(ab / sqrt(2 (b^2 sigma_M^2 + sigma_Y^2)))` and the manuscript
  `memory_exp` example (`P_med = 0.68`).
- Binary/non-Gaussian outcomes now draw Bernoulli responses through the
  link (previously degenerate, returning 0/1), using the new medfit
  family slot.
- Parametric bootstrap indexes coefficients **by name** (was selecting
  intercepts as `a`/`b`); nonparametric bootstrap refits on the
  **correct family** (was always Gaussian).

### Ecosystem

- Builds on **medfit (\>= 0.3.0)** for model extraction and the
  family/link slot. Part of the mediationverse ecosystem.

------------------------------------------------------------------------

## probmed 0.0.0.9000

### Major Changes

- **S7 Architecture**: The package has been refactored to use the **S7**
  object-oriented system for robust class definitions and method
  dispatch.
- **Website Redesign**: The documentation website now uses the `litera`
  theme with a clean, academic design matching the `rmediation` package
  style.
- **Quarto Integration**: The package now uses Quarto (`.qmd`) for the
  README and vignettes, providing modern publishing capabilities.

### New Features

- **\\P\_{med}\\ Calculation**: Implemented
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  function to compute the probabilistic effect size \\P\_{med}\\ for
  mediation analysis.
- **GLM Support**: Added support for Generalized Linear Models (e.g.,
  logistic regression) for both mediator and outcome.
- **Bootstrap Inference**: Added parametric and nonparametric bootstrap
  methods for confidence intervals.
- **lavaan Integration**: Added
  [`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
  support for SEM models fitted with the `lavaan` package, including
  FIML and robust estimators.
- **mediation Integration**: Added support for extracting mediation
  structures directly from
  [`mediation::mediate()`](https://rdrr.io/pkg/mediation/man/mediate.html)
  objects.
- **Indirect Effect Reporting**:
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  now reports the Indirect Effect (product of coefficients) alongside
  \\P\_{med}\\, including bootstrap confidence intervals.

### Documentation

- **Expanded README**: Added detailed explanation of \\P\_{med}\\,
  features, and examples.
- **New Vignette**: Added “Introduction to probmed” vignette
  demonstrating linear and binary outcome examples.
- **Integration Vignettes**: Added dedicated vignettes for `lavaan` and
  `mediation` package integrations.
- **Comparison Vignette**: Added “Comparing probmed Workflows” to guide
  users on choosing the best integration method.
