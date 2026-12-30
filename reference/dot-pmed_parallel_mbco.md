# MBCO confidence interval for parallel joint P_med (Gaussian).

Likelihood-ratio inversion (Tofighi & Kelley, 2020) for the joint
parallel estimand and for the total indirect effect `sum(a*b)`. Each
limit comes from a search that rules out every accepted value beyond it,
or is withheld (`.pl_limits()`, \#248). The estimates use the residual
variances of [`lm()`](https://rdrr.io/r/stats/lm.html), the limits those
of maximum likelihood. Gaussian outcome and mediators only.

## Usage

``` r
.pmed_parallel_mbco(extract, x_ref, x_value, ci_level = 0.95, ...)
```
