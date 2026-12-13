# probmed

**probmed** compares outcomes under the treated and control mediator
values while holding treatment fixed. $`P_{med}`$ counts a higher
outcome as 1, a tie as 0.5 and a lower outcome as 0.

**Development documentation** covers the `dev` branch, including
probability sensitivity analysis. The release and development builds
both report version 0.4.2. Use the branch name to distinguish them.

| I want to… | Go to |
|----|----|
| Not sure where to start | [Where to start](https://data-wise.github.io/probmed/dev/articles/start-here.html) |
| Install and run a first example | [Install](#installation) and [Quick example](#quick-example) |
| Do a specific task (intervals, binary models, sensitivity) | [Cookbook](https://data-wise.github.io/probmed/dev/articles/cookbook.html) |
| Pick a confidence interval method | [Choosing a confidence interval](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.html) |
| Understand the other estimands | [Modern estimands](https://data-wise.github.io/probmed/dev/articles/modern-estimands.html) |
| Check how much to trust a result | [Status and known limitations](#status-and-known-limitations) |
| Look up a function | [Reference](https://data-wise.github.io/probmed/dev/reference/index.html) |

## Which function do I need?

| Question | Function |
|----|----|
| How large is the mediated effect, as a probability? | [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md) |
| Does the effect decompose additively enough to interpret one proportion? (experimental) | [`ward_residual()`](https://data-wise.github.io/probmed/dev/reference/ward_residual.md) |
| How does the mediated share change as the treatment-assignment odds are tilted? (experimental) | [`incr_pmed()`](https://data-wise.github.io/probmed/dev/reference/incr_pmed.md) |
| What share of outcome variance is mediated? | [`sobol_pmed()`](https://data-wise.github.io/probmed/dev/reference/sobol_pmed.md) |
| Proportion mediated on a distance scale (binary outcome)? | [`wasserstein_pmed()`](https://data-wise.github.io/probmed/dev/reference/wasserstein_pmed.md) |
| Clustered or multilevel data? | [`rg_flow_contrast()`](https://data-wise.github.io/probmed/dev/reference/rg_flow_contrast.md) |
| What numerator bias would bring a mean-based mediated share to a threshold? | [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md) |
| How does P_med change under residual M-Y correlation or cross-world dependence? (development version) | [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md) |

## Status and known limitations

The core
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
function supports Gaussian and binary models. Check for missing values
before fitting either model. The package requires `medfit` 0.21.3 or
later.

The additional estimators below are experimental and available on
GitHub. For binary outcomes, the Wasserstein proportion can be unstable
near a zero mediation path. Use the Fieller interval and read the
[boundary
guidance](https://data-wise.github.io/probmed/dev/articles/modern-estimands.html#boundary-behavior).

## What is $`P_{med}`$?

Hold treatment fixed at $`x`$ and compare the outcome under $`M(x)`$
with the outcome under $`M(x^*)`$. The score is the probability that the
first outcome is higher, plus half the probability of a tie.

A score of 0.5 is neutral. Higher and lower outcomes can balance even
when the mediator changes the outcome for some people. Whether a higher
outcome is desirable depends on what you measure.

## Installation

For the functions documented here, install the development branch from
GitHub.

``` r

# install.packages("devtools")
devtools::install_github("Data-Wise/probmed", ref = "dev")
```

probmed requires `medfit` 0.21.3 or later from CRAN, which loads with S7
1.0.0. S7 1.0.0 requires R 4.2 or later. On R 4.1.3 the install was
verified with S7 0.2.2 and `medfit` 0.20.0; it has not been rechecked
with `medfit` 0.21.3.

## Quick Example

Simulate a continuous treatment ($`X`$), mediator ($`M`$), outcome
($`Y`$) and covariate ($`C`$), then compute $`P_{med}`$ with a
parametric bootstrap.

Simulate the example data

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

In this example, the estimated score is **0.55** (95% CI 0.53 to 0.572).
With treatment fixed at 1, the model favors a higher outcome under the
treated mediator value. The indirect effect on the outcome scale is
**0.20** (95% CI 0.129 to 0.283).

## Learn more

- [Cookbook](https://data-wise.github.io/probmed/dev/articles/cookbook.html):
  short recipes for common tasks
- [Choosing a confidence
  interval](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.html):
  what each `method` supports, from the calibration study
- [Sensitivity
  analysis](https://data-wise.github.io/probmed/dev/articles/sensitivity-analysis.html):
  tipping bias for mean-based shares and probability scenarios under
  confounding or cross-world dependence (development guide)
- Technical notes: [the P_med
  estimand](https://data-wise.github.io/probmed/dev/articles/technical-note-estimand.html)
  and the [validation
  record](https://data-wise.github.io/probmed/dev/articles/technical-note-validation.html)
- [Working with lavaan
  Models](https://data-wise.github.io/probmed/dev/articles/lavaan-integration.html)
  and [the mediation
  package](https://data-wise.github.io/probmed/dev/articles/mediation-integration.html):
  the other ways to supply fitted models
- [Contributing](https://data-wise.github.io/probmed/dev/CONTRIBUTING.md),
  including how the site and checks run

## Features

Single-mediator plug-in calls honor an explicit `seed`. MBCO is
deterministic and reports numerical statuses in `result@diagnostics`;
only verified likelihood-ratio endpoints set `converged = TRUE`, and
detected disconnected sets or failed profiles return missing interval
bounds. Parallel mediation keeps its legacy inversion path.

For Gaussian models, use an identity link. For binary models, use logit
or probit. Estimates for binary models average over the observed
covariate rows.

The [interval
guide](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.html)
compares the parametric, nonparametric and model-based bootstrap with
MBCO for Gaussian models.

## Modern estimands

These **experimental** methods are available on GitHub. Check the
[verification
status](https://data-wise.github.io/probmed/dev/articles/modern-estimands.html#verification-status)
before interpreting a result.

| Function | Result class | What it estimates |
|----|----|----|
| [`ward_residual()`](https://data-wise.github.io/probmed/dev/reference/ward_residual.md) | `GaugePmedResult` | Gauge-calibrated P_med (residual over observed effect) with weak-identification gates |
| [`incr_pmed()`](https://data-wise.github.io/probmed/dev/reference/incr_pmed.md), [`incr_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/incr_sensitivity.md) | `IncrPmedResult` | Incremental P_med and its per-delta tipping analysis |
| [`sobol_pmed()`](https://data-wise.github.io/probmed/dev/reference/sobol_pmed.md) | `SobolPmedResult` | Sobol variance-scale P_med |
| [`wasserstein_pmed()`](https://data-wise.github.io/probmed/dev/reference/wasserstein_pmed.md) | `WassersteinPmedResult` | Wasserstein proportion mediated |
| [`rg_flow_contrast()`](https://data-wise.github.io/probmed/dev/reference/rg_flow_contrast.md) | `RgFlowResult` | Scale-indexed NIE/TE with cluster-robust inference |
| [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md) | `PmedSensitivity` | Tipping bias for a mean-based indirect-to-total effect ratio |
| [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md) | `PmedProbabilitySensitivity` | Sensitivity to residual correlation or cross-world dependence, including Gaussian and class A ranges (development version) |
| [`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md), [`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md) | data frame | Which sensitivity analysis answers which question (development version) |
