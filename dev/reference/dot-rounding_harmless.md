# Is the rounding error too small to reach P_med?

In a perfect fit the residual standard deviation is near 0, so
[`.fit_rounding()`](https://data-wise.github.io/probmed/dev/reference/dot-fit_rounding.md)
is large although the path is right. The error is harmless when what it
does to the outcome is small next to `spread`: below 1e-8 through the
fitted values, and below 1e-6 through each path of the equation, that
is, through `a * b` times the contrast and through the mediator's part
of the spread. How much a predictor that nearly repeats the path's
column magnifies the error is counted.

## Usage

``` r
.rounding_harmless(eq)
```

## Arguments

- eq:

  An element of
  [`.equation_designs()`](https://data-wise.github.io/probmed/dev/reference/dot-equation_designs.md).
