# Extract a Mediation Structure from Fitted Models

Reads the treatment, mediator and outcome paths from fitted models into
an object that
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
accepts. The function comes from the medfit package and is re-exported
here for convenience.

## Usage

``` r
extract_mediation(object, ...)
```

## Arguments

- object:

  The fitted mediator model (`lm` or `glm`), or a fitted lavaan model
  that holds both equations.

- ...:

  Arguments passed to the medfit method. The ones used most often:

  - `model_y`: the fitted outcome model (for `lm` and `glm`; not used
    for lavaan)

  - `treatment`: name of the treatment variable

  - `mediator`: name of the mediator variable

## Value

For one mediator, a
[`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
object, or a
[`medfit::InteractionMediationData`](https://data-wise.github.io/medfit/reference/InteractionMediationData.html)
object when the outcome model has a treatment-by-mediator interaction.
Several parallel mediators give a
[`medfit::ParallelMediationData`](https://data-wise.github.io/medfit/reference/ParallelMediationData.html)
object. medfit can return other classes, which
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
does not accept.

## See also

[`extract_mediation`](https://data-wise.github.io/medfit/reference/extract_mediation.html)
for full documentation.

medfit's articles describe each model route that
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
reads:

- [Extraction](https://data-wise.github.io/medfit/articles/extraction.html)
  from fitted models

- [Simple
  mediation](https://data-wise.github.io/medfit/articles/model-simple.html)

- [GLM
  families](https://data-wise.github.io/medfit/articles/model-glm-families.html)
  (binary mediators and outcomes)

- [Treatment-by-mediator
  interaction](https://data-wise.github.io/medfit/articles/model-interaction.html)

- [Parallel
  mediators](https://data-wise.github.io/medfit/articles/model-parallel.html)

- [lavaan
  models](https://data-wise.github.io/medfit/articles/model-lavaan.html)

- [Weighted
  models](https://data-wise.github.io/medfit/articles/model-weights.html)

The probmed article "Using probmed with medfit"
([`vignette("medfit-integration", package = "probmed")`](https://data-wise.github.io/probmed/dev/articles/medfit-integration.md))
states which extracts
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
accepts.

## Examples

``` r
set.seed(123)
n <- 200
data <- data.frame(X = rbinom(n, 1, 0.5), C = rnorm(n))
data$M <- 0.5 * data$X + 0.3 * data$C + rnorm(n)
data$Y <- 0.4 * data$M + 0.2 * data$X + 0.2 * data$C + rnorm(n)

fit_m <- lm(M ~ X + C, data = data)
fit_y <- lm(Y ~ X + M + C, data = data)
extract <- extract_mediation(fit_m, model_y = fit_y, treatment = "X", mediator = "M")
pmed(extract, method = "plugin")
#> Warning: pmed() could not check this extract for weights or an offset: the stored data lack the outcome `Y`. The estimate assumes unweighted fits without offsets; the formula interface of pmed() checks this (GitHub #209).
#> 
#> P_med: Probability of Mediated Shift
#> ====================================
#> 
#> Estimate: 0.529 
#> 
#> Natural Indirect Effect (outcome scale):
#> Estimate: 0.106 
#> 
#> Inference: plugin 
#> P_med: exact
#> Refit check: not run (the stored data lack the outcome `Y`); weights and offsets were not checked.
#> 
#> Treatment contrast: X = 1 vs. X* = 0 
#> 
#> Interpretation:
#>   Compare Y(1, M(1)) with Y(1, M(0)).
#>   P_med = P(first outcome is higher) + 0.5 * P(tie).
#> 
```
