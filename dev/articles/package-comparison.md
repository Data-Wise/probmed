# Comparing probmed Workflows

[Home](https://data-wise.github.io/probmed/dev/) › Comparing probmed
Workflows

**Use this when:** you are choosing how to supply fitted models.

[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
accepts a mediation model in three ways, which this article compares:

1.  **Formula interface**:
    [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
    fits both models itself and checks them. Use it when the models are
    ordinary regressions.
2.  **Base R (`lm`/`glm`) through
    [`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)**:
    you fit the models, for example to reuse fits from another analysis
    or to supply several parallel mediators.
3.  **`lavaan` through
    [`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)**:
    you fit the model as a structural equation model.

Models fitted for the `mediation` package are used through route 2: pass
the same `lm`/`glm` models to
[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
(see [Integration with the mediation
package](https://data-wise.github.io/probmed/dev/articles/mediation-integration.md)).

## Feature Comparison

| Feature | Formula interface | `lm` / `glm` extract | `lavaan` extract |
|:---|:--:|:--:|:--:|
| **Mediator and outcome** | Gaussian or binary | Gaussian or binary | Gaussian (observed or latent) |
| **Treatment-by-mediator term `X:M`** | Gaussian mediator and outcome | Gaussian mediator and outcome | No |
| **Parallel mediators** | No | Yes (`structure = "parallel"`) | Yes (`structure = "parallel"`) |
| **Latent mediator** | No | No | Point estimate only; the bootstrap methods stop |
| **Missing data** | Stops; drop incomplete rows first | Uses the complete rows if both models dropped the same ones; otherwise stops | FIML in the fit; [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md) still needs complete model variables |
| **Weights, offsets, `subset`** | Not accepted | Stops when medfit 0.27.0 or later recorded weights or an offset; otherwise, with `data =`, stops when an unweighted refit gives other coefficients or residual SDs | Not detected directly; the nonparametric bootstrap warns when its unweighted refit moves P_med by more than 0.01 (GitHub \#219) |
| **Standardized estimates** | No | No | `standardized = TRUE`, plug-in only (with several mediators and medfit 0.31.0 or later also the default method) |

## Workflow 1: Base R (`lm`/`glm`)

You fit two separate models, one for the mediator and one for the
outcome, and pass both with the data.

``` r

library(probmed)

# Simulate data
set.seed(123)
n <- 100
data <- data.frame(X = rnorm(n))
data$M <- 0.5 * data$X + rnorm(n)
data$Y <- 0.4 * data$M + 0.2 * data$X + rnorm(n)

# Fit models
model_m <- lm(M ~ X, data = data)
model_y <- lm(Y ~ M + X, data = data)

# Extract and compute
extract <- extract_mediation(model_m, model_y = model_y,
                             treatment = "X", mediator = "M", data = data)
pmed(extract)

# The formula interface fits and checks both models in one call
pmed(Y ~ X + M, formula_m = M ~ X, data = data, treatment = "X", mediator = "M")
```

Pass `data =` so that
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
can check the models against an unweighted refit of the data. Without
it,
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
warns that the check could not run.

**Pros**: \* No extra dependencies. \* Full control over model
specification.

**Cons**: \* Requires managing two model objects. \* Both models must be
fitted to the same complete rows.

## Workflow 2: `lavaan`

Ideal for users familiar with SEM or when dealing with latent variables.

``` r

library(lavaan)

model <- '
  M ~ a*X
  Y ~ b*M + cp*X
'

fit <- sem(model, data = data)

extract <- extract_mediation(fit, treatment = "X", mediator = "M")
pmed(extract)
```

**Pros**: \* Single model specification. \* `lavaan` can fit with FIML,
but
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
stops if the model variables have missing values, so drop incomplete
rows first. \* A latent mediator gives a plug-in estimate; the bootstrap
methods need observed variables and stop. \*
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
warns that a lavaan extract is not checked for sampling weights.

**Cons**: \* Requires `lavaan` package. \* Syntax is different from
standard R formulas.

## Models fitted for the `mediation` package

[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
has no method for the object that
[`mediation::mediate()`](https://rdrr.io/pkg/mediation/man/mediate.html)
returns. Pass the `lm`/`glm` models that
[`mediate()`](https://rdrr.io/pkg/mediation/man/mediate.html) used, as
in Workflow 1:

``` r

library(mediation)

med_out <- mediate(model_m, model_y, treat = "X", mediator = "M")

extract <- extract_mediation(model_m, model_y = model_y,
                             treatment = "X", mediator = "M", data = data)
pmed(extract)
```

## Conclusion

Use the formula interface when the mediator and outcome models are
ordinary regressions: it fits and checks both models. Use an `lm`/`glm`
extract for parallel mediators or fits you already have, and a `lavaan`
extract for a structural equation model. For a pair of Gaussian
regressions without weights, the formula interface and the `lm`/`glm`
extract use the same coefficients and residual standard deviations. A
`lavaan` fit estimates the residual variances by maximum likelihood
rather than least squares, so its estimate differs slightly in small
samples.

**Next:** read [Cookbook: common
tasks](https://data-wise.github.io/probmed/dev/articles/cookbook.md).
