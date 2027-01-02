

<!-- README.md is generated from README.qmd. Please edit that file -->

# probmed <img src="man/figures/logo.png" align="right" height="139" />

<!-- badges: start -->

[![r-universe and GitHub, not on CRAN](https://img.shields.io/badge/r--universe%20and%20GitHub-not%20on%20CRAN-lightgrey.svg)](#installation)
[![Repo Status](https://www.repostatus.org/badges/latest/active.svg)](https://www.repostatus.org/#active)
[![Website Status](https://github.com/data-wise/probmed/actions/workflows/pkgdown.yaml/badge.svg)](https://github.com/data-wise/probmed/actions/workflows/pkgdown.yaml)
[![R-hub](https://github.com/data-wise/probmed/actions/workflows/rhub.yaml/badge.svg)](https://github.com/data-wise/probmed/actions/workflows/rhub.yaml)
[![r-universe](https://data-wise.r-universe.dev/probmed/badges/version)](https://data-wise.r-universe.dev/probmed)
<!-- badges: end -->

**probmed** compares outcomes under the treated and control mediator values
while holding treatment fixed. $P_{med}$ counts a higher outcome as 1,
a tie as 0.5 and a lower outcome as 0.

**probmed** contains `pmed()`, the sensitivity tools (`pmed_sensitivity()`, `pmed_probability_sensitivity()`, `sensitivity_catalog()`, `sensitivity_info()`), parallel mediation and the `multilevel_designs` data. Earlier GitHub releases (v0.3.0 to v0.4.2) include additional experimental estimators that are not developed here.

| I want to… | Go to |
|----|----|
| Not sure where to start | [Where to start](https://data-wise.github.io/probmed/articles/start-here.html) |
| Install and run a first example | [Install](#installation) and [Quick example](#quick-example) |
| Do a specific task (intervals, binary models) | [Cookbook](https://data-wise.github.io/probmed/articles/cookbook.html) |
| Pick a confidence interval method | [Choosing a confidence interval](https://data-wise.github.io/probmed/articles/confidence-intervals.html) |
| Check how much to trust a result | [Status and known limitations](#status-and-known-limitations) |
| Look up a function | [Reference](https://data-wise.github.io/probmed/reference/index.html) |

## Which function do I need?

`pmed()` computes $P_{med}$. Give it two model formulas and your data, or models that you already fitted, through `extract_mediation()`. The result has the estimate and, when the method can give one, a confidence interval. Use `print()`, `summary()`, `confint()` and `as.data.frame()` on it, and `plot()` after a bootstrap.

## Status and known limitations

`pmed()` supports Gaussian and binary models. For a Gaussian mediator and outcome it also accepts a treatment-by-mediator interaction `X:M`, with the outcome-model treatment level set by `outcome_treatment`. Check for missing values before fitting either model. For models fitted outside `pmed()`, pass `data =` to `extract_mediation()` so that `pmed()` can check them against an unweighted refit. Write an interaction in the formula: a product column such as `X * M` entered as a covariate gives a wrong result, and `pmed()` does not find every such column. A `lavaan` extract is not checked for sampling weights. The package requires `medfit` 0.21.3 or later.

## What is $P_{med}$?

Hold treatment fixed at $x$ and compare the outcome under $M(x)$ with the outcome under $M(x^*)$. The score is the probability that the first outcome is higher, plus half the probability of a tie.

A score of 0.5 is neutral. Higher and lower outcomes can balance even when the mediator changes the outcome for some people. Whether a higher outcome is desirable depends on what you measure.

## Installation

``` r
install.packages(
  "probmed",
  repos = c(
    "https://data-wise.r-universe.dev",
    "https://cloud.r-project.org"
  )
)
```

This installs the latest release from the Data-Wise r-universe. You can also install it from GitHub with
[pak](https://pak.r-lib.org). Add `@dev` after the name for the `dev` branch, or `@` and a
[release](https://github.com/Data-Wise/probmed/releases) tag for a fixed version:

``` r
pak::pak("Data-Wise/probmed")
```

probmed requires `medfit` 0.32.0 or later, which is not on CRAN. Both commands above install it too. S7 1.0.0 needs R 4.2 or later.

## Quick Example

Simulate a continuous treatment ($X$), mediator ($M$), outcome ($Y$) and covariate ($C$), then compute $P_{med}$ with a parametric bootstrap.

<details>

<summary>

Simulate the example data
</summary>

``` r
library(probmed)

set.seed(123)
n <- 300
data <- data.frame(X = rnorm(n), C = rnorm(n))

# Mediator model: M ~ X + C
data$M <- 0.5 * data$X + 0.3 * data$C + rnorm(n)

# Outcome model: Y ~ M + X + C
data$Y <- 0.4 * data$M + 0.2 * data$X + 0.2 * data$C + rnorm(n)
```

</details>

``` r
result <- pmed(
  Y ~ X + M + C,             # Outcome model formula
  formula_m = M ~ X + C,     # Mediator model formula
  data = data,
  treatment = "X",
  mediator = "M",
  method = "parametric_bootstrap",
  n_boot = 1000,
  seed = 42
)
```

``` r
print(result)
summary(result)
```

In this example, the estimated score is **0.55** (95% CI 0.533 to 0.569).
With treatment fixed at 1, the model favors a higher outcome under the treated mediator value. The indirect effect on the outcome scale is **0.20** (95% CI 0.132 to 0.279).

## Learn more

- [Cookbook](https://data-wise.github.io/probmed/articles/cookbook.html): short recipes for common tasks
- [Choosing a confidence interval](https://data-wise.github.io/probmed/articles/confidence-intervals.html): what each `method` supports, from our simulation studies
- Technical note: [the P_med estimand](https://data-wise.github.io/probmed/articles/technical-note-estimand.html)
- [Working with lavaan Models](https://data-wise.github.io/probmed/articles/lavaan-integration.html) and [the mediation package](https://data-wise.github.io/probmed/articles/mediation-integration.html): the other ways to supply fitted models
- [Contributing](.github/CONTRIBUTING.md), including how the site and checks run

## Features

$P_{med}$ is computed without simulation, so a plug-in estimate does not depend on a `seed`. MBCO is deterministic and
reports numerical statuses in `result@diagnostics`; only verified likelihood-ratio
endpoints set `converged = TRUE`, and detected disconnected sets or failed profiles
return missing interval bounds.

For Gaussian models, use an identity link. For binary models, use logit or probit. Estimates for binary models average over the observed covariate rows.

The [interval guide](https://data-wise.github.io/probmed/articles/confidence-intervals.html) compares the parametric, nonparametric and model-based bootstrap with MBCO for Gaussian models; `method = "model_bootstrap"` also supports binary models with logit or probit links.
