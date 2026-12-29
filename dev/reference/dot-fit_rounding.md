# Rounding error of the fitted values, relative to the standard error of their mean

The largest term of the linear predictor is rounded at about 2e-16 of
its size. That reaches the coefficients when a term is very large next
to the residual standard deviation, as with an outcome whose mean is
1e15.

## Usage

``` r
.fit_rounding(X, beta, sigma)
```
