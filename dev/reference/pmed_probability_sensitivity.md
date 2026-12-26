# Sensitivity of the Probability of Mediated Shift

Scenario analysis for the tie-adjusted probability of mediated shift
\\P\_{med}\\ (Definition 1) in an additive Gaussian single-mediator
model. Two methods reproduce the sensitivity analyses of the manuscript:
`"residual_correlation"` (confounding trace) and
`"gaussian_cross_world"` (A5 coupling). The existing
[`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md)
for the indirect-to-total effect ratio is unchanged.

## Usage

``` r
pmed_probability_sensitivity(
  fit,
  method = c("residual_correlation", "gaussian_cross_world"),
  held_arm = 1L,
  outcome_order = c("higher", "lower"),
  rho = seq(-0.6, 0.6, by = 0.01),
  scenarios = NULL,
  threshold = 0.5,
  ...
)
```

## Arguments

- fit:

  A
  [PmedResult](https://data-wise.github.io/probmed/dev/reference/PmedResult.md)
  (its `x_ref`, `x_value` and source model are used) or a
  [`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
  from an `lm`/`glm` fit with Gaussian mediator and outcome, no case
  weights, and no treatment-by-mediator interaction. Weights or an
  offset that medfit recorded stop (medfit 0.27.0 or later). A stored
  product of the treatment and the mediator inside another term, and a
  mediator model that medfit recorded as fitted for a transformed
  mediator, stop too (GitHub \#247). An extract without that record is
  checked by refitting both equations unweighted on the stored data,
  with the design
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  uses, and comparing every coefficient and the residual SDs (the check
  of
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md),
  GitHub \#209; an offset that moves only an intercept is rejected too),
  which finds weights only when they change a compared quantity. When
  the check cannot run (no stored data, or a bare extract whose terms
  cannot be rebuilt, such as an unqualified non-base function or an
  ambiguous dummy name) the analysis runs unverified (see
  `diagnostics$unweighted_verified`). Magnitudes beyond 1e50 are
  rejected.

- method:

  `"residual_correlation"` or `"gaussian_cross_world"`.

- held_arm:

  `1L` holds treatment at `x_value`, `0L` at `x_ref`. For the additive
  Gaussian model the value does not change the numbers; it is validated
  and recorded.

- outcome_order:

  `"higher"` (default) or `"lower"`: which direction of the outcome is
  favorable. `"lower"` reports `1 - P`.

- rho:

  Numeric vector in `(-1, 1)` for `method = "residual_correlation"`
  only. Default `seq(-0.6, 0.6, by = 0.01)`.

- scenarios:

  Data frame with numeric columns `rho_m` and `rho_y` in `[-1, 1]` for
  `method = "gaussian_cross_world"` only. Default: a 21 by 21 grid on
  `[-1, 1]^2`.

- threshold:

  A single number in `(0, 1)`: the probability level for crossings and
  plots, on the reported scale. Default 0.5.

- ...:

  `x_ref` and `x_value` (treatment contrast; defaults 0 and 1) when
  `fit` is a `MediationData`. Not allowed with a `PmedResult`.

## Value

A
[PmedProbabilitySensitivity](https://data-wise.github.io/probmed/dev/reference/PmedProbabilitySensitivity.md)
object with the scenario table, reference value, threshold, contrast,
closed-form crossings, attainable and evaluated ranges, the class A
range for `gaussian_cross_world`, and diagnostics.

## Details

Write `a`, `b` for the fitted treatment-to-mediator and
mediator-to-outcome coefficients, `sM` and `s` for the mediator and
outcome residual SDs, `Delta = x_value - x_ref` and
`mu = a * b * Delta`.

**`"residual_correlation"`** indexes unmeasured mediator-outcome
confounding by the correlation `rho` between the unobserved structural
errors of the mediator and outcome equations (Imai, Keele and Yamamoto).
The observed data alone do not identify `rho`. Correlating fitted
residuals cannot estimate it. With the same observations and covariates,
ordinary least squares makes the outcome residuals orthogonal to the
mediator and its predictors, hence also to the mediator residuals. The
structural parameters are recovered from the ordinary least squares fit
as `tau = s / sqrt(1 - rho^2)` and `b_s = b - rho * tau / sM`. The
two-draw probability is **evaluated under A5** (independent draws in the
two worlds and between the mediator and outcome errors): `rho` changes
the structural marginals only. It is not a complete joint specification
when confounding and cross-world dependence vary together. `rho` must
lie strictly inside `(-1, 1)`.

**`"gaussian_cross_world"`** keeps the fitted marginals and relaxes A5
within a Gaussian dependence family: `rho_m` couples the pair of
potential mediators and `rho_y` the pair of outcome errors. The result
is \\P\_{med}\\ under that coupling, with
`v = 2 b^2 sM^2 (1 - rho_m) + 2 s^2 (1 - rho_y)`. Both correlations
range over the closed square `[-1, 1]^2`; at `v = 0` the shift is the
constant `mu` and the tie rule gives 1, 0 or 0.5. Because `P - 0.5`
keeps the sign of `mu`, the 0.5 level set is empty unless `mu = 0`; use
`threshold` for other levels.

For `gaussian_cross_world`, class A relaxes both A5 restrictions. It
fixes the fitted mediator and outcome margins. Given covariates, each
controlled outcome at a fixed mediator value is independent of the two
potential mediators jointly (joint A2). Given both mediators and
covariates, each nested outcome follows the fitted conditional outcome
distribution at its own mediator value and the held treatment.

`range_class_a` is the range of the cross-world probability over class
A. For a positive mediated effect, the infimum equals the Makarov (1982)
lower bound for the two nested outcome distributions given covariates,
which is approached but not attained within class A, and the supremum 1
is attained. For a negative effect, the infimum 0 is attained, and the
supremum equals the Makarov upper bound, which is approached but not
attained within class A. `outcome_order = "lower"` swaps the two cases.
For a zero effect the range is the open interval (0, 1). Compare it with
`range_attainable`, which covers the Gaussian dependence family, and
`range_evaluated`, which covers the grid. Parentheses mark unattained
endpoints. Crossings refer to the Gaussian family only. For very narrow
ranges the numeric endpoints can round to the same value. Use
`range_class_a$log_width` or `diagnostics$gaussian_log_width` to compare
widths in that case.

Both are **scenario analyses, not identified estimates**. The ranges
they report are sensitivity ranges, not sampling uncertainty (no
confidence interval is computed).

## References

Makarov, G. D. (1982). Estimates for the distribution function of a sum
of two random variables when the marginal distributions are fixed.
*Theory of Probability and Its Applications*, 26(4), 803-806.
[doi:10.1137/1126086](https://doi.org/10.1137/1126086)

## See also

Other sensitivity analyses:
[`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md),
[`probmed-sensitivity`](https://data-wise.github.io/probmed/dev/reference/probmed-sensitivity.md),
[`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md),
[`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)

## Examples

``` r
set.seed(1)
n <- 400
X <- rbinom(n, 1, 0.5)
M <- 0.5 * X + rnorm(n)
Y <- 0.3 * X + 0.6 * M + rnorm(n)
d <- data.frame(X, M, Y)
fit <- extract_mediation(
  lm(M ~ X, data = d), treatment = "X", mediator = "M",
  model_y = lm(Y ~ X + M, data = d), data = d
)
# Confounding trace: rho at which P_med reaches 0.5
s1 <- pmed_probability_sensitivity(fit)
s1@crossings
#>         rho in_grid crosses
#> 1 0.5055235    TRUE    TRUE
# A5 coupling: P_med under cross-world dependence
s2 <- pmed_probability_sensitivity(fit, method = "gaussian_cross_world")
s2@range_class_a
#> $lower
#> [1] 0.1151378
#> 
#> $upper
#> [1] 1
#> 
#> $lower_closed
#> [1] FALSE
#> 
#> $upper_closed
#> [1] TRUE
#> 
#> $class
#> [1] "A"
#> 
#> $log_width
#> [1] -0.1223233
#> 
s2@range_attainable
#> $lower
#> [1] 0.5575689
#> 
#> $upper
#> [1] 1
#> 
#> $lower_closed
#> [1] TRUE
#> 
#> $upper_closed
#> [1] TRUE
#> 
```
