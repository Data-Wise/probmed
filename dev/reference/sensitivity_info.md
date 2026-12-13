# Describe a Sensitivity Result

Returns one catalog row for the result. The display columns list each
distinct source and label once per mechanism, in catalog order. The
labels are bundled with the package. Mechanisms without labels display
their key alone. Use the original keys for filtering.

For `residual_correlation`, A1(ii) concerns mediator-outcome
exchangeability within treatment arms and A2 concerns cross-world
independence. These are related assumptions. The analysis varies one
parameter, `rho`, to explore unmeasured mediator-outcome confounding.

## Usage

``` r
sensitivity_info(x)
```

## Arguments

- x:

  A
  [PmedSensitivity](https://data-wise.github.io/probmed/dev/reference/PmedSensitivity.md),
  a
  [PmedProbabilitySensitivity](https://data-wise.github.io/probmed/dev/reference/PmedProbabilitySensitivity.md),
  or the data frame returned by
  [`incr_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/incr_sensitivity.md).

## Value

A one-row data frame with the columns of
[`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md)
plus `estimand_label`, `relaxes_display` and `held_display`. An error,
never a guess, if `x` is not a sensitivity result or lost its class (the
data frame of
[`incr_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/incr_sensitivity.md)
loses it through [`merge()`](https://rdrr.io/r/base/merge.html),
[`transform()`](https://rdrr.io/r/base/transform.html) and
[`as.data.frame()`](https://rdrr.io/r/base/as.data.frame.html)).

## See also

[`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md)

Other sensitivity analyses:
[`incr_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/incr_sensitivity.md),
[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md),
[`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md),
[`probmed-sensitivity`](https://data-wise.github.io/probmed/dev/reference/probmed-sensitivity.md),
[`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md)

## Examples

``` r
sensitivity_info(pmed_sensitivity(indirect = 0.3, total = 0.5))
#>                 id              fun method package    status    estimand
#> 1 pmed_sensitivity pmed_sensitivity   <NA> probmed available ratio_share
#>      applies_to          relaxes held parameter                 domain
#> 1 ward_residual unmodeled_offset <NA>         b real (numerator units)
#>   null_value null_returns              outputs evidence_kind offset_model
#> 1          0        ratio tipping;trace;evalue      scenario         TRUE
#>         estimand_label  relaxes_display held_display
#> 1 indirect/total ratio unmodeled_offset         <NA>
```
