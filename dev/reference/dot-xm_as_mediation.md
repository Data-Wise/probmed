# Convert a `medfit::InteractionMediationData` into a marked extract

Keeps the raw coefficients (including the mediator slope `y_M` and the
interaction coefficient), drops the derived entries and their `vcov`
rows, sets Gaussian families and attaches the `probmed_xm` marker. It
does not set `probmed_design`: a bare extract rebuilds its design from
the data.

## Usage

``` r
.xm_as_mediation(ix, outcome_treatment = "x_value", verified = FALSE)
```

## Arguments

- ix:

  A
  [`medfit::InteractionMediationData`](https://data-wise.github.io/medfit/reference/InteractionMediationData.html).

- outcome_treatment:

  `"x_value"` or `"x_ref"`.

- verified:

  `TRUE` when the caller fitted both models itself without weights or
  offsets (the formula method); otherwise the extract must be reproduced
  by an unweighted refit from its stored data.
