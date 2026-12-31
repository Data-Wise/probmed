# Using probmed with medfit

[Home](https://data-wise.github.io/probmed/dev/) › Using probmed with
medfit

**Use this when:** you already fitted
[`lm()`](https://rdrr.io/r/stats/lm.html) or
[`glm()`](https://rdrr.io/r/stats/glm.html) models, or you want to know
which medfit objects
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
accepts.

## Why medfit

[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
does not read `lm`, `glm` or `lavaan` objects. It reads the object that
medfit’s
[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
returns, which stores the path coefficients, their covariance matrix,
the residual standard deviations, the model families and the data.
probmed re-exports
[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md),
so [`library(probmed)`](https://data-wise.github.io/probmed/) is enough
to call it. The route is:

``` text
fitted models  ->  extract_mediation()  ->  medfit extract  ->  pmed()  ->  PmedResult
```

The formula interface of
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
follows the same route: it fits the two models, extracts them through
medfit and stores the extract in `@source_extract`. medfit’s
documentation is at <https://data-wise.github.io/medfit/>; its article
on
[extraction](https://data-wise.github.io/medfit/articles/extraction.html)
describes
[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
for every model type.

The examples below use one simulated data set with a treatment `X`, a
mediator `M`, a second mediator `M2`, a covariate `C` and an outcome
`Y`.

``` r

library(probmed)
set.seed(2026)
n <- 300
d <- data.frame(X = rnorm(n), C = rnorm(n))
d$M <- 0.5 * d$X + 0.2 * d$C + rnorm(n)
d$M2 <- 0.4 * d$X + rnorm(n)
d$Y <- 0.5 * d$M + 0.3 * d$M2 + 0.2 * d$X + 0.1 * d$C + rnorm(n)
d$w <- runif(n, 0.5, 2)  # case weights, used in a stop example below
```

## What extract_mediation() returns

The class of the extract depends on the models passed to
[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md).
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
has methods for three of medfit’s classes:

| medfit class | Typical source | [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md) |
|----|----|----|
| `MediationData` | one mediator model and one outcome model, from [`lm()`](https://rdrr.io/r/stats/lm.html), [`glm()`](https://rdrr.io/r/stats/glm.html), lavaan or [`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html) | supported |
| `InteractionMediationData` | an [`lm()`](https://rdrr.io/r/stats/lm.html) or [`glm()`](https://rdrr.io/r/stats/glm.html) outcome model with a treatment-by-mediator term `X:M` | supported (Gaussian mediator and outcome) |
| `ParallelMediationData` | several mediator models, `structure = "parallel"` | supported (Gaussian mediators and outcome) |
| `SerialMediationData`, `JointMediationData`, `TwoLevelMediationData`, `ClusterMediationData` | serial chains, joint, two-level and cluster-level designs | no method; [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md) stops |
| `SEMFit` | [`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html) | no method; extract it first |

A single-mediator extract from [`lm()`](https://rdrr.io/r/stats/lm.html)
models:

``` r

fit_m <- lm(M ~ X + C, data = d)
fit_y <- lm(Y ~ X + M + C, data = d)
ex <- extract_mediation(fit_m, model_y = fit_y,
                        treatment = "X", mediator = "M", data = d)
class(ex)[1]
#> [1] "medfit::MediationData"
c(a = ex@a_path, b = ex@b_path, c_prime = ex@c_prime)
#>         a         b   c_prime 
#> 0.4778504 0.5673237 0.1977144
```

A class without a method stops with an S7 dispatch error. A serial
extract of two mediators is one example:

``` r

s1 <- lm(M ~ X, data = d)
s2 <- lm(M2 ~ X + M, data = d)
sy <- lm(Y ~ X + M + M2, data = d)
ex_serial <- extract_mediation(s1, model_y = sy, treatment = "X",
                               mediator = c("M", "M2"),
                               mediator_models = list(s2),
                               structure = "serial", data = d)
class(ex_serial)[1]
#> [1] "medfit::SerialMediationData"
pmed(ex_serial, method = "plugin")
#> Error:
#> ! Can't find method for `pmed(<medfit::SerialMediationData>)`.
```

medfit describes each model type in its own article: [simple
mediation](https://data-wise.github.io/medfit/articles/model-simple.html),
[GLM
families](https://data-wise.github.io/medfit/articles/model-glm-families.html),
[treatment-by-mediator
interaction](https://data-wise.github.io/medfit/articles/model-interaction.html),
[parallel
mediators](https://data-wise.github.io/medfit/articles/model-parallel.html),
[lavaan
models](https://data-wise.github.io/medfit/articles/model-lavaan.html)
and [weighted
models](https://data-wise.github.io/medfit/articles/model-weights.html).

## Formula interface or bare extract

[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
accepts either a formula or an extract. With a formula,
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
fits both models on the same rows, stores the design it used and checks
the fit. With an extract,
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
uses models that were fitted elsewhere. For the same models and seed,
the two routes store the same path coefficients and give the same
plug-in estimate:

``` r

res_formula <- pmed(Y ~ X + M + C, formula_m = M ~ X + C, data = d,
                    treatment = "X", mediator = "M",
                    method = "plugin", seed = 1)
res_plugin <- pmed(ex, method = "plugin", seed = 1)
c(formula = res_formula@estimate, extract = res_plugin@estimate)
#>   formula   extract 
#> 0.5642023 0.5642023
all.equal(res_formula@source_extract@estimates, ex@estimates)
#> [1] TRUE
```

A bootstrap interval from the extract:

``` r

res_extract <- pmed(ex, method = "parametric_bootstrap", n_boot = 100, seed = 1)
res_extract
#> 
#> P_med: Probability of Mediated Shift
#> ====================================
#> 
#> Estimate: 0.564 
#> 95% CI: [ 0.549 ,  0.582 ]
#> 
#> Natural Indirect Effect (outcome scale):
#> Estimate: 0.269 
#> 95% CI: [ 0.195 ,  0.353 ]
#> 
#> Inference: parametric_bootstrap 
#> P_med: exact
#> Bootstrap samples: 100 
#> 
#> Treatment contrast: X = 1 vs. X* = 0 
#> 
#> Interpretation:
#>   Compare Y(1, M(1)) with Y(1, M(0)).
#>   P_med = P(first outcome is higher) + 0.5 * P(tie).
```

The formula interface is the default route for
[`lm()`](https://rdrr.io/r/stats/lm.html) and
[`glm()`](https://rdrr.io/r/stats/glm.html) models. A bare extract is
needed for a lavaan or
[`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html)
model and for parallel mediators, and it is convenient when the models
were already fitted for another analysis.

## The refit check

An extract from medfit before 0.27.0 records no case weights, offset or
`subset`; later versions record weights and offsets, and
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
stops when there are any. The resampling methods refit models on the
stored data, so an extract that the stored data do not reproduce would
yield \\P\_{med}\\ for a different model. Since version 0.7.1,
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
therefore refits each equation of a bare additive `MediationData`
without weights on the stored data, with the equation’s own family.
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
compares every refitted coefficient and each Gaussian residual standard
deviation with the extract, within a tolerance relative to the scale of
the data. The `a_path`, `b_path` and `c_prime` slots must equal the
stored coefficients exactly. For a binary equation,
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
also compares the stored covariance matrix with the model-based one and
warns when they differ.

The result records the outcome in three diagnostics:

``` r

res_extract@diagnostics[c("refit_verified", "refit_reason", "refit_vcov_agrees")]
#> $refit_verified
#> [1] TRUE
#> 
#> $refit_reason
#> [1] NA
#> 
#> $refit_vcov_agrees
#> [1] NA
```

`refit_verified` is `TRUE` when the check passed and `NA` when it could
not be run; a failed check stops. `refit_reason` names why the check was
not run, and `refit_vcov_agrees` reports the covariance comparison for
binary equations (`NA` here, because both equations are Gaussian).
`refit_recorded` is `TRUE` when medfit recorded no offset and no weights
other than 1.

The check cannot detect every difference. A change smaller than the
tolerance passes. Constant case weights in a binary equation leave its
coefficients unchanged and alter only the covariance, so they produce
the warning, not a stop, unless medfit recorded them. A passed check
shows that the stored data reproduce the extract; it does not show that
the model is correctly specified.
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
does not run the check, and warns, when the extract has no outcome
column in its stored data, when a term cannot be rebuilt from the stored
data (for example [`poly()`](https://rdrr.io/r/stats/poly.html)), or
when the extract comes from lavaan or
[`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html).
An extract made without `data =` stores only the mediator model’s
variables, so it is not checked:

``` r

ex_nodata <- extract_mediation(fit_m, model_y = fit_y,
                               treatment = "X", mediator = "M")
res_nodata <- pmed(ex_nodata, method = "plugin", seed = 1)
#> Warning: pmed() could not check this extract for weights or an offset: the
#> stored data lack the outcome `Y`. The estimate assumes unweighted fits without
#> offsets; the formula interface of pmed() checks this (GitHub #209).
res_nodata@diagnostics$refit_reason
#> [1] "the stored data lack the outcome `Y`"
```

A term that cannot be rebuilt runs unchecked under the plug-in and the
parametric bootstrap, and it stops the nonparametric bootstrap, MBCO and
the model bootstrap, which must rebuild the design:

``` r

ex_poly <- extract_mediation(lm(M ~ X + poly(C, 2), data = d),
                             model_y = lm(Y ~ X + M + poly(C, 2), data = d),
                             treatment = "X", mediator = "M", data = d)
res_poly <- pmed(ex_poly, method = "plugin", seed = 1)
#> Warning: pmed() could not check this extract for weights or an offset: the
#> mediator design cannot be rebuilt from the stored data (pmed() cannot rebuild
#> the model column `poly(C, 2)1` from the stored data. Refit with
#> namespace-qualified transformations.). The estimate assumes unweighted fits
#> without offsets; the formula interface of pmed() checks this (GitHub #209).
#> pmed() also could not check that the mediator model was fitted for `M` itself
#> and not for a transformed mediator such as log(M). If it was, P_med is wrong.
#> Extract the models again with medfit 0.27.0 or later, which records this
#> (GitHub #247).
res_poly@diagnostics$refit_verified
#> [1] NA
pmed(ex_poly, method = "nonparametric_bootstrap", n_boot = 100, seed = 1)
#> Error:
#> ! pmed() cannot rebuild the model column `poly(C, 2)1` from the stored data. Use the formula interface or refit with namespace-qualified transformations.
```

[`print()`](https://rdrr.io/r/base/print.html) reports an unchecked
extract on a line that begins “Refit check: not run”.
[Troubleshooting](https://data-wise.github.io/probmed/dev/articles/troubleshooting.html#the-extract-does-not-match-its-data)
explains the messages of the check.

## Weights, offsets and subsets

A model fitted with `weights =`, an
[`offset()`](https://rdrr.io/r/stats/offset.html) or `subset =` is not
reproduced by an unweighted refit of the full stored data, so
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
stops:

``` r

fit_y_w <- lm(Y ~ X + M + C, data = d, weights = w)
ex_w <- extract_mediation(fit_m, model_y = fit_y_w,
                          treatment = "X", mediator = "M", data = d)
pmed(ex_w, method = "plugin")
#> Error:
#> ! pmed() cannot use this extract: the outcome model's refitted coefficients differ from the extract. An unweighted refit of the stored data does not reproduce it (weights, an offset, a `subset`, models fitted to different rows, non-default contrasts, a function such as log() redefined when the model was fitted, or an edited extract?). Use the formula interface of pmed(), which fits both models itself (GitHub #209).
```

\\P\_{med}\\ for a weighted fit is not supported. The formula interface
fits both models without weights and stops if `weights`, `offset` or
`subset` is passed to it. To analyze a subset, pass that subset as
`data` to the formula interface or to both model fits and to
[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md).
medfit’s article on [weighted
models](https://data-wise.github.io/medfit/articles/model-weights.html)
describes how medfit itself treats weights.

## Treatment-by-mediator interaction and parallel mediators

An outcome model with `X:M` produces an `InteractionMediationData`. The
formula interface fits it directly; `outcome_treatment` sets the
outcome-model treatment level \\h\\:

``` r

d$Y_xm <- 0.4 * d$M + 0.2 * d$X + 0.2 * d$X * d$M + 0.1 * d$C + rnorm(n)
res_xm <- pmed(Y_xm ~ X * M + C, formula_m = M ~ X + C, data = d,
               treatment = "X", mediator = "M",
               method = "parametric_bootstrap", n_boot = 100, seed = 1)
res_xm
#> 
#> P_med: Probability of Mediated Shift
#> ====================================
#> 
#> Estimate: 0.563 
#> 95% CI: [ 0.544 ,  0.583 ]
#> 
#> Natural Indirect Effect (outcome scale) at h = 1:
#> Estimate: 0.24 
#> 95% CI: [ 0.158 ,  0.321 ]
#> 
#> Inference: parametric_bootstrap 
#> P_med: exact
#> Bootstrap samples: 100 
#> 
#> Treatment contrast: X = 1 vs. X* = 0 
#> 
#> Interpretation:
#>   Compare Y(1, M(1)) with Y(1, M(0)).
#>   The outcome-model treatment level is X = 1 (outcome_treatment = "x_value"), where the mediator slope is b + d * X.
#>   P_med = P(first outcome is higher) + 0.5 * P(tie).
```

A bare `InteractionMediationData` must pass a strict version of the
refit check: an extract that the check cannot verify stops instead of
warning.

``` r

ex_xm <- extract_mediation(fit_m, model_y = lm(Y_xm ~ X * M + C, data = d),
                           treatment = "X", mediator = "M", data = d)
class(ex_xm)[1]
#> [1] "medfit::InteractionMediationData"
pmed(ex_xm, method = "plugin", seed = 1)@estimate
#> [1] 0.5630703
```

Several mediators that enter one outcome equation produce a
`ParallelMediationData` when extracted with `structure = "parallel"`;
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
returns the joint \\P\_{med}\\:

``` r

m2 <- lm(M2 ~ X + C, data = d)
fit_y2 <- lm(Y ~ X + M + M2 + C, data = d)
ex_par <- extract_mediation(fit_m, model_y = fit_y2, treatment = "X",
                            mediator = c("M", "M2"), mediator_models = list(m2),
                            structure = "parallel", data = d)
pmed(ex_par, method = "plugin", seed = 1)@estimate
#> [1] 0.5836854
```

The refit check above also runs for a parallel extract, under every
method: a weighted fit, or mediator models fitted to different rows,
stops. The nonparametric bootstrap and MBCO also stop when they cannot
refit the models from the columns of the stored data, for example with a
factor covariate. `method = "model_bootstrap"` is not offered for
parallel extracts. See [Parallel
mediation](https://data-wise.github.io/probmed/dev/articles/parallel-mediation.md)
for the estimand and the intervals, and medfit’s articles on the
[interaction](https://data-wise.github.io/medfit/articles/model-interaction.html)
and
[parallel](https://data-wise.github.io/medfit/articles/model-parallel.html)
models.

## lavaan and medfit’s own SEM

An extract from a lavaan model or from
[`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html)
is a `MediationData`, and
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
computes \\P\_{med}\\ for it. The refit check is not run for these
sources, so
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
warns that weights and offsets were not checked; `sampling.weights` in
lavaan are not detected. A model from these sources with a
treatment-by-mediator interaction stops; fit it with the formula
interface instead. A `SEMFit` passed to
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
without extraction stops:

``` r

sem_fit <- medfit::fit_sem("M ~ X\nY ~ M + X", data = d)
pmed(sem_fit, method = "plugin")
#> Error:
#> ! Can't find method for `pmed(<medfit::SEMFit>)`.
res_sem <- pmed(extract_mediation(sem_fit, treatment = "X", mediator = "M"),
                method = "plugin", seed = 1)
#> Warning: pmed() could not check this extract for weights or an offset: extracts
#> from "medfit" are not checked. The estimate assumes unweighted fits without
#> offsets; the formula interface of pmed() checks this (GitHub #209).
res_sem@diagnostics$refit_reason
#> [1] "extracts from \"medfit\" are not checked"
```

[Working with lavaan
Models](https://data-wise.github.io/probmed/dev/articles/lavaan-integration.md)
covers lavaan models in detail, and medfit’s [lavaan
article](https://data-wise.github.io/medfit/articles/model-lavaan.html)
covers the extraction.

## Known limits

- For a single mediator, a model with the treatment or the mediator
  inside an interaction with a covariate or a transformation, such as
  `X * poly(C, 2)`, `X * factor(G)` or `I(M > 0)`, stops. A column that
  you computed yourself, such as `XC <- X * C`, is not found and can
  give a wrong \\P\_{med}\\.
- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  has no method for `SerialMediationData`, `JointMediationData`,
  `TwoLevelMediationData`, `ClusterMediationData` or a bare `SEMFit`.
- With the medfit on CRAN (0.21.3),
  [`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
  stops with “invalid ‘y’ type in ‘x && y’” for a
  [`glm()`](https://rdrr.io/r/stats/glm.html) mediator model paired with
  an [`lm()`](https://rdrr.io/r/stats/lm.html) outcome model. medfit
  0.30.0 accepts the pair. With an earlier version, fit both equations
  with [`glm()`](https://rdrr.io/r/stats/glm.html), using
  `family = gaussian` for a continuous variable, or both with
  [`lm()`](https://rdrr.io/r/stats/lm.html).
- A treatment-by-mediator interaction in a lavaan or
  [`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html)
  model is not supported.
- Parallel mediation supports Gaussian mediators and a Gaussian outcome
  only; a binary parallel extract stops. So does one with a transformed
  treatment or a treatment interaction in a mediator model, a
  transformed mediator in the outcome model, or one mediator in another
  mediator’s model. A transformed column that you add to the data
  yourself, such as `X2 <- X^2`, is not found and gives a wrong P_med.
- MBCO requires a Gaussian mediator and outcome.
- [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  stops for a factor covariate with contrasts other than treatment
  contrasts when the mediator or the outcome is binary, a product of the
  treatment and the mediator that it finds among the covariates, such as
  `XM <- X * M`, `H <- X * M + C` beside `C`, or `poly(XM, 2)`, a
  mediator model for `log(M)` when the extract names `M`, and a parallel
  mediator model whose treatment coefficient is not active minus
  reference. See
  [Troubleshooting](https://data-wise.github.io/probmed/dev/articles/troubleshooting.md).

## Support summary

| Route | Refit check | Methods | medfit article |
|----|----|----|----|
| Formula interface, additive | checked | all five | [simple mediation](https://data-wise.github.io/medfit/articles/model-simple.html) |
| Formula interface, `X:M` | strict, on the saved design | all five (Gaussian) | [interaction](https://data-wise.github.io/medfit/articles/model-interaction.html) |
| [`lm()`](https://rdrr.io/r/stats/lm.html)/[`glm()`](https://rdrr.io/r/stats/glm.html) extract with `data =` | checked; weights, offsets and subsets stop | all five; MBCO Gaussian only | [GLM families](https://data-wise.github.io/medfit/articles/model-glm-families.html) |
| [`lm()`](https://rdrr.io/r/stats/lm.html)/[`glm()`](https://rdrr.io/r/stats/glm.html) extract without `data =` | not run; warning | plug-in, parametric and model bootstrap | [extraction](https://data-wise.github.io/medfit/articles/extraction.html) |
| [`lm()`](https://rdrr.io/r/stats/lm.html)/[`glm()`](https://rdrr.io/r/stats/glm.html) extract with a [`poly()`](https://rdrr.io/r/stats/poly.html) term in a covariate only | not run; warning | plug-in, parametric bootstrap | [extraction](https://data-wise.github.io/medfit/articles/extraction.html) |
| Bare `InteractionMediationData` | strict; unverifiable extracts stop | all five (Gaussian) | [interaction](https://data-wise.github.io/medfit/articles/model-interaction.html) |
| `ParallelMediationData` | checked; weights, offsets and subsets stop | four (no model bootstrap) | [parallel](https://data-wise.github.io/medfit/articles/model-parallel.html) |
| lavaan or `fit_sem()` extract | not run; warning | see [lavaan](https://data-wise.github.io/probmed/dev/articles/lavaan-integration.md) | [lavaan](https://data-wise.github.io/medfit/articles/model-lavaan.html) |
| Weighted fit | stops (additive, `X:M` and parallel); one that cannot be refitted (a [`poly()`](https://rdrr.io/r/stats/poly.html) term, no stored data) stops only if medfit recorded its weights (medfit 0.27.0 or later); lavaan sampling weights are not detected | none where detected; otherwise as in the row for that extract | [weights](https://data-wise.github.io/medfit/articles/model-weights.html) |

**Next:** read [Working with lavaan
Models](https://data-wise.github.io/probmed/dev/articles/lavaan-integration.md).
