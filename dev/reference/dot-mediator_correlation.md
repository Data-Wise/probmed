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

.design_qr(d, X = d$X)

.with_fitted_rank(designs, extract)

.fit_design(fm)
```

## Arguments

- designs:

  One list per mediator model, from `.fit_design()`: the design `X`, the
  mediator `y` and the names of the `rows`.

- distinct:

  Number of distinct rows in a resample. A model needs at least 3 more
  of them than its rank; otherwise its residuals can be rounding noise.

- d:

  One element of `designs`. `tol` is the tolerance of its rank, `1e-7`
  as in [`lm()`](https://rdrr.io/r/stats/lm.html) when it has none.

- X:

  A matrix; the design by default.

- extract:

  A
  [`medfit::ParallelMediationData`](https://data-wise.github.io/medfit/reference/ParallelMediationData.html).

- fm:

  An [`lm()`](https://rdrr.io/r/stats/lm.html) fit.

## Value

A list with the correlation matrix `r` (`NaN` where it is undefined),
the matrix `shared` of the traces, its smallest entry `nu`, and an
orthonormal basis of each design in `bases`; `NULL` when the models use
different rows.

## Details

`.with_fitted_rank()` gives each design the tolerance at which it has as
many coefficients as the fit.
[`glm()`](https://rdrr.io/r/stats/glm.html) keeps columns that
[`lm()`](https://rdrr.io/r/stats/lm.html) and
[`qr()`](https://rdrr.io/r/base/qr.html) leave out, such as a timestamp
with its large mean; without them the residuals are others. `NULL` when
neither tolerance does.
