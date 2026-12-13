# Plot a probability-sensitivity result

Base-graphics plots of a
[PmedProbabilitySensitivity](https://data-wise.github.io/probmed/dev/reference/PmedProbabilitySensitivity.md)
object. `"trace"` shows `P_med` against `rho` (Method 1) or against each
cross-world correlation with the other held at 0 (Method 2); `"contour"`
shows the `rho_m` by `rho_y` surface (Method 2, complete rectangular
grid); `"range"` compares the attainable and evaluated ranges, including
class A for Method 2. Open markers denote unattained endpoints. Every
plot marks the stored threshold, the neutral probability 0.5 and the
independence reference, and states that the ranges are sensitivity
ranges, not sampling uncertainty. A Method 2 trace draws the two axis
slices (one correlation varied, the other 0) whatever `scenarios` were
supplied, and marks where those curves cross the threshold.

## Usage

``` r
## S7 method for class <probmed::PmedProbabilitySensitivity>
plot(x, type = c("trace", "contour", "range"), ...)
```

## Arguments

- x:

  A
  [PmedProbabilitySensitivity](https://data-wise.github.io/probmed/dev/reference/PmedProbabilitySensitivity.md)
  object.

- type:

  One of `"trace"` (default), `"contour"`, `"range"`.

- ...:

  Unused.

## Value

`x`, invisibly.
