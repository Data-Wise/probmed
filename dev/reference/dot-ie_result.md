# MBCO limits of the indirect effect from the likelihood region (#248)

With the variances and nuisance terms profiled out, -2 times the log
likelihood ratio is `n * (log1p((x - u)^2) + log1p((y - v)^2))` for the
paths `x` and `y` in units of `sqrt(n)` times their maximum-likelihood
standard errors, with estimates `u` and `v`. It rises along every ray
from the estimate, so the accepted indirect effects are one interval.
For a target `p = x * y` other than 0 the smallest ratio is at a real
root of a quartic (van Giersbergen, 2014); for 0 it is at `x = 0` or
`y = 0`. Each limit is the only root on its side.

## Usage

``` r
.ie_result(bounds = NULL, reason = NA_character_)

.ie_lr_min(p, u, v, n)

.mbco_ie_limits(prep, crit)

.ie_try(expr)
```
