# Catalog of Sensitivity Analyses

A table of the sensitivity analyses of the mediationverse, one row each,
that says what the analysis **varies** (`relaxes`), what it **holds**
(`held`), which estimand it targets, which parameter and domain it uses,
what it returns at the null value, and what kind of evidence it gives
(`evidence_kind`). Use it to find the analysis for a mechanism or an
estimand. Analyses that do not exist yet appear with
`status = "none_yet"`; analyses in other packages appear with
`status = "external"`.

Use `relaxes = "residual_correlation"` to find the analysis of
unmeasured mediator-outcome confounding. Its parameter `rho` is the
correlation between the unobserved structural errors in the mediator and
outcome equations. The analyst supplies scenarios for `rho`. See
[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md).

Mechanism keys are names such as `residual_correlation` and
`cross_world_outcome`, not assumption numbers: the numbers belong to a
paper and collide across papers (see
[`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)
for the display aliases).

## Usage

``` r
sensitivity_catalog(relaxes = NULL, estimand = NULL)
```

## Arguments

- relaxes:

  `NULL` or one mechanism key: keep the rows that vary it.

- estimand:

  `NULL` or one estimand key (for example `"pmed_def1"`).

## Value

A data frame, one row per analysis, with columns `id`, `fun`, `method`,
`package`, `status` (`"available"`, `"delegated"`, `"none_yet"` or
`"external"`), `estimand`, `applies_to` (the estimand generics it
covers), `relaxes`, `held` (`;`-separated mechanism keys), `parameter`,
`domain`, `null_value`, `null_returns`, `outputs` (including
`class_a_range` for `gaussian_cross_world`), `evidence_kind`
(`"scenario"` or `"bounds"`) and `offset_model` (`TRUE` when the
analysis is an additive offset with no explicit confounding model).

## See also

[`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md),
[probmed-sensitivity](https://data-wise.github.io/probmed/dev/reference/probmed-sensitivity.md)

Other sensitivity analyses:
[`incr_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/incr_sensitivity.md),
[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md),
[`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md),
[`probmed-sensitivity`](https://data-wise.github.io/probmed/dev/reference/probmed-sensitivity.md),
[`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)

## Examples

``` r
sensitivity_catalog()
#>                                                  id
#> 1                                  pmed_sensitivity
#> 2 pmed_probability_sensitivity:residual_correlation
#> 3 pmed_probability_sensitivity:gaussian_cross_world
#> 4                                  incr_sensitivity
#> 5                               none_yet:sobol_pmed
#> 6                         none_yet:wasserstein_pmed
#> 7                         none_yet:rg_flow_contrast
#> 8                               medrobust::bound_ne
#>                            fun               method   package    status
#> 1             pmed_sensitivity                 <NA>   probmed available
#> 2 pmed_probability_sensitivity residual_correlation   probmed available
#> 3 pmed_probability_sensitivity gaussian_cross_world   probmed available
#> 4             incr_sensitivity                 <NA>   probmed delegated
#> 5                   sobol_pmed                 <NA>   probmed  none_yet
#> 6             wasserstein_pmed                 <NA>   probmed  none_yet
#> 7             rg_flow_contrast                 <NA>   probmed  none_yet
#> 8                     bound_ne                 <NA> medrobust  external
#>           estimand       applies_to                                  relaxes
#> 1      ratio_share    ward_residual                         unmodeled_offset
#> 2        pmed_def1             pmed                     residual_correlation
#> 3        pmed_def1             pmed cross_world_mediator;cross_world_outcome
#> 4 incr_ratio_share        incr_pmed                         unmodeled_offset
#> 5             <NA>       sobol_pmed                                     <NA>
#> 6             <NA> wasserstein_pmed                                     <NA>
#> 7             <NA> rg_flow_contrast                                     <NA>
#> 8          nie_nde             <NA>                              measurement
#>                                       held             parameter
#> 1                                     <NA>                     b
#> 2 cross_world_mediator;cross_world_outcome                   rho
#> 3                     residual_correlation           rho_m;rho_y
#> 4                                     <NA>                     b
#> 5                                     <NA>                  <NA>
#> 6                                     <NA>                  <NA>
#> 7                                     <NA>                  <NA>
#> 8                                     <NA> sn0;sp0;psi_sn;psi_sp
#>                              domain null_value null_returns
#> 1            real (numerator units)          0        ratio
#> 2                           (-1, 1)          0 plug_in_pmed
#> 3                         [-1, 1]^2        0;0 plug_in_pmed
#> 4 real (derivative-numerator units)          0        ratio
#> 5                              <NA>       <NA>         <NA>
#> 6                              <NA>       <NA>         <NA>
#> 7                              <NA>       <NA>         <NA>
#> 8   [0, 1];[0, 1];(0, Inf);(0, Inf)       <NA>         <NA>
#>                             outputs evidence_kind offset_model
#> 1              tipping;trace;evalue      scenario         TRUE
#> 2               tipping;trace;range      scenario        FALSE
#> 3 tipping;trace;range;class_a_range      scenario        FALSE
#> 4                           tipping      scenario         TRUE
#> 5                              <NA>      scenario        FALSE
#> 6                              <NA>      scenario        FALSE
#> 7                              <NA>      scenario        FALSE
#> 8              bounds;falsification        bounds        FALSE
# Which analysis varies the cross-world outcome coupling?
sensitivity_catalog(relaxes = "cross_world_outcome")
#>                                                  id
#> 1 pmed_probability_sensitivity:gaussian_cross_world
#>                            fun               method package    status  estimand
#> 1 pmed_probability_sensitivity gaussian_cross_world probmed available pmed_def1
#>   applies_to                                  relaxes                 held
#> 1       pmed cross_world_mediator;cross_world_outcome residual_correlation
#>     parameter    domain null_value null_returns
#> 1 rho_m;rho_y [-1, 1]^2        0;0 plug_in_pmed
#>                             outputs evidence_kind offset_model
#> 1 tipping;trace;range;class_a_range      scenario        FALSE
```
