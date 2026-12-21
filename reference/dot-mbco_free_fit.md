# OLS fit of `response` on a rebuilt design, checked against the extract

Returns the coefficients, the residual sum of squares and coefficient
standard errors computed with n - p residual degrees of freedom. Stops
when the design is rank deficient, when a design column has no
coefficient in the extract (every column for stats-sourced extracts; the
treatment and mediator paths otherwise), or when the refit coefficients
differ from the extract's by more than 1e-6 (relative above 1) or the
residual variance lies outside the interval from rss / n to rss / (n -
p), widened by a relative 1e-3.

## Usage

``` r
.mbco_free_fit(D, response, extract, prefix, side, sigma_given)
```
