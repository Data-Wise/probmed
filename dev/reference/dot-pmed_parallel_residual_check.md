# Record how the mediator residuals were treated, and warn where they were taken as independent

`"mbco"` assumes independent residuals. It warns when P_med with the
observed correlation differs by more than 0.01, and when its interval is
probably too narrow. Every method warns when the covariance is not
available
([`.parallel_covariance()`](https://data-wise.github.io/probmed/dev/reference/dot-parallel_covariance.md)):
then all assume independence (GitHub \#247). The default method warns
when it keeps the robust standard errors of an SEM. With a stated 0
every method takes them as independent, and warns when P_med with the
observed correlation differs by more than 0.01: a wrong 0 costs much
(80% coverage at a correlation of .5).

## Usage

``` r
.pmed_parallel_residual_check(
  res,
  extract,
  x_ref,
  x_value,
  covariance = .parallel_covariance(extract),
  stated = NULL
)

.robust_se_warning(stated = FALSE)
```

## Arguments

- covariance:

  From
  [`.parallel_covariance()`](https://data-wise.github.io/probmed/dev/reference/dot-parallel_covariance.md).

- stated:

  From
  [`.stated_covariance()`](https://data-wise.github.io/probmed/dev/reference/dot-stated_zero_covariance.md),
  or `NULL` without a stated 0.
