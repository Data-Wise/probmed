# Integration with the mediation Package

[Home](https://data-wise.github.io/probmed/dev/) › Integration with the
mediation Package

**Use this when:** you have results from the mediation package.

`probmed` works alongside the `mediation` package.
[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
has no method for the object that
[`mediation::mediate()`](https://rdrr.io/pkg/mediation/man/mediate.html)
returns, so pass
[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
the same `lm`/`glm` models that you passed to
[`mediate()`](https://rdrr.io/pkg/mediation/man/mediate.html). The two
packages then report complementary summaries of one pair of fitted
models.

## Prerequisites

Ensure you have both `probmed` and `mediation` installed:

``` r

install.packages("mediation")
# probmed is distributed on GitHub, not CRAN
# install.packages("devtools")
devtools::install_github("Data-Wise/probmed")
```

Load the packages:

``` r

library(probmed)
library(mediation)
```

## Basic Usage

The workflow has four steps:

1.  Fit the mediator and outcome models with
    [`lm()`](https://rdrr.io/r/stats/lm.html) or
    [`glm()`](https://rdrr.io/r/stats/glm.html).
2.  Run
    [`mediation::mediate()`](https://rdrr.io/pkg/mediation/man/mediate.html)
    on these models, if you also want its estimates.
3.  Pass the two models and the data to
    [`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md).
4.  Compute
    [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md).

### Example: Linear Mediation

``` r

# Simulate data
set.seed(123)
n <- 100
data <- data.frame(X = rnorm(n), C = rnorm(n))
data$M <- 0.5 * data$X + 0.3 * data$C + rnorm(n)
data$Y <- 0.4 * data$M + 0.2 * data$X + 0.1 * data$C + rnorm(n)

# 1. Fit models
model_m <- lm(M ~ X + C, data = data)
model_y <- lm(Y ~ M + X + C, data = data)

# 2. Run mediate
# We use boot=FALSE here for speed, but you can use bootstrap in mediate()
med_out <- mediate(model_m, model_y, treat = "X", mediator = "M", boot = FALSE)
summary(med_out)

# 3. Extract the mediation structure from the same two models
extract <- extract_mediation(
  model_m, model_y = model_y,
  treatment = "X", mediator = "M",
  data = data
)
print(extract)

# 4. Compute P_med
pmed(extract, method = "parametric_bootstrap", n_boot = 200)
```

## Why use probmed with mediation?

While the `mediation` package provides excellent tools for estimating
natural direct and indirect effects (ADE and ACME), `probmed` adds the
**Probabilistic Index of Mediation (\\P\_{med}\\)**.

\\P\_{med}\\ complements the effect estimates from `mediation` with a
scale-free measure. For the same individual, it compares the two
potential outcomes under the treated and control mediator values while
holding treatment fixed at its treated level. It gives full credit to a
higher outcome under the treated mediator value and half credit to a
tie.

Pass `data =` to
[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md).
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
then checks the extract against an unweighted refit of those data and
stops when weights, an offset, a `subset` or different rows changed a
compared coefficient or residual standard deviation by more than a
relative tolerance of \\10^{-6}\\ (scaled to the units of the data).
Weights or an offset whose effect stays within that tolerance are not
detected. Without `data =`, it warns that it could not run this check
(see
[Troubleshooting](https://data-wise.github.io/probmed/dev/articles/troubleshooting.html#the-extract-does-not-match-its-data)).
The formula interface fits and checks both models in one call:

``` r

pmed(Y ~ X + M + C, formula_m = M ~ X + C, data = data,
     treatment = "X", mediator = "M",
     method = "parametric_bootstrap", n_boot = 200)
```

## Supported Models

[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
supports the models that
[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
accepts and
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
can evaluate: a Gaussian or binary (logit or probit) mediator model and
a Gaussian or binary outcome model, fitted with
[`lm()`](https://rdrr.io/r/stats/lm.html) or
[`glm()`](https://rdrr.io/r/stats/glm.html). Other models that
[`mediate()`](https://rdrr.io/pkg/mediation/man/mediate.html) accepts,
such as generalized additive models or quantile regressions, are not
supported.

### Example: Binary Outcome (GLM)

``` r

# Simulate binary outcome
data$Y_prob <- plogis(0.4 * data$M + 0.2 * data$X)
data$Y_bin <- rbinom(n, 1, data$Y_prob)

# Fit models
model_m <- lm(M ~ X + C, data = data)
model_y <- glm(Y_bin ~ M + X + C, data = data, family = binomial)

# Run mediate
med_out_bin <- mediate(model_m, model_y, treat = "X", mediator = "M", boot = FALSE)

# Extract and compute P_med
extract_bin <- extract_mediation(
  model_m, model_y = model_y,
  treatment = "X", mediator = "M",
  data = data
)
pmed(extract_bin, method = "parametric_bootstrap", n_boot = 200)
```

**Next:** read [Comparing probmed
Workflows](https://data-wise.github.io/probmed/dev/articles/package-comparison.md).
