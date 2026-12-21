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
  hold_at = c("x_value", "x_ref"),
  ...
)
```

## Arguments

- object:

  Formula for outcome model (Y ~ X + M + C)

- formula_m:

  Formula for mediator model (M ~ X + C)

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

- hold_at:

  Which treatment level is held for both potential outcomes when the
  outcome model has a treatment-by-mediator term: `"x_value"` (default,
  Definition 1) or `"x_ref"`. It has no effect without that term. For a
  marked extract passed again (`pmed(result@source_extract)`) an
  unsupplied `hold_at` repeats the earlier rule and a supplied one
  replaces it.

- ...:

  Additional arguments

## Value

PmedResult object

## Details

**Treatment-by-mediator interaction (`X:M`).** For a Gaussian mediator
and outcome the outcome formula may contain the term `X:M` (or `M:X`;
`Y ~ M * X` works). The mediator slope is then `theta_M(h) = b + d * h`
at the held treatment level `h`, and
`P_med(h) = Phi(a * (x_value - x_ref) * theta_M(h) / sqrt(2 * (theta_M(h)^2 * sigma_M^2 + sigma_Y^2)))`.
`@diagnostics$held_at` records `h`, `ie_estimate` is `a * theta_M(h)`,
and a continuous treatment or a general contrast `x_value - x_ref`
extends the binary-treatment result in the manuscript. Covariate
interactions, transformed treatment or mediator terms, weighted fits,
binary models and parallel mediators with an interaction are not
supported. The term works with every method: `"plugin"`,
`"parametric_bootstrap"`, `"nonparametric_bootstrap"`, `"mbco"` and
`"model_bootstrap"`. A mediator or outcome that is not numeric or has
two or fewer distinct values (for example a linear-probability fit of a
0/1 variable) stops (GitHub \#192). With the interaction, `"mbco"`
re-centers the interaction column at `h` as `(X - h) * M`, so the
outcome M coefficient is `theta_M(h)`, and `"model_bootstrap"` refreshes
the interaction column for each draw.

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
and scan resolution are in `result@diagnostics`. Verified roots use
tolerance at most 1e-9. The bounded-domain scan has spacing at most half
the outward-search step and can miss narrower components; it does not
prove global connectedness. Detected disconnected sets or failed
profiles return missing interval bounds. Domain-truncated bounds remain
diagnostic bounds and are not verified LR endpoints.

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
separately and may be `NA` on a degenerate design (e.g. a non-finite
delta-method scale for `a*b`) even when the P_med interval converges;
check `ie_ci_lower` / `ie_ci_upper` directly.

**Composite null.** No mediation is the union of a = 0 and b = 0. (With
a treatment-by-mediator term the null is the union of a = 0 and
`theta_M(h) = 0` at the held level `h`: MBCO centers the interaction
column at `h`, so `branch_lr` holds the LR statistics for a = 0 and for
`theta_M(h) = 0`, and `near_double_null` means a = theta_M(h) = 0.) At
the double null a = b = 0, the profile LR at P_med = 0.5 is the minimum
of the two branch statistics, so the chi-square(1) interval is
conservative: calibration coverage was 0.997 to 0.998 at the 95% level,
and about 0.994 near the origin. `@diagnostics$pmed$branch_lr` holds the
LR statistics for a = 0 and for the mediator branch (b = 0 in an
additive model, theta_M(h) = b + d\*h = 0 with an `X:M` term).
`@diagnostics$pmed$near_double_null` is `TRUE` when both are below the
cutoff (neither path individually significant), and
[`print()`](https://rdrr.io/r/base/print.html) then notes that the
interval is conservative. Minimum observed coverage on the tested
lattice was 0.9415, not a uniform coverage guarantee. It stays
conservative until one path is about 4 standard errors from zero, so a
single null with a weak other path is conservative too, and the flag can
be `FALSE` there.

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
