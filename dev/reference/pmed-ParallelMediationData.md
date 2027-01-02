# Compute parallel (joint) P_med from a ParallelMediationData object

Computes the joint P_med for k parallel mediators (all moved together
from their control to their treated levels). Gaussian outcome and
mediators only. See
[`vignette("parallel-mediation", package = "probmed")`](https://data-wise.github.io/probmed/dev/articles/parallel-mediation.md)
for the estimand.

## Usage

``` r
## S7 method for class <medfit::ParallelMediationData>
pmed(
  object,
  x_ref = 0,
  x_value = 1,
  method = c("parametric_bootstrap", "nonparametric_bootstrap", "plugin", "mbco"),
  n_boot = 1000,
  ci_level = 0.95,
  seed = NULL,
  ...,
  evaluator = c("exact", "simulate")
)
```

## Arguments

- object:

  A
  [`medfit::ParallelMediationData`](https://data-wise.github.io/medfit/reference/ParallelMediationData.html)
  from `medfit::extract_mediation(..., structure = "parallel")`.

- x_ref, x_value:

  Treatment control and treated values.

- method:

  `"parametric_bootstrap"` (default), `"nonparametric_bootstrap"`,
  `"plugin"` or `"mbco"`.

- n_boot:

  Number of bootstrap draws.

- ci_level:

  Confidence level.

- seed:

  Optional integer seed.

- ...:

  Passed to the method. `weights`, `offset` and `subset` raise an error.

- evaluator:

  `"exact"`, the only value here: P_med of several mediators is always
  computed from a formula. Give it by name.

## Details

**Correlated mediators.** This is about the *residuals* of the
mediators: what is left of each after its own predictors. They can be
correlated, for example because of a common cause or because one
mediator affects another. Whether they are is your decision when you
write the model;
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
follows it, says what it assumed, and reports what the data show. It
does not decide about identification: the joint effect needs that
nothing unmeasured confounds the mediators with the *outcome*, which no
correlation between mediators can show.

|  |  |  |
|----|----|----|
| The model says | `"plugin"` and the default method use | `residual_covariance` |
| `M1 ~~ M2` for every pair of a lavaan or `fit_sem()` model, or another value than 0 for some | the covariances of the model | `"model"`, or `"data"` where least squares gives the same |
| `M1 ~~ 0*M2` for every pair, or `residual_cov` with every 0 in [`medfit::extract_mediation()`](https://data-wise.github.io/medfit/reference/extract_mediation.html) | 0 | `"stated_zero"` |
| nothing for some pairs, and no 0 | the correlation in the data, for all pairs | `"data"` |
| a 0 or another fixed value for some pairs and nothing for others | nothing: every method stops and names the missing lines |  |
| nothing, in [`lm()`](https://rdrr.io/r/stats/lm.html) or [`glm()`](https://rdrr.io/r/stats/glm.html) fits | the correlation in the data | `"data"` |
| a latent variable without indicators of its own that a mediator or the outcome loads on (`F =~ 1*M1 + 1*M2`) | nothing: every method stops, because the residual SDs leave its part out |  |

This is in `@diagnostics$parallel`, and the printed result has a line on
it. medfit 0.32.0 or later records what the model says; in an extract
saved by an older one a lavaan model counts as saying nothing. medfit
itself keeps the 0 that lavaan gives a pair without a line, so its
interval for the same indirect effect can differ. To have the same in
both packages, write the line. When the mediators have different
covariates or the paths are constrained, lavaan estimated the paths
under that 0, and P_med joins them with a correlation from the data.

`"mbco"` always assumes uncorrelated residuals, for its estimate and its
limits.
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
warns when P_med differs by more than 0.01, and when the interval is
probably too narrow: when the correlation makes the standard error of
the indirect effect more than 5% larger and chance is an unlikely reason
for that. Without a warning the assumption is still there. In simulated
data with four mediators, 100 rows and a correlation of .5, its 95%
interval for the natural indirect effect held the true value in 81% of
data sets, and that of the other two methods in 94% to 95%.

**Notes on a 0 that you state.** One warning (class
`probmed_stated_zero_covariance`) for either of two reasons:

- P_med with the observed correlation differs by more than 0.01, and the
  correlation is more than chance explains (a 5% test of all zeros
  together). Small samples often show a correlation by chance: with 50
  rows, .14 is ordinary when the true one is 0.

- The interval uses the 0 and is probably too narrow, by the rule above.
  This happens also where P_med does not move, as without an effect of
  the treatment on the mediators.

The test assumes independent, unweighted rows; with robust or clustered
standard errors the warning says so. When the data cannot confirm the 0,
as with missing values, there is a short warning (class
`probmed_unchecked_zero_covariance`).

**What the default method draws.** The paths, with the correlation of
the `a` paths that follows from the residuals, and the residual
variances. With other covariates in each mediator model, the residuals
share only a part of their degrees of freedom, and the correlation is
corrected for that. Where least squares does not reproduce a lavaan fit
(missing values with `missing = "fiml"`, constraints, weights, or
`M1 ~~ M2` with other covariates for each mediator), the draws use the
covariance matrix of the fit, also for the residual variances and
covariances. What the model fixes stays fixed. Without medfit's record
of the variances (an extract saved by 0.31.0 or older) the residual SDs
and the correlation stay fixed, with the warning
`probmed_fixed_residual_sd`. Robust, clustered and bootstrap standard
errors are kept, with a warning.

**When no correlation is available** the residuals are taken as
uncorrelated, with a warning; the other two methods stop for most of
these models, because they refit them. This happens when the extract has
no data, a mediator model has a
[`poly()`](https://rdrr.io/r/stats/poly.html) term or a factor made in
the formula (`factor(arm)`; make it a column of the data), the mediator
models use different rows, or an older medfit did not record the model.
With missing values and a pair without a line, lavaan's values are used,
so that pair has a covariance of 0; a warning names the lines. In a
resample of the nonparametric bootstrap the correlation, unless it is
stated as 0, needs at least 3 more distinct rows than each mediator
model has coefficients; otherwise that draw fails, for P_med and for the
indirect effect.

Every method stops for a term that carries part of the effect outside
the `a` and `b` paths: a transformed treatment in a mediator model
(`I(X^2)`, `cut(X, 3)`), a treatment-by-covariate interaction there
(`arm * age`), a transformed mediator in the outcome model (`I(M1^2)`),
or one mediator in another mediator's model. The check reads the term
labels, so a column built by hand, such as `X2 <- X^2`, is not found. A
transformed treatment in the outcome model is accepted, because it
cancels.

The treatment coefficient in each mediator model must be the difference
between two arms. With a factor treatment, every method stops for a
mediator model with contrasts that give another quantity (such as sum
contrasts; -0.5 and 0.5 are accepted), or without an intercept and with
a coefficient for every arm, as in `M1 ~ 0 + arm`. Two numeric arm
indicators, `0 + control + active`, are not found. A stored product of
the treatment and a mediator stops, also inside another term of the
outcome model, and so does a mediator model that medfit recorded as
fitted for a transformed mediator (GitHub \#247).

Before computing, every method refits an
[`lm()`](https://rdrr.io/r/stats/lm.html) or
[`glm()`](https://rdrr.io/r/stats/glm.html) extract without weights on
`extract@data` and stops when the refit does not reproduce its
coefficients and residual SDs (weights, an offset, models fitted to
different rows, an edited extract, or a transformed response such as
`log(Y)`, which must be its own column of the data). An extract that
cannot be checked (lavaan, no stored data, a
[`poly()`](https://rdrr.io/r/stats/poly.html) term) runs with a warning.
The outcome is in `@diagnostics$refit_verified` (`TRUE` or `NA`) and
`refit_reason`. Weights or an offset that medfit recorded stop first;
`refit_recorded` is `TRUE` when it recorded none. The nonparametric
bootstrap and `"mbco"` also need models that can be refitted with an
intercept from the columns of `extract@data`, and stop otherwise (a
factor covariate, no intercept, a lavaan GLS fit whose residual SDs
differ); MBCO stops when the outcome model has no treatment term.

A covariate that affects both a mediator and the outcome belongs in both
models: without it in the outcome model, its effect goes into the `b`
paths.

A lavaan extract made with `standardized = TRUE` works with `"plugin"`
only, and the other methods stop (GitHub \#241): in it each path moves
together with its residual SD, which the draws do not follow, so the
intervals were too narrow. `x_ref` and `x_value` count standard
deviations of the treatment there. For the same P_med with an interval,
extract without `standardized = TRUE` and multiply the contrast by the
SD of the treatment.

The bootstraps report an interval only when at least 99% of the
requested draws are valid, as the single-mediator bootstraps do; the
counts are in `@diagnostics`.

MBCO reports a limit only when its search finds that no accepted value
lies beyond it by more than 1e-4 of the interval width (GitHub \#248).
That is proved in exact arithmetic; rounding is allowed for by
estimates. Otherwise both limits of that interval are `NA`, and
`diagnostics$pmed$reason` or `diagnostics$ie$reason` says why. The most
common reason is the limit of 3,000 steps, mostly with 10 rows or fewer,
and for P_med with nine or more mediators; such a search can take half a
minute. P_med and the indirect effect are searched apart, so one can be
missing alone. The estimate uses the residual variances of
[`lm()`](https://rdrr.io/r/stats/lm.html), the limits those of maximum
likelihood, so at very low confidence levels (1% in one example) the
estimate can lie outside its interval.

## Examples

``` r
set.seed(1)
n <- 200
d <- data.frame(X = rnorm(n))
d$M1 <- 0.5 * d$X + rnorm(n)
d$M2 <- 0.4 * d$X + rnorm(n)
d$Y <- 0.3 * d$X + 0.5 * d$M1 + 0.4 * d$M2 + rnorm(n)
ex <- extract_mediation(
  lm(M1 ~ X, d), model_y = lm(Y ~ X + M1 + M2, d), treatment = "X",
  mediator = c("M1", "M2"), mediator_models = list(lm(M2 ~ X, d)),
  structure = "parallel", data = d
)
#> Residual covariance of M1 and M2 not stated: estimated (residual correlation -0.02). SEM text (lavaan, fit_sem()) that omits it assumes 0. To state it: residual_cov = M1 ~~ M2 (estimate) or M1 ~~ 0*M2 (zero).
pmed(ex, method = "plugin")
#> 
#> P_med: Probability of Mediated Shift
#> ====================================
#> 
#> Estimate: 0.59 
#> 
#> Natural Indirect Effect (outcome scale):
#> Estimate: 0.407 
#> 
#> Inference: plugin 
#> P_med: exact
#> Mediator residuals: correlation from the data (largest |r| = 0.02).
#> 
#> Treatment contrast: X = 1 vs. X* = 0 
#> 
#> Interpretation:
#>   Compare Y(1, M(1)) with Y(1, M(0)).
#>   P_med = P(first outcome is higher) + 0.5 * P(tie).
#> 
# \donttest{
pmed(ex, method = "parametric_bootstrap", n_boot = 200, seed = 1)
#> 
#> P_med: Probability of Mediated Shift
#> ====================================
#> 
#> Estimate: 0.589 
#> 95% CI: [ 0.562 ,  0.615 ]
#> 
#> Natural Indirect Effect (outcome scale):
#> Estimate: 0.404 
#> 95% CI: [ 0.273 ,  0.568 ]
#> 
#> Inference: parametric_bootstrap 
#> P_med: exact
#> Mediator residuals: correlation from the data (largest |r| = 0.02).
#> Bootstrap samples: 200 
#> 
#> Treatment contrast: X = 1 vs. X* = 0 
#> 
#> Interpretation:
#>   Compare Y(1, M(1)) with Y(1, M(0)).
#>   P_med = P(first outcome is higher) + 0.5 * P(tie).
#> 
# }
```
