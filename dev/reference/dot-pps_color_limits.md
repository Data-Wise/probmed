# Color limits of the contour plot and the note that explains them

With the default grid one corner has `P_med` 1 or 0. On the full scale
90% of the cells would then look alike, so the scale follows the bulk of
the values.

## Usage

``` r
.pps_color_limits(z, reference)
```

## Arguments

- z:

  Matrix of `P_med`, all on one side of 0.5.

- reference:

  `P_med` at independence.

## Value

A list: `limits`, and `note` (empty for a zero effect).
