# Attach the natural indirect effect to a finished result (#191)

Called once, where
[`.pmed_compute()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_compute.md)
and
[`.pmed_compute_parallel()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_compute_parallel.md)
return, so after every stop. Draws no random numbers and changes no
other property. Gaussian models: the stored indirect effect (estimate,
draws and bounds) times the contrast. Binary models: from the draws in
`nie_boot_estimates` and the formula at the fit. `diagnostics$nie`
records why an interval is missing.

## Usage

``` r
.attach_nie(res, extract, x_ref, x_value)

.nie_fit(extract, x_ref, x_value)
```

## Arguments

- res:

  A
  [PmedResult](https://data-wise.github.io/probmed/dev/reference/PmedResult.md)
  of this call.

- extract:

  The extract it was computed from.

- x_ref, x_value:

  The contrast.
