# Threshold line of the contour plot, cut at the border of the grid

The level set is the straight line `u + w = v` with
`u = 2 (b sM)^2 (1 - rho_m)`, `w = 2 s^2 (1 - rho_y)` and
`v = (a b Delta / z)^2`. The square loses the sign, so a line exists
only if `z` and `a b Delta` have the same sign; otherwise `v` belongs to
the level `1 - threshold`. The stored crossings have one point per
`rho_m` of the grid, which is too few for a steep line.

## Usage

``` r
.pps_threshold_line(x, xlim, ylim)
```

## Arguments

- x:

  A
  [PmedProbabilitySensitivity](https://data-wise.github.io/probmed/dev/reference/PmedProbabilitySensitivity.md)
  object of the cross-world method.

- xlim, ylim:

  Ranges of `rho_m` and `rho_y` in the grid.

## Value

A data frame `x`, `y`: two rows for a line, one if it meets the grid
only in a corner, none otherwise.
