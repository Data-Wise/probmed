# Nonparametric Bootstrap for P_med

Resamples rows and refits both equations. A draw is valid only when both
refits run without error, converge, keep full rank, and give finite
coefficients, scales and estimate; binary draws also need a completed,
negative separation check. Incomplete runs use the original plug-in
estimate; the interval is reported only when at least 99% of the
requested draws are valid (otherwise `NA` bounds, `converged = FALSE`).

## Usage

``` r
.pmed_nonparametric_boot(
  extract,
  x_ref,
  x_value,
  n_boot,
  ci_level,
  seed,
  n_sim = 10000,
  evaluator = "exact",
  ...
)
```
