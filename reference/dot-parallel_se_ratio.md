# Standard error of the indirect effect with correlated mediator residuals, relative to the one a method uses

Delta method. The covariance of the `a` paths of two mediators is that
of their errors times `w_i' w_j`, where `a_j = w_j' M_j`. MBCO takes it
as 0, and so does the covariance matrix of an
[`lm()`](https://rdrr.io/r/stats/lm.html) extract. That of a lavaan fit
with `M1 ~~ M2` holds it already, so such a pair is left out here.

## Usage

``` r
.parallel_se_ratio(extract, fits, rows, r, method)
```

## Arguments

- extract:

  A
  [`medfit::ParallelMediationData`](https://data-wise.github.io/medfit/reference/ParallelMediationData.html).

- fits:

  The refitted mediator models.

- rows:

  Names of the rows that all of them kept.

- r:

  Correlation matrix of their residuals.

- method:

  `"mbco"` uses the standard errors of its own refits, every other
  method those of the extract.

## Value

`ratio` of the standard errors, and `z`: the added variance divided by
its standard deviation when the errors are independent, so that chance
correlations do not count. The paths count as fixed in it, so a cutoff
for `z` is a rule of thumb. `NA` when they cannot be computed, also when
two equations share too few degrees of freedom, and with robust standard
errors of an SEM.
