# Roots of `P(rho) = t` (data frame with `rho`, `crosses`)

Level 0.5 (`z_t` exactly 0) uses only the closed-form `rho*`. Other
levels solve the squared equation, a quadratic in `u`, with the sign
filter, the linear fallback for `A = 0`, a discriminant tolerance, and
verification of every candidate on the z scale at the reported `rho`.
Roots whose correlation rounds to +/-1 are omitted. A tangent root
(discriminant zero to rounding error) is reported once with
`crosses = FALSE`; two distinct roots, however close, are both reported
with `crosses = TRUE`. `lower = TRUE` targets `1 - P = t`, using
`z_t = -qnorm(t)` (never `1 - t`). `crosses` is `FALSE` for tangent
roots.

## Usage

``` r
.pps_m1_roots(t, a, b, sM, s, Delta, lower = FALSE)
```
