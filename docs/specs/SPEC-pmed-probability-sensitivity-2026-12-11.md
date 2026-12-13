# Probability sensitivity interface

`pmed_probability_sensitivity()` evaluates scenarios for an additive model
with a single Gaussian mediator and a Gaussian outcome. It reports the
tie-adjusted probability of mediated shift.

## Inputs

Use an unweighted model without a treatment-by-mediator interaction.
A `PmedResult` supplies the treatment contrast. For `medfit::MediationData`,
set `x_ref` and `x_value` if the defaults of 0 and 1 do not apply.

- For `residual_correlation`, supply `rho` values strictly between -1 and 1.
- For `gaussian_cross_world`, supply a `scenarios` data frame with numeric
  columns `rho_m` and `rho_y`. Both allow values from -1 to 1 inclusive.

Use only the grid argument for the selected method. Set `held_arm` to 0
for the reference arm or 1 for the comparison arm. Set `outcome_order` to
`"higher"` or `"lower"` to specify the favorable direction.

## Reading the result

The evaluated range summarizes the supplied grid. The attainable range
covers the selected method's full parameter domain. Check the endpoint
flags before interpreting a boundary value. These ranges describe
sensitivity to assumptions and do not measure sampling uncertainty.

Use `threshold` to select a probability strictly between 0 and 1 for
crossings and plots. The default is 0.5.

See `?pmed_probability_sensitivity` for the complete return value and
examples. The implementation is in `R/sensitivity-probability.R` and
the interface tests are in `tests/testthat/test-sensitivity-probability.R`.
