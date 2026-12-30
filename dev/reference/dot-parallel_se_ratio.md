# Standard error of the indirect effect with correlated mediator residuals, relative to the one of MBCO

Delta method. The covariance of the `a` paths of two mediators is that
of their errors times `w_i' w_j`, where `a_j = w_j' M_j`. MBCO takes it
as 0.

## Usage

``` r
.parallel_se_ratio(extract, covariance)
```

## Arguments

- extract:

  A
  [`medfit::ParallelMediationData`](https://data-wise.github.io/medfit/reference/ParallelMediationData.html).

- covariance:

  From
  [`.parallel_covariance()`](https://data-wise.github.io/probmed/dev/reference/dot-parallel_covariance.md).

## Value

`ratio` of the standard errors, and `z`: the added variance divided by
its standard deviation when the errors are independent, so that chance
correlations do not count. The paths count as fixed in it, so a cutoff
for `z` is a rule of thumb. `NA` when they cannot be computed.
