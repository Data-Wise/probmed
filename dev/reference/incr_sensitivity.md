# Additive Bias Sensitivity for the Incremental Mediated Elasticity

At each tilt factor `delta`,
[`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md)
adds a bias to the mediated derivative `med` while holding the total
derivative `tot` fixed. Both tipping values are signed offsets in
mediated derivative units. The analysis uses no explicit confounding
model.

## Usage

``` r
incr_sensitivity(object, threshold = 0, ...)
```

## Arguments

- object:

  An
  [IncrPmedResult](https://data-wise.github.io/probmed/dev/reference/IncrPmedResult.md)
  from
  [`incr_pmed()`](https://data-wise.github.io/probmed/dev/reference/incr_pmed.md).

- threshold:

  Numeric ratio target for the incremental share at each `delta`. The
  default is zero. Use `NA` to omit the target.

- ...:

  Unused.

## Value

A data frame (class `c("probmed_incr_sensitivity", "data.frame")`): one
row per `delta` with columns `delta`, `med`, `tot`, `Pmed`, `tipping`,
`tipping_threshold`. The offset `tipping = -med` makes the share zero.
The offset `tipping_threshold = threshold * tot - med` brings the share
to the requested ratio target. Describe the result with
[`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md).

## See also

Other sensitivity analyses:
[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md),
[`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md),
[`probmed-sensitivity`](https://data-wise.github.io/probmed/dev/reference/probmed-sensitivity.md),
[`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md),
[`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)

## Examples

``` r
set.seed(1)
n <- 800; C <- rnorm(n)
A <- rbinom(n, 1, plogis(-0.2 + 0.8 * C))
M <- 0.6 * A + 0.4 * C + rnorm(n)
Y <- 0.5 * A + 0.7 * M + 0.3 * C + rnorm(n)
fit <- incr_pmed(data.frame(A, M, Y, C), deltas = c(0.5, 1, 2))
incr_sensitivity(fit, threshold = 0)
#>   delta        med       tot      Pmed     tipping tipping_threshold
#> 1   0.5 0.16221922 0.3872558 0.4188943 -0.16221922       -0.16221922
#> 2   1.0 0.09485621 0.2289208 0.4143626 -0.09485621       -0.09485621
#> 3   2.0 0.04693414 0.1132813 0.4143150 -0.04693414       -0.04693414
```
