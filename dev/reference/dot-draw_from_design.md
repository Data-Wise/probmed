# Draw coefficients from their normal distribution, through the weighted design

Each equation's coefficients are `estimate + R^-1 z`, with `R'R` the
information matrix at the estimates. This has the distribution of
[`.draw_coefs()`](https://data-wise.github.io/probmed/dev/reference/dot-draw_coefs.md),
but it keeps the linear predictors when the covariance matrix has lost
them.

## Usage

``` r
.draw_from_design(n, extract)
```

## Value

An n by p matrix with the names of the estimates.
