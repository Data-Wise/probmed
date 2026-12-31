# Confidence intervals of a result

At the level of the call to
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
this returns the stored limits. Another level is computed from the
bootstrap draws.

## Usage

``` r
## S7 method for class <probmed::PmedResult>
confint(object, parm, level = object@ci_level, ...)
```

## Arguments

- object:

  A
  [PmedResult](https://data-wise.github.io/probmed/dev/reference/PmedResult.md).

- parm:

  Effects to return, `"p_med"` and `"nie"` or the numbers 1 and 2.
  Default: both.

- level:

  Confidence level. Default: the level of the result.

- ...:

  Ignored.

## Value

A matrix with one row for each effect, in the order of `parm`, and the
lower and upper limit in columns named as
[`stats::confint()`](https://rdrr.io/r/stats/confint.html) names them.

## Details

Another level needs all `n_boot` draws of every requested effect, so it
stops for `"mbco"` (rerun
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
with `ci_level`), after a failed draw, and for the natural indirect
effect (NIE) of a result saved by a version before 0.8.0. The plug-in
has no interval and always stops.

A warning names a requested interval that is withheld, with the reason,
MBCO limits that were not verified, and P_med limits from MBCO with
several mediators in results of versions before 0.12.0, which can be too
narrow (GitHub \#248).

## Examples

``` r
set.seed(1)
d <- data.frame(X = rep(0:1, 50))
d$M <- 0.5 * d$X + rnorm(100)
d$Y <- 0.4 * d$M + rnorm(100)
fit <- pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M",
            n_boot = 200, seed = 1)
confint(fit)
#>              2.5 %    97.5 %
#> p_med  0.499225477 0.5801643
#> nie   -0.002658015 0.2962884
confint(fit, "nie", level = 0.9)
#>             5 %      95 %
#> nie 0.003379338 0.2565877
```
