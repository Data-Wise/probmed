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

**Correlated mediators.** The residuals of the mediators can be
correlated, for example because of a common cause or because one
mediator affects another. P_med uses the correlation in `extract@data`,
except with `"mbco"`. The default method also uses it for its draws of
the `a` paths, and draws the residual variances. With other covariates
in each mediator model, the residuals share only a part of their degrees
of freedom, and the correlation is corrected for that.
`@diagnostics$parallel$residual_covariance` is `"data"` when it was
used, and the diagnostics have P_med with and without it.

`"mbco"` assumes independent residuals, for its estimate and its limits,
so its P_med differs from that of the other methods when they are
correlated.
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
warns when P_med differs by more than 0.01, and when the interval is
probably too narrow: when the correlation makes the standard error of
the indirect effect more than 5% larger and chance is an unlikely reason
for that. Without a warning the assumption is still there. In simulated
data with four mediators, 100 rows and a correlation of .5, its 95%
interval for the natural indirect effect held the true value in 81% of
data sets, and that of the other two methods in 94% to 95%.

[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
cannot use the correlation when the extract has no data, a mediator
model has a [`poly()`](https://rdrr.io/r/stats/poly.html) term or a
factor made in the formula (`factor(arm)`; make it a column of the
data), the mediator models use different rows, or least squares does not
reproduce an SEM fit (for example with a residual covariance fixed at a
wrong value, or with `missing = "fiml"` and missing values). `"plugin"`
and the default method then assume independent residuals and warn; the
other two methods stop for most of these models, because they refit
them. In a resample of the nonparametric bootstrap the correlation,
unless it is stated as 0, needs at least 3 more distinct rows than each
mediator model has coefficients; otherwise that draw fails, for P_med
and for the indirect effect.

**A covariance of 0 that you state:**
`medfit::extract_mediation(..., residual_cov = M1 ~~ 0*M2)` (medfit
after 0.31.0) says that the residuals are not correlated. When every
pair of mediators has such a 0, all methods take them as independent,
`residual_covariance` is `"stated_zero"`, and the default method draws
each residual variance with the degrees of freedom of its own model. A
wrong 0 distorts P_med and makes its intervals too narrow or too wide,
so [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
warns (class `probmed_stated_zero_covariance`) when the plug-in P_med
with the observed correlation differs by more than 0.01. In a lavaan or
`fit_sem()` model, write `M1 ~~ 0*M2` for every pair, or state it with
`residual_cov`. That needs a medfit that records it (after 0.31.0);
without the record, and for a model that only leaves `M1 ~~ M2` out
without a statement, the correlation in the data is used. If least
squares does not reproduce the SEM fit, the residual SDs stay fixed,
with a warning. Robust and bootstrap standard errors are used as they
are, with the covariance of the `a` paths that they contain.

**lavaan fits:** the residual covariances (`M1 ~~ M2`) need not be in
the model. With ordinary standard errors the default method draws from
the covariance matrix of least squares, because without `M1 ~~ M2` those
of the `b` paths are wrong. It keeps robust, clustered and bootstrap
standard errors where it recognizes them, and warns that the model
should then include the residual covariances.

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

A lavaan extract made with `standardized = TRUE` works with `"plugin"`
only, and the other methods stop (GitHub \#241). With medfit 0.31.0 or
later the default method works too, because the extract then has the
covariance matrix of the standardized estimates. `x_ref` and `x_value`
count standard deviations of the treatment. Both methods then assume
independent residuals, and warn. To use their correlation, standardize
the columns before fitting the model and extract with
`standardized = FALSE`.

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
