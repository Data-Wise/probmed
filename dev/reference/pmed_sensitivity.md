# Additive Bias Sensitivity for an Indirect-to-Total Ratio

For a mean-based proportion mediated, this function adds a specified
bias `b` to the indirect effect while holding the total effect fixed. It
reports `(indirect + b) / total` over the bias grid and the bias needed
to make the indirect effect zero or bring the ratio to a user-specified
threshold.

## Usage

``` r
pmed_sensitivity(
  object = NULL,
  indirect = NULL,
  total = NULL,
  bias_grid = NULL,
  threshold = NA_real_,
  evalue = FALSE,
  se = NA_real_,
  scale = NA_character_,
  ...
)
```

## Arguments

- object:

  An object exposing indirect and total effect components. Ignored if
  both `indirect` and `total` are supplied directly.

- indirect, total:

  Numeric: supply the components directly instead of (or to override)
  extraction from `object`.

- bias_grid:

  Numeric: numerator biases `b` to evaluate. Default spans
  `+/- |indirect|` on an 11-point grid.

- threshold:

  Numeric or `NA`: a ratio value whose tipping bias to report (e.g. `0`
  to ask "how much bias makes the share vanish"). Default `NA` (skip).

- evalue:

  Logical: also compute an EValue E-value summary if the package is
  installed (default `FALSE`). Requires log risk-ratio components and
  `scale = "log_rr"`.

- se:

  Numeric or `NA`: standard error of `indirect`, used only for the
  E-value CI bound when `evalue = TRUE`.

- scale:

  Character: label for the `P_med` scale (free text), except that
  `"log_rr"` declares log risk-ratio components, which `evalue = TRUE`
  requires.

- ...:

  Unused.

## Value

A
[PmedSensitivity](https://data-wise.github.io/probmed/dev/reference/PmedSensitivity.md)
object.

## Details

The additive bias model applies to a mean-based indirect-to-total ratio
supplied as components. Bias `b` is an additive shift in numerator
units. It does not specify a confounding model. `tipping_indirect` is
the bias that brings the indirect effect to zero. `tipping_threshold` is
the bias that brings the ratio to `threshold`. For an indirect effect of
0.30 and a total effect of 0.50, the biases are -0.30 for a zero
indirect effect and -0.05 for a ratio of 0.50.

To explore unmeasured mediator-outcome confounding for the tie-adjusted
probability from
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md),
use
[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
with `method = "residual_correlation"`. A crossing there gives the
unitless residual correlation `rho` at which the probability reaches its
target. See
[probmed-sensitivity](https://data-wise.github.io/probmed/dev/reference/probmed-sensitivity.md).

The optional E-value summary (`evalue = TRUE`) applies only when
`indirect` is a log risk ratio: pass log risk ratios and
`scale = "log_rr"`. A mean difference has no E-value, because the figure
changes with the measurement units, so the call stops otherwise. It
needs the EValue package (Suggests).

## See also

Other sensitivity analyses:
[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md),
[`probmed-sensitivity`](https://data-wise.github.io/probmed/dev/reference/probmed-sensitivity.md),
[`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md),
[`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)

## Examples

``` r
## From mean-based effect components:
pmed_sensitivity(indirect = 0.30, total = 0.50, threshold = 0.50)
#> Indirect-to-total ratio: additive numerator-offset sensitivity
#>   Estimand: indirect/total ratio | Relaxes: unmodeled_offset; no explicit confounding model
#>   Ratio = 0.600  (indirect=0.300 / total=0.500)
#>   Tipping bias (indirect -> 0): b = -0.300
#>   Tipping bias (ratio -> 0.500): b = -0.050
#>   Ratio over bias grid (b in numerator units) [-0.300, 0.300]: [0.000, 1.200]
```
