# One draw of the model-based response bootstrap

Simulates `M*` from the fitted mediator model, assigns it into the
outcome design, refreshes the interaction column `label` (`X:M` or
`M:X`, `NULL` when additive) from `M*`, computes the outcome linear
predictor `eta_y` with the fitted (raw) outcome coefficients, simulates
`Y*`, checks separation and refits both equations on the same rows. The
RNG calls are those of the loop in
[`.pmed_model_boot()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_model_boot.md),
in the same order. The refresh must come before `eta_y`: one `dy` feeds
both the simulation and the refit, so a stale column is self-consistent
and invisible in the estimates (#192).

## Usage

``` r
.mb_draw(
  design,
  co,
  eta_m,
  sigma_m,
  sigma_y,
  family_m,
  family_y,
  tx,
  med,
  label = NULL
)
```

## Value

`list(coef_m, coef_y, dy, eta_y, sigma_m_hat, sigma_y_hat, reason)`: the
refit coefficients, the outcome design used for this draw, its linear
predictor, the refit residual SDs (`NA` for a non-Gaussian equation),
and `reason`, `NA` for a usable draw or the failure the loop records.
