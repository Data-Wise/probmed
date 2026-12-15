# Attainable range of Method 1 on the probability scale

`z(u)` has one attained extremum `E` (at `u = -s / beta`) and two
non-attained limits `+/- |a Delta| / (2 sM)` as `|u| -> Inf`; for
`beta = 0` both ends are open limits. `a Delta = 0` is flat at 0.5.
Returns `lower`, `upper` and endpoint-inclusion flags; `lower = TRUE`
maps the range through `1 - P` and swaps the flags.

## Usage

``` r
.pps_m1_range(a, b, sM, s, Delta, lower = FALSE)
```
