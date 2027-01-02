# Residual SDs of a one-mediator model in the default method

`"parametric_bootstrap"` draws the residual variances too, because P_med
depends on them: `sigma^2 * chi^2(df) / df` for each Gaussian equation.
With fixed SDs its intervals are too narrow for strong effects. Why and
with which evidence: tasks/SPEC-residual-sd-draws-2026-12-30.md and
docs/decisions/ADR-006-sem-residual-variances.md.

## Usage

``` r
.residual_sd_plan(extract, df_sem = NULL)

.is_sem_extract(extract)

.residual_params(extract)

.residual_df(extract, eq)

.sem_variance_plan(extract, variable, sigma)

.chisq_quantile(z, df)

.draw_residual_sds(plan, n, theta = NULL)

.fixed_residual_sd_warning(plan, sem = FALSE, known = FALSE)

.recorded_positions(extract, plan, covariance)

.recorded_pairs(extract)

.draw_recorded_variance(b, sm, covariance, extract, plan, moved)

.held_together(own, source)

.bound_covariance_warning(extract)
```

## Arguments

- extract:

  A
  [`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html),
  or a
  [`medfit::ParallelMediationData`](https://data-wise.github.io/medfit/reference/ParallelMediationData.html)
  with a stated covariance of 0 (`m1`, `m2`, ... instead of `m`).

- df_sem:

  For an SEM fit with several mediators and a stated covariance of 0:
  the degrees of freedom from
  [`.stated_covariance()`](https://data-wise.github.io/probmed/dev/reference/dot-stated_zero_covariance.md),
  one for each mediator and the outcome. All `NA`: from the fit, where
  medfit's record has the variances. Otherwise `NA` keeps the SD fixed.

- eq:

  `"m"` (`"m1"`, `"m2"`, ... with several mediators) or `"y"`.

- variable:

  Name of the mediator or the outcome.

- sigma:

  Its residual SD in the extract.

- z:

  Standard normal values.

- df:

  Degrees of freedom, one or one for each value of `z`.

- plan:

  From `.residual_sd_plan()`.

- n:

  Number of draws.

- theta:

  The coefficient draws, one row each. Only SEM fits need them.

- sem:

  Is it an SEM fit?

- known:

  Does medfit's record say which variances the model fixes? These have
  no `reason`.

- covariance:

  From
  [`.model_covariance()`](https://data-wise.github.io/probmed/dev/reference/model-covariance.md).

- b:

  Draws of the `b` paths, one row each.

- sm:

  Residual SDs of the mediators.

- moved:

  Draws of the entries at `.recorded_positions()`, with these as column
  names.

- own:

  The entries of the plan for the mediators.

- source:

  `source` of
  [`.model_covariance()`](https://data-wise.github.io/probmed/dev/reference/model-covariance.md).

## Value

`.residual_sd_plan()`: a list with an entry `m` and `y` for each
Gaussian equation, with `sigma`, `df`, `status` (`"drawn"` or `"fixed"`)
and `reason`: why an SD that may be uncertain stays fixed, else `NULL`.
For an SEM fit also `at`, the position of the variance among the
estimates, `est` and `se`.

`.is_sem_extract()`: `TRUE` for a fit by lavaan or
[`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html).

`.residual_params()`: medfit's record of the residual variances of an
SEM, or `NULL`: with an older medfit, for a saved extract, and for
[`lm()`](https://rdrr.io/r/stats/lm.html) and
[`glm()`](https://rdrr.io/r/stats/glm.html) fits.

`.residual_df()`: the degrees of freedom of an
[`lm()`](https://rdrr.io/r/stats/lm.html) or
[`glm()`](https://rdrr.io/r/stats/glm.html) equation, or `NA`.

`.sem_variance_plan()`: an entry of the plan for an SEM fit.

`.chisq_quantile()`: `chi^2(df) / df` at the quantiles of `z`, each half
from its own tail, because
[`pnorm()`](https://rdrr.io/r/stats/Normal.html) rounds to 1 far out.

`.draw_residual_sds()`: a list with a vector of `n` residual SDs for
each entry of `plan`.

`.fixed_residual_sd_warning()`: `NULL`, after one warning of the class
`probmed_fixed_residual_sd` when an SD that may be uncertain was not
drawn.

`.recorded_positions()`: the entries of the estimates to draw beside the
paths: mediators, outcome, pairs.

`.recorded_pairs()`: the rows of medfit's record for covariances of two
mediators that vary.

`.draw_recorded_variance()`: one value of `b'Wb` for each row of `b`.

`.held_together()`: `own`, with a reason for each variance that stayed
fixed only because another one did.

`.bound_covariance_warning()`: `NULL`, after a warning of the class
`probmed_fixed_residual_sd` when a residual covariance of two mediators
is on its bound.

## Details

`df` is the number of fitted rows of the equation minus its
coefficients. The rows come from medfit's record of the fit
(`row_names`). `n_obs` can be the rows of the other equation, so it
counts only when the stored data are complete, have that many rows, and
hold both the mediator and the outcome.

For an SEM fit (lavaan,
[`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html))
the coefficient draws contain the variances already, with the fit's own
standard errors. `df = 2 (est / se)^2` gives a chi-square with the same
mean and variance, and the drawn normal value becomes the chi-square
value at the same quantile, so that it stays positive. medfit's record
(`residual_params`, after 0.31.0) says where the variance is and whether
the model fixes it. Without the record the variance must have its name,
`M~~M`, and the value of the stored SD. It is never searched by its
value: a covariate path or `X~~X` can have the same one. A label
(`M ~~ v*M`) replaces the name, and a variance that the model fixes is
not stored; such an extract does not tell these two apart, so both stay
fixed.

`.recorded_positions()` and `.draw_recorded_variance()`: several
mediators of an SEM whose residual covariances `W` come from medfit's
record. P_med needs the mediators' part of the variance, `b'Wb`. Each
draw moves it by what the fit's own draws of the variances and
covariances add, and the chi-square rule above then gives a positive
value. For normal residuals `b'Wb` has the same degrees of freedom for
every `b`. Values that the model holds do not move, and tied ones move
together.

A correlation from the data is not a parameter of the fit, and the
standard errors of the fit belong to a model with a 0 in its place: one
chi-square value with the smallest degrees of freedom of the variances
instead.
