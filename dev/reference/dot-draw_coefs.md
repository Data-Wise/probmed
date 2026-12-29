# Draw coefficients from their normal distribution, on a common scale

[`MASS::mvrnorm()`](https://rdrr.io/pkg/MASS/man/mvrnorm.html) has a
rounding error relative to the largest variance, so on the unscaled
matrix it loses the small ones when the standard errors are very
different. It draws from the correlation matrix instead, with the same
number of random numbers.

## Usage

``` r
.draw_coefs(n, mu, Sigma)
```

## Value

An n by p matrix with the names of `mu`.
