# Compute P_med from Formula

Compute P_med from Formula

## Usage

``` r
## S7 method for class <formula>
pmed(
  object,
  formula_m,
  data,
  treatment,
  mediator,
  family_y = stats::gaussian(),
  family_m = stats::gaussian(),
  x_ref = 0,
  x_value = 1,
  method = c("parametric_bootstrap", "nonparametric_bootstrap", "plugin", "mbco",
    "model_bootstrap"),
  n_boot = 1000,
  ci_level = 0.95,
  seed = NULL,
  n_sim = 10000,
  outcome_treatment = c("x_value", "x_ref"),
  ...
)
```

## Arguments

- object:

  Formula for outcome model (Y ~ X + M + C)

- formula_m:

  Formula for mediator model (M ~ X + C). The response of each formula
  must be the name of a column of `data`; add a transformed outcome such
  as `log(Y)` to `data` as its own column.

- data:

  Data frame

- treatment:

  Character: treatment variable name

- mediator:

  Character: mediator variable name

- family_y:

  Outcome family (default: gaussian()). Use numeric or logical 0/1 data
  for binary responses.

- family_m:

  Family for mediator model (default: gaussian())

- x_ref:

  Reference treatment value (default: 0)

- x_value:

  Treatment value (default: 1)

- method:

  Inference method: "parametric_bootstrap", "nonparametric_bootstrap",
  "plugin", "mbco", or the opt-in "model_bootstrap" (see Details).

- n_boot:

  Number of bootstrap samples (minimum 2, default 1000)

- ci_level:

  Confidence level (default: 0.95)

- seed:

  Random seed for reproducibility. For single-mediator plug-in and
  bootstrap methods, an explicit seed resets the caller's RNG and the
  computation then advances it. MBCO does not use the seed.

- n_sim:

  Number of cross-world pairs drawn per evaluation of the P_med core
  (default 10000). Used by the plug-in and bootstrap methods per
  evaluation. `"model_bootstrap"` uses `100 * n_sim` pairs for its point
  estimate. Ignored by `"mbco"`, which uses numerical likelihood-ratio
  inversion. Distinct from `n_boot`.

- outcome_treatment:

  Which contrast level serves as the outcome-model treatment level, at
  which treatment is fixed in both potential outcomes when the outcome
  model has a treatment-by-mediator interaction: `"x_value"` (default,
  Definition 1) or `"x_ref"`. This argument was named `hold_at` before
  release 0.7.0; the old name raises an error. For an additive Gaussian
  model the two values give the same estimate. With a binary mediator or
  outcome, `outcome_treatment = "x_ref"` raises an error. For a marked
  extract passed again (`pmed(result@source_extract)`) an unsupplied
  `outcome_treatment` repeats the earlier rule and a supplied one
  replaces it.

- ...:

  Additional arguments. `weights`, `offset` and `subset` are not
  accepted and raise an error rather than being ignored; to analyze a
  subset, pass it as `data`.

## Value

PmedResult object

## Details

**Treatment-by-mediator interaction (`X:M`).** For a Gaussian mediator
and outcome, the outcome formula may include a treatment-by-mediator
interaction, written `X:M`, `M:X` or `Y ~ M * X`. With mediator model
`M = i_M + a X + e_M` and outcome model
`Y = i_Y + c' X + b M + d X M + e_Y` (in the manuscript's notation,
`a = beta_1`, `b = theta_2` and `d = theta_3`), fixing treatment at the
outcome-model treatment level `h` in both potential outcomes gives the
mediator slope `theta_M(h) = b + d * h` and
`P_med(h) = Phi(a * (x_value - x_ref) * theta_M(h) / sqrt(2 * (theta_M(h)^2 * sigma_M^2 + sigma_Y^2)))`.
The argument `outcome_treatment` sets `h` to `x_value` (Definition 1) or
`x_ref`; `@diagnostics$outcome_treatment` records the rule and
`@diagnostics$outcome_treatment_level` the value of `h`. The outcome
model has a single residual variance `sigma_Y^2` at both treatment
levels; the arm-specific variance `sigma_{Y,x}^2` that the manuscript
allows is not implemented. `ie_estimate` reports the per-unit product
`a * theta_M(h)`: the plug-in and MBCO methods and the model-based
bootstrap report the fitted product, the parametric bootstrap reports
the mean of the draw-wise products, and the nonparametric bootstrap
reports the mean of the valid products when at least 99% of resamples
are valid and otherwise the fitted product. Multiplying `ie_estimate` by
`x_value - x_ref` gives the natural indirect effect (NIE) for the
contrast. For `x_ref = 0` and `x_value = 1`, `ie_estimate` is on the NIE
scale, and `P_med(h)` specializes to the manuscript's common-variance
interaction result with treatment fixed at 1
(`outcome_treatment = "x_value"`) or at 0 (`"x_ref"`); a continuous
treatment and a general contrast extend that result. Every method
accepts the interaction: `"plugin"`, `"parametric_bootstrap"`,
`"nonparametric_bootstrap"`, `"mbco"` and `"model_bootstrap"`. For
`"mbco"` the interaction column is centered at `h`, `(X - h) * M`, so
that the coefficient of `M` is `theta_M(h)`; for `"model_bootstrap"` the
interaction column is recomputed from each simulated mediator. The
interaction requires Gaussian identity-link models; other terms
involving the treatment or mediator must be main effects, and weighted
fits and parallel mediators are not supported. As a further package
restriction, when the extract stores the response columns, the mediator
and the outcome must each be numeric with more than two distinct
non-missing values (a linear-probability fit of a 0/1 variable therefore
stops; GitHub \#192).

**A product column entered as a covariate.** Write the interaction in
the formula; do not build a column such as `XM <- X * M` and enter it as
a covariate.
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
would hold that column fixed while the mediator varies, so it stops when
a covariate of the outcome model equals the product of the treatment and
a mediator in the data, up to a linear function of them (GitHub \#219).
When the sample or a treatment group is very small, a covariate can
match the product by chance, and the call stops then too. The check
needs the stored data and does not find a rounded or noisy product; a
nonlinear function of the mediator, such as `M^2`; a product with a
covariate, with another mediator or with a sum of mediators;
`X * (M - C)` for a covariate `C`; a product centered at group means,
adjusted for a covariate, or split over the levels of a factor or by
sign (an interaction of the product with a factor is such a split); in a
parallel model, a product with mediators that are almost never observed
in the same rows; in an extract, a transformed product that cannot be
rebuilt from the data, such as `poly(XM, 1)`; or a product entered as
one of the parallel mediators. P_med is wrong for each of these for the
same reason.

For single mediators the parametric bootstrap reports the draw mean and
stops on non-finite draws. The nonparametric bootstrap reports the valid
draw mean or, if incomplete, the original plug-in estimates. It stops if
no draws are valid. The nonparametric and model bootstraps require at
least 99% valid draws for both intervals. Inspect `@diagnostics$n_valid`
and `@diagnostics$failures`. For binary responses these two methods need
stored data and `lpSolve` to check separation. Separated or unchecked
resamples are excluded. The plug-in and parametric methods can report an
unchecked original fit in `@diagnostics$separation`.

The Gaussian MBCO exact null is the union of `a = 0` and `b = 0`; both
reduced-model likelihoods are fitted and their maximum is used.
Single-mediator MBCO uses ML residual variances (SSE/n) for both its
point estimate and likelihood. This can change the point estimate
relative to the earlier residual-df scale convention. Numerical statuses
and, for P_med, the scan resolution are in `result@diagnostics`.
Verified P_med roots use tolerance at most 1e-9. The bounded-domain scan
for P_med has spacing at most half the outward-search step and can miss
narrower components; it does not prove global connectedness. Detected
disconnected sets or failed profiles return missing interval bounds.
Domain-truncated bounds remain diagnostic bounds and are not verified LR
endpoints. With one mediator, the limits of the indirect effect need no
scan over candidate values: the likelihood ratio rises on each side of
the estimate, so each limit is a single root (GitHub \#248).

`method = "model_bootstrap"` (opt-in; not the default) simulates
complete synthetic datasets from the fitted sequential models with the
observed treatment and covariate rows held fixed: the mediator from its
model, then the outcome using the simulated mediator. Both equations are
refitted on the same rows, so coefficients and residual scales are
re-estimated jointly. The estimate is the fitted-model plug-in; the
percentile interval is reported only when at least 99% of draws are
valid (finite, converged, not separated), otherwise both bounds are `NA`
with `result@diagnostics$interval_status = "bootstrap_incomplete"`. It
models uncertainty under the specified model; it does not correct
misspecification. Calibration is limited to the documented simulation
cells (see NEWS); it does not establish general nominal coverage.

`method = "mbco"` returns a Model-Based Constrained Optimization
interval (Tofighi & Kelley, 2020): a likelihood-ratio interval for P_med
and for the indirect effect `a*b`, obtained by inverting the
constrained-likelihood test rather than by resampling. It is
deterministic (no `n_boot`, no `seed`) and supports a Gaussian outcome
and mediator, with covariates, and any treatment contrast
`x_ref != x_value`. Use bootstrap methods for binary responses with
logit or probit links. Other families and links are unsupported.

For single-mediator `method = "mbco"`, `converged` requires two verified
**P_med** LR endpoints and no detected re-entry on the scan. It does not
establish coverage calibration. The indirect-effect interval is reported
separately. It is `NA` when its two calculations disagree or cannot be
done, and `@diagnostics$ie$reason` then says why; check `ie_ci_lower` /
`ie_ci_upper` directly. Both intervals are `NA` when the residuals are
only rounding error (a perfect fit).

**Composite null.** MBCO inverts profile likelihood-ratio tests over
candidate values of P_med. For a nonzero contrast, the test of P_med =
0.5 uses the union null a = 0 or b = 0 in an additive model and a = 0 or
`theta_M(h) = 0` at the outcome-model treatment level `h` with an
interaction; because MBCO centers the interaction column at `h`, its
second branch statistic tests `theta_M(h) = 0`. At the double null a = b
= 0, the profile LR at P_med = 0.5 is the minimum of the two branch
statistics, so the chi-square(1) interval is conservative: in the
package's additive Gaussian calibration simulations, coverage was 0.997
to 0.998 at the 95% level, and about 0.994 near the origin. These values
were not re-estimated for the interaction model.
`@diagnostics$pmed$branch_lr` holds the LR statistics for a = 0 and for
the mediator branch (b = 0 in an additive model, theta_M(h) = b + d\*h =
0 with an `X:M` term). `@diagnostics$pmed$near_double_null` is `TRUE`
when both branch LR statistics are finite and strictly below the
chi-square(1) cutoff of the interval (neither path individually
significant), and [`print()`](https://rdrr.io/r/base/print.html) then
adds a note. The flag describes the fitted data; it does not establish
coverage for an individual fit. In the same simulations the minimum
observed coverage on the tested lattice was 0.9415, which is not a
uniform coverage guarantee, and the interval remained conservative until
one path was about 4 standard errors from zero, so the flag can be
`FALSE` in conservative configurations.

## Examples

``` r
# Toy example: Simple mediation model
# Generate data where X affects Y through M
set.seed(123)
n <- 100
data <- data.frame(
  X = rnorm(n),
  C = rnorm(n)
)
data$M <- 0.5 * data$X + 0.3 * data$C + rnorm(n, sd = 0.5)
data$Y <- 0.4 * data$M + 0.2 * data$X + 0.2 * data$C + rnorm(n, sd = 0.5)

# Compute P_med using plugin estimator (fast, no CI)
result_plugin <- pmed(
  Y ~ X + M + C,
  formula_m = M ~ X + C,
  data = data,
  treatment = "X",
  mediator = "M",
  method = "plugin"
)
print(result_plugin)
#> 
#> P_med: Probability of Mediated Shift
#> ====================================
#> 
#> Estimate: 0.574 
#> 
#> Product of Coefficients (fitted scales):
#> Estimate: 0.148 
#> 
#> Inference: plugin 
#> 
#> Treatment contrast: X = 1 vs. X* = 0 
#> 
#> Interpretation:
#>   Compare Y(1, M(1)) with Y(1, M(0)).
#>   P_med = P(first outcome is higher) + 0.5 * P(tie).
#> 

# \donttest{
# With parametric bootstrap for confidence intervals
result_boot <- pmed(
  Y ~ X + M + C,
  formula_m = M ~ X + C,
  data = data,
  treatment = "X",
  mediator = "M",
  method = "parametric_bootstrap",
  n_boot = 200,  # Use more (e.g., 1000+) in practice
  seed = 456
)
print(result_boot)
#> 
#> P_med: Probability of Mediated Shift
#> ====================================
#> 
#> Estimate: 0.574 
#> 95% CI: [ 0.532 ,  0.618 ]
#> 
#> Product of Coefficients (fitted scales):
#> Estimate: 0.147 
#> 95% CI: [ 0.0629 ,  0.249 ]
#> 
#> Inference: parametric_bootstrap 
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
