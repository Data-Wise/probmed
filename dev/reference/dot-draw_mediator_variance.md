# Draw the outcome's variance through the mediators' residuals, `b' Omega b`

`Omega` is drawn from the distribution of its own estimate, for Gaussian
errors with the estimated covariance. With the same covariates in every
model that is a Wishart matrix over its degrees of freedom `nu`. Each
draw has its own, independent of its `b`, so `b' Omega b` is its
estimate times a chi-square variable over `nu`.

## Usage

``` r
.draw_mediator_variance(b, sigma_m, covariance)
```

## Arguments

- b:

  Matrix of drawn `b` paths, one row for each draw.

- sigma_m:

  Residual SDs of the mediators.

- covariance:

  From
  [`.parallel_covariance()`](https://data-wise.github.io/probmed/dev/reference/dot-parallel_covariance.md).

## Value

A vector, one value for each row of `b`.

## Details

With different covariates the entries of `Omega` have different
divisors, and no single number of degrees of freedom fits: when paths of
opposite sign cancel most of the variance, the uncertainty is much
larger. Then new errors are drawn and projected as the residuals were.
Only the space that the designs span needs that; outside it all
projections agree, and the cross products are a Wishart matrix.
