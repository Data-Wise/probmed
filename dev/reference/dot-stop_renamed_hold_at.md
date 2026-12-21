# Stop on the pre-release argument name `hold_at`

`hold_at` was renamed `outcome_treatment` before release 0.7.0. Passed
through `...` it would otherwise be ignored without notice.

## Usage

``` r
.stop_renamed_hold_at(dot_names)
```

## Arguments

- dot_names:

  [`...names()`](https://rdrr.io/r/base/dots.html) of the caller.
