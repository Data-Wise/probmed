# Cookbook: common tasks

[Home](https://data-wise.github.io/probmed/dev/) › Cookbook: common
tasks

**Use this when:** you know the task and want the call.

Short recipes for common tasks. Every recipe uses the simulated data
below (continuous treatment `X`, mediator `M`, outcome `Y`, covariate
`C`). Chunks are not evaluated when the site is built; the code was run
against the released package.

``` r

library(probmed)
set.seed(123)
n <- 300
d <- data.frame(X = rnorm(n), C = rnorm(n))
d$M <- 0.5 * d$X + 0.3 * d$C + rnorm(n)
d$Y <- 0.4 * d$M + 0.2 * d$X + 0.2 * d$C + rnorm(n)
```

## Point estimate only

``` r

fit <- pmed(Y ~ X + M + C, formula_m = M ~ X + C, data = d,
            treatment = "X", mediator = "M", method = "plugin")
fit@estimate
```

`"plugin"` returns the point estimate with no interval. Use it for quick
checks. It is computed from the fitted coefficients without simulation,
so it needs no seed. The parametric and nonparametric bootstraps report
the mean of their draws, so their estimates differ slightly from it.
When too many nonparametric draws fail and the interval is withheld, the
estimate is the plug-in value.

## Simulate P_med, as earlier versions did

Exact values are new in version 0.9.0; earlier versions simulated
\\P\_{med}\\. Ask for that with `evaluator = "simulate"`:

``` r

pmed(Y ~ X + M + C, formula_m = M ~ X + C, data = d, treatment = "X", mediator = "M",
     method = "parametric_bootstrap", n_boot = 500, n_sim = 10000, seed = 1, evaluator = "simulate")
```

The result is close to the earlier one, not equal: since version 0.10.1
the default bootstrap draws its coefficients in another way, so the same
`seed` gives slightly different limits. To repeat a published result
exactly, install the version that made it, with `@v0.8.0` for example.

`"mbco"` and models with several mediators never simulated \\P\_{med}\\,
so they need nothing and stop with `evaluator = "simulate"`.

## Choose the treatment contrast

[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
compares treatment `x_value` (default 1) with `x_ref` (default 0). A
two-group treatment must be numeric, so code a factor or character
column as 0/1 first:

``` r

d$arm <- ifelse(d$X > 0, "treated", "control")   # a two-group label, for illustration
d$X01 <- as.integer(d$arm == "treated")
pmed(Y ~ X01 + M + C, formula_m = M ~ X01 + C, data = d,
     treatment = "X01", mediator = "M", method = "plugin")
```

For a continuous treatment, name two values that are meaningful in your
study:

``` r

pmed(Y ~ X + M + C, formula_m = M ~ X + C, data = d,
     treatment = "X", mediator = "M", x_ref = -1, x_value = 1,
     method = "parametric_bootstrap", n_boot = 1000, seed = 1)
```

## Interval by method

All methods share one call; only `method` changes.

``` r

args <- list(Y ~ X + M + C, formula_m = M ~ X + C, data = d,
             treatment = "X", mediator = "M", seed = 1)
pb   <- do.call(pmed, c(args, method = "parametric_bootstrap", n_boot = 1000))
npb  <- do.call(pmed, c(args, method = "nonparametric_bootstrap", n_boot = 1000))
mbco <- do.call(pmed, c(args, method = "mbco"))
```

See [Choosing a confidence
interval](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.md)
for when to use which.

## Read the result

``` r

mbco@estimate; mbco@ci_lower; mbco@ci_upper   # P_med and its interval
mbco@nie_estimate; mbco@nie_ci_lower; mbco@nie_ci_upper   # natural indirect effect, response scale
mbco@ie_estimate                               # coefficient product a*b on fitted scales
mbco@diagnostics$pmed                          # interval status, near_double_null flag
confint(pb, level = 0.9)                       # both intervals; another level needs bootstrap draws
as.data.frame(mbco)                            # one row for P_med, one for the natural indirect effect
```

For `method = "mbco"`, check that the printed interval status reads
`ok`. A missing bound means a verified likelihood-ratio endpoint was not
found; the method reports that instead of a guess.
[`confint()`](https://rdrr.io/r/stats/confint.html) with another `level`
needs every bootstrap draw to be valid. For MBCO, call
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
again with `ci_level`.

## Binary mediator or outcome with covariates

Set `family_y = binomial()` for a binary outcome or
`family_m = binomial()` for a binary mediator. The model and
nonparametric bootstraps need `lpSolve` 5.6.18 or later to check binary
fits for separation.

``` r

set.seed(2)
d_bin <- transform(d, Y_bin = rbinom(n, 1, plogis(0.4 * M + 0.2 * X + 0.2 * C)))
pmed(Y_bin ~ X + M + C, formula_m = M ~ X + C, data = d_bin,
     treatment = "X", mediator = "M",
     family_y = binomial(), method = "model_bootstrap", n_boot = 500, seed = 1)
```

A rare outcome (about 5%) at small N often returns
`bootstrap_incomplete` instead of an interval. That is the method
declining to report, not an error. Poisson, ordinal and other families,
interactions and transformed treatment or mediator terms are rejected;
the exception is the treatment-by-mediator interaction described in the
next section.

## Gaussian mediator and outcome with a treatment-by-mediator interaction

For a Gaussian mediator and outcome, every method accepts a
treatment-by-mediator interaction `X:M` in the outcome model.
`outcome_treatment` chooses the outcome-model treatment level, at which
treatment is fixed in both potential outcomes: the treated level
`x_value` (the default) or the reference level `x_ref`. The mediator
slope at the outcome-model treatment level `h` is
`theta_M(h) = b + d * h`, and `ie_estimate` reports the per-unit product
`a * theta_M(h)`; `nie_estimate` is that product times
`x_value - x_ref`, the natural indirect effect of the contrast. The
outcome model has one residual variance at both treatment levels. For
MBCO, \\P\_{med} = 0.5\\ means that treatment does not change the
mediator (`a = 0`), or that the mediator does not change the outcome at
that treatment level (`theta_M(h) = 0`). As a package restriction, a
binary mediator or outcome, including a linear-probability fit of a 0/1
variable, stops with an error when the model has an interaction.

``` r

pmed(Y ~ X * M + C, formula_m = M ~ X + C, data = d,
     treatment = "X", mediator = "M",
     method = "parametric_bootstrap", n_boot = 200, seed = 1)
```

Add `outcome_treatment = "x_ref"` to fix treatment at the reference
level instead.

Write the interaction in the formula. Do not compute a column such as
`XM <- X * M` or `H <- X * M + C` and enter it as a covariate:
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
stops when it finds one, and the result is wrong when it does not. See
[Troubleshooting](https://data-wise.github.io/probmed/dev/articles/troubleshooting.html#a-covariate-contains-the-product-of-treatment-and-mediator).

## From a fitted lavaan model, or models used with mediation

[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
returns a `MediationData` object, and
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
has a method for it. See [lavaan
integration](https://data-wise.github.io/probmed/dev/articles/lavaan-integration.md)
and [mediation
integration](https://data-wise.github.io/probmed/dev/articles/mediation-integration.md).

## Sensitivity to unmeasured confounding

[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
takes the extracted fit and reports how \\P\_{med}\\ moves as the
residual correlation `rho` between the mediator and outcome errors
changes, and where it crosses 0.5.

``` r

fit_med <- extract_mediation(lm(M ~ X + C, d), treatment = "X", mediator = "M",
                             model_y = lm(Y ~ X + M + C, d), data = d)
sens <- pmed_probability_sensitivity(fit_med)
sens                    # reference value, evaluated range, crossing of 0.5
sensitivity_catalog()   # which analysis varies what
```

Use `method = "gaussian_cross_world"` to vary the cross-world coupling
instead. These are scenario analyses, not identified estimates. See
[Sensitivity
analysis](https://data-wise.github.io/probmed/dev/articles/sensitivity-analysis.md)
for how to read them and for
[`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md),
which works on an indirect-to-total ratio.

## Several mediators at once

For mediators that act together, fit one model per mediator and one
outcome model, then extract with `structure = "parallel"`.
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
returns the joint \\P\_{med}\\.

``` r

d$M2 <- 0.4 * d$X + rnorm(n)
m1 <- lm(M ~ X + C, d)
m2 <- lm(M2 ~ X + C, d)
fy <- lm(Y ~ X + M + M2 + C, d)
ex <- extract_mediation(m1, model_y = fy, treatment = "X", mediator = c("M", "M2"),
                        mediator_models = list(m2), structure = "parallel", data = d)
pmed(ex, method = "parametric_bootstrap", n_boot = 1000, seed = 1)
```

See [Parallel
mediation](https://data-wise.github.io/probmed/dev/articles/parallel-mediation.md)
for the estimand, the methods and when an interval is withheld.

## Missing values

[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
stops if any variable named in either formula has a missing value,
before fitting anything. Drop incomplete rows first so both models use
the same sample.

``` r

d_complete <- d[stats::complete.cases(d[, c("X", "M", "Y", "C")]), ]
```

Columns that neither formula uses may contain missing values.

## Reproducibility

Pass `seed` to every bootstrap call. The plug-in and MBCO are
deterministic and need none (a plug-in with `evaluator = "simulate"`
does).

**Next:** read [Sensitivity
analysis](https://data-wise.github.io/probmed/dev/articles/sensitivity-analysis.md).
If a call stops, see
[Troubleshooting](https://data-wise.github.io/probmed/dev/articles/troubleshooting.md).
