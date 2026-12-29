# Orthonormal basis of the columns of a design, with the rounding error of each direction

With an intercept, a value near its mean is first subtracted from every
other column. That does not change the space, is exact for ties, and
removes most of the rounding error of a mean far from 0. The columns are
then taken in order of what the earlier ones leave of them, so the
uncertain directions come last.

## Usage

``` r
.separation_basis(X)
```

## Value

A list with `Q` and `error`, one value per column of `Q`.
