# Plot specification: everything `plot()` draws, as data

The drawing code only renders this list, so the tests can check the
threshold, ranges, curves and markers without inspecting pixels.

## Usage

``` r
.pps_plot_spec(x, type = c("trace", "contour", "range"))
```
