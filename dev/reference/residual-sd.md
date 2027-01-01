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

.residual_df(extract, eq)

.sem_variance_plan(extract, variable, sigma)

.chisq_quantile(z, df)

.draw_residual_sds(plan, n, theta = NULL)

.fixed_residual_sd_warning(plan, sem = FALSE)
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
  one for each mediator and the outcome. `NA` keeps the SD fixed.

- eq:

  `"m"` (`"m1"`, `"m2"`, ... with several mediators) or `"y"`.

- variable:

  Name of the mediator or the outcome.

- sigma:

  Its residual SD in the extract.

- z:

  Standard normal values.

- df:

  Degrees of freedom.

- plan:

  From `.residual_sd_plan()`.

- n:

  Number of draws.

- theta:

  The coefficient draws, one row each. Only SEM fits need them.

- sem:

  Is it an SEM fit?

## Value

`.residual_sd_plan()`: a list with an entry `m` and `y` for each
Gaussian equation, with `sigma`, `df`, `status` (`"drawn"` or `"fixed"`)
and `reason`: why an SD that may be uncertain stays fixed, else `NULL`.
For an SEM fit also `at`, the position of the variance among the
estimates, `est` and `se`.

`.is_sem_extract()`: `TRUE` for a fit by lavaan or
[`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html).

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
value at the same quantile, so that it stays positive. The variance must
have its name, `M~~M`, and the value of the stored SD. It is never
searched by its value: a covariate path or `X~~X` can have the same one.
A label (`M ~~ v*M`) replaces the name, and a variance that the model
fixes is not stored; the extract does not tell these two apart, so both
stay fixed.
