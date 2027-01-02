# Parametric bootstrap for parallel joint P_med.

Draws the structural coefficient block `(a_1..a_k, b_1..b_k)` from
`N(estimates, V)` and evaluates the closed-form kernel per draw. `V`
comes from
[`.parallel_covariance()`](https://data-wise.github.io/probmed/dev/reference/dot-parallel_covariance.md).
The residual variances are drawn too
([`.draw_mediator_variance()`](https://data-wise.github.io/probmed/dev/reference/dot-draw_mediator_variance.md)),
because P_med of a strong effect depends on them about as much as on the
paths. With a stated covariance of 0 the matrix has zeros between the
mediators, except for an SEM with robust or bootstrap standard errors,
and each variance gets its own draw
([`.residual_sd_plan()`](https://data-wise.github.io/probmed/dev/reference/residual-sd.md)).
An SEM that least squares does not reproduce keeps its own matrix, and
with medfit's record of the variances they are drawn from it together
with the paths
([`.recorded_positions()`](https://data-wise.github.io/probmed/dev/reference/residual-sd.md),
[`.draw_recorded_variance()`](https://data-wise.github.io/probmed/dev/reference/residual-sd.md)).
Without a covariance, the draws use the extract's matrix, independent
residuals and fixed variances, as in 0.12.0.

## Usage

``` r
.pmed_parallel_parametric_boot(
  extract,
  x_ref,
  x_value,
  n_boot,
  ci_level,
  seed,
  ...,
  covariance = NULL
)
```
