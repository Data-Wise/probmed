# Center the X:M column of the outcome design at the held level (#192)

For an extract carrying the `probmed_xm` marker, replaces the
interaction column of `Dy_full` (checked to equal `X * M`) with
`(X - h) * M`, where `h` is the held level of this call's contrast, and
refits by [`lm.fit()`](https://rdrr.io/r/stats/lmfit.html) (the
reproducibility check of
[`.mbco_free_fit()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_free_fit.md)
ran on the uncentered design and would reject the changed M
coefficient). The M coefficient is then `theta_M(h)`, and `se` follows
the same `chol2inv` path as
[`.mbco_free_fit()`](https://data-wise.github.io/probmed/dev/reference/dot-mbco_free_fit.md).
Returns `fy` with `design = Dy_full` unchanged for an additive extract.

## Usage

``` r
.mbco_center_xm(Dy_full, Y, extract, x_ref, x_value, fy)
```
