# Attainable range of Method 2 on the probability scale

`mu > 0`: `[Phi(mu / (2 sqrt(b^2 sM^2 + s^2))), 1]`; `mu < 0` the mirror
image; `mu = 0` flat at 0.5. Both ends are attained (the upper end at
the degenerate corner under the tie rule), so both flags are `TRUE`. For
`lower = TRUE`, evaluate the opposite normal tail directly.

## Usage

``` r
.pps_m2_range(a, b, sM, s, Delta, lower = FALSE)
```
