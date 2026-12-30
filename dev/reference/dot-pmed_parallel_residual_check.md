# Record how the mediator residuals were treated, and warn where they were taken as independent

`"mbco"` assumes independent residuals. It warns when P_med with the
observed correlation differs by more than 0.01, and when its interval is
probably too narrow. Every method warns when the covariance is not
available
([`.parallel_covariance()`](https://data-wise.github.io/probmed/dev/reference/dot-parallel_covariance.md)):
then all assume independence (GitHub \#247). The default method warns
when it keeps the robust standard errors of an SEM.

## Usage

``` r
.pmed_parallel_residual_check(
  res,
  extract,
  x_ref,
  x_value,
  covariance = .parallel_covariance(extract)
)

.robust_se_warning()
```

## Arguments

- covariance:

  From
  [`.parallel_covariance()`](https://data-wise.github.io/probmed/dev/reference/dot-parallel_covariance.md).
