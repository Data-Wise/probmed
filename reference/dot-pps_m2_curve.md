# Level-`t` curve of Method 2: `rho_y` as a function of `rho_m`

Requires `mu != 0` and `sign(mu) = sign(z_t)` with `z_t = qnorm(t)`
(`-qnorm(t)` for `lower`; never `1 - t`); then `v = (mu / z_t)^2` is
solved for `rho_y` along each `rho_m`. The sign condition comes first
because `v = (mu / z_t)^2` alone also solves level `1 - t`. Solutions
outside `[-1, 1]` by more than rounding (1e-12) are `NA`; the rest are
clamped and each reported point is verified on the z scale. Returns
`list(status, curve)` with `status` one of `"curve"`, `"empty"` (no
level set) or `"whole_domain"` (`mu = 0` at level 0.5).

## Usage

``` r
.pps_m2_curve(t, rho_m, a, b, sM, s, Delta, lower = FALSE)
```
