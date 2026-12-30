# Correlation of the mediators' residuals

The covariance of the errors of models `i` and `j` is estimated by
`e_i'e_j / tr(P_i P_j)`, with the residuals and the residual projection
of each model. With the same covariates the divisor is the residual
degrees of freedom. With different ones it is smaller, because two sets
of residuals share only a part of them. A covariate that one model
leaves out stays in the residuals of that model, where it belongs. (One
regression of all mediators on all covariates together would take it
out.) The matrix need not be positive semidefinite in small samples;
then the negative eigenvalues become 0.

## Usage

``` r
.mediator_correlation(designs, distinct = length(designs[[1L]]$rows))

.fit_design(fm)
```

## Arguments

- designs:

  One list per mediator model, from `.fit_design()`: the design `X`, the
  mediator `y` and the names of the `rows`.

- distinct:

  Number of distinct rows in a resample. A model needs at least 3 more
  of them than its rank; otherwise its residuals can be rounding noise.

- fm:

  An [`lm()`](https://rdrr.io/r/stats/lm.html) fit.

## Value

A list with the correlation matrix `r` (`NaN` where it is undefined),
the matrix `shared` of the traces, its smallest entry `nu`, and an
orthonormal basis of each design in `bases`; `NULL` when the models use
different rows.
