# The medfit object of a plot, or `NULL` if the older drawing is needed

Only the call of medfit's class is guarded. A mistake in our own
conversion, or an error while drawing, must not end in the older
drawing.

## Usage

``` r
.pps_medfit_object(spec)
```

## Arguments

- spec:

  Result of
  [`.pps_plot_spec()`](https://data-wise.github.io/probmed/dev/reference/dot-pps_plot_spec.md).
