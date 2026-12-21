# Reject structures a formula would fit but the core cannot represent

Called by the formula method before any model is fitted. The literal
labels `X:M` or `M:X` (treatment and mediator) are accepted on the
outcome side only, and only for a Gaussian (identity) mediator and
outcome; the mediator formula still rejects every interaction. Covariate
interactions and transformed treatment/mediator terms stay unsupported.

## Usage

``` r
.check_supported_formulas(
  formula_y,
  formula_m,
  treatment,
  mediator,
  family_y = stats::gaussian(),
  family_m = stats::gaussian()
)
```
