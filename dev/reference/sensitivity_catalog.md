# Catalog of Sensitivity Analyses

A table of the sensitivity analyses of the mediationverse, one row each,
that says what the analysis **varies** (`relaxes`), what it **holds**
(`held`), which estimand it targets, which parameter and domain it uses,
what it returns at the null value, and what kind of evidence it gives
(`evidence_kind`). Use it to find the analysis for a mechanism or an
estimand. Analyses in other packages appear with `status = "external"`.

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
`package`, `status` (`"available"` or `"external"`), `estimand`,
`applies_to` (the estimand generics it covers), `relaxes`, `held`
(`;`-separated mechanism keys), `parameter`, `domain`, `null_value`,
`null_returns`, `outputs` (including `class_a_range` for
`gaussian_cross_world`), `evidence_kind` (`"scenario"` or `"bounds"`)
and `offset_model` (`TRUE` when the analysis is an additive offset with
no explicit confounding model). The result also carries the class
`probmed_sensitivity_catalog`, which only changes how the full table
prints; it is still a data frame.

## See also

[`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md),
[probmed-sensitivity](https://data-wise.github.io/probmed/dev/reference/probmed-sensitivity.md)

Other sensitivity analyses:
[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md),
[`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md),
[`probmed-sensitivity`](https://data-wise.github.io/probmed/dev/reference/probmed-sensitivity.md),
[`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)

## Examples

``` r
sensitivity_catalog()
#>  id                                                estimand   
#>  pmed_sensitivity                                  ratio_share
#>  pmed_probability_sensitivity:residual_correlation pmed_def1  
#>  pmed_probability_sensitivity:gaussian_cross_world pmed_def1  
#>  medrobust::bound_ne                               nie_nde    
#>  relaxes                                  parameter             status   
#>  unmodeled_offset                         b                     available
#>  residual_correlation                     rho                   available
#>  cross_world_mediator;cross_world_outcome rho_m;rho_y           available
#>  measurement                              sn0;sp0;psi_sn;psi_sp external 
#> Showing 5 of 16 columns; use as.data.frame(x) or names(x) for all of them.
# Which analysis varies the cross-world outcome coupling?
sensitivity_catalog(relaxes = "cross_world_outcome")
#>  id                                                estimand 
#>  pmed_probability_sensitivity:gaussian_cross_world pmed_def1
#>  relaxes                                  parameter   status   
#>  cross_world_mediator;cross_world_outcome rho_m;rho_y available
#> Showing 5 of 16 columns; use as.data.frame(x) or names(x) for all of them.
```
