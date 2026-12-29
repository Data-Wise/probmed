# Correlation matrix of coefficients, and their standard errors

A standard error of 0 divides by 1. `outer(se, se)` could overflow, so
rows and columns are divided in turn.

## Usage

``` r
.coef_correlation(Sigma)
```
