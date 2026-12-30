# Estimates and intervals of a result as a data frame

One row for P_med and one for the natural indirect effect (NIE), for use
with other packages.

## Usage

``` r
## S7 method for class <probmed::PmedResult>
as.data.frame(x, row.names = NULL, optional = FALSE, ...)
```

## Arguments

- x:

  A
  [PmedResult](https://data-wise.github.io/probmed/dev/reference/PmedResult.md).

- row.names, optional:

  Ignored; part of the generic.

- ...:

  Ignored.

## Value

A data frame with the rows `"p_med"` and `"nie"` in the column `effect`,
and the columns `estimate`, `ci_lower`, `ci_upper`, `ci_level`, `method`
and `n_boot`. A missing interval is `NA`; so is the whole NIE of a
result saved by a version before 0.8.0.

## Details

A warning names MBCO limits that are missing or were not verified,
because the table has no status column. It also names P_med limits from
MBCO with several mediators in results of versions before 0.12.0, which
can be too narrow (GitHub \#248).

## See also

[confint()](https://data-wise.github.io/probmed/dev/reference/confint-PmedResult.md)
for the intervals at another level.

## Examples

``` r
set.seed(1)
d <- data.frame(X = rep(0:1, 50))
d$M <- 0.5 * d$X + rnorm(100)
d$Y <- 0.4 * d$M + rnorm(100)
fit <- pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M",
            n_boot = 200, seed = 1)
as.data.frame(fit)
#>   effect  estimate     ci_lower  ci_upper ci_level               method n_boot
#> 1  p_med 0.5344066  0.499249643 0.5811935     0.95 parametric_bootstrap    200
#> 2    nie 0.1279999 -0.002658015 0.2962884     0.95 parametric_bootstrap    200
```
