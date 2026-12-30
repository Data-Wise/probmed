# Assemble a bootstrap `PmedResult` (shared by both parallel bootstraps).

Follows the single-mediator completion rule: a draw is valid when its
fits and estimates are finite, and the percentile interval is reported
only when at least 99% of the requested draws are valid. Otherwise the
bounds are `NA`, `converged` is `FALSE`, and the point estimate is the
plugin value, because failed resamples can select a biased subset of the
draws. `reasons` holds one of `"ok"`, `"fit_error"`, `"rank_loss"` or
`"nonfinite"` per draw.

## Usage

``` r
.pmed_parallel_boot_result(
  boot_estimates,
  ie_boot_estimates,
  reasons,
  ci_level,
  n_boot,
  method,
  x_ref,
  x_value,
  extract,
  covariance = NULL
)
```
