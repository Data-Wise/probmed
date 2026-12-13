# probmed

**probmed** computes **$`P_{med}`$**, a probabilistic effect size for
mediation: the chance that shifting the mediator from its control to its
treated level leaves a person better off. It is scale-free, lies between
0 and 1, and is 0.5 when there is no mediation.

| I want to… | Go to |
|----|----|
| Not sure where to start | [Where to start](https://data-wise.github.io/probmed/articles/start-here.html) |
| Install and run a first example | [Install](#installation) and [Quick example](#quick-example) |
| Do a specific task (intervals, binary models, sensitivity) | [Cookbook](https://data-wise.github.io/probmed/articles/cookbook.html) |
| Pick a confidence interval method | [Choosing a confidence interval](https://data-wise.github.io/probmed/articles/confidence-intervals.html) |
| Understand the other estimands | [Modern estimands](https://data-wise.github.io/probmed/articles/modern-estimands.html) |
| Check how much to trust a result | [Status and known limitations](#status-and-known-limitations) |
| Look up a function | [Reference](https://data-wise.github.io/probmed/reference/index.html) |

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

Install a published version from [GitHub
releases](https://github.com/Data-Wise/probmed/releases). The full suite
passed with medfit 0.3.2 and 0.12.0 after the missing-value fix in
probmed 0.4.1. The guard also passed its focused check with medfit
0.10.0. It checks the input before medfit can omit rows with missing
values. For the binary Wasserstein proportion mediated, estimation near
an exactly zero mediation path is hard: the plug-in bias is of order
$`n^{-1/4}`$, none of the point estimators tested met the frozen bias
gate (\|bias\|/SD \< .10) there, and that gate was shown to be
infeasible for any estimator with values in \[0, 1\] in the zero-direct
and weak-direct cells at n = 500, and the Fieller interval is the
supported uncertainty statement. See the [boundary article
section](https://data-wise.github.io/probmed/articles/modern-estimands.html#boundary-behavior)
and `docs/reports/REPORT-boundary-point-risk-2026-10-21.md`.

## What is $`P_{med}`$?

$`P_{med}`$ offers an intuitive alternative to traditional mediation
effect sizes. With treatment held at its treated level $`x`$ for both
potential outcomes, it is the probability that the outcome when the
mediator takes its treated level $`M(x)`$ exceeds the outcome when it
takes its control level $`M(x^*)`$, with ties counted as one half:
$`P(Y(x, M(x)) > Y(x, M(x^*))) + \tfrac12 P(Y(x, M(x)) = Y(x, M(x^*)))`$.
The direct effect cancels, so $`P_{med}`$ is mediation-only.

Unlike the “Proportion Mediated” or simple indirect effect coefficients,
$`P_{med}`$: \* **Is Scale-Free**: Interpretable regardless of the units
of measurement for $`X`$, $`M`$, or $`Y`$. \* **Is Bounded**: Always
falls between 0 and 1, with 0.5 meaning no mediation effect, making it
comparable across studies. \* **Handles Non-Linearity**: Can be extended
to Generalized Linear Models (GLMs) where coefficients are not directly
comparable.

## Installation

Install from the [Data-Wise
r-universe](https://data-wise.r-universe.dev) — no compiler needed, and
dependencies (e.g. `medfit`) resolve automatically:

``` r

install.packages("probmed", repos = "https://data-wise.r-universe.dev")
```

Or install the development version from
[GitHub](https://github.com/data-wise/probmed):

``` r

# install.packages("devtools")
devtools::install_github("data-wise/probmed")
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
#>
#> P_med: Probability of Mediated Shift
#> ====================================
#>
#> Estimate: 0.55
#> 95% CI: [0.53, 0.572]
#>
#> Indirect Effect (Product of Coefficients):
#> Estimate: 0.2
#> 95% CI: [0.129, 0.283]
#>
#> Inference: parametric_bootstrap
#> Bootstrap samples: 1000
#>
#> Treatment contrast: X = 1 vs. X* = 0
#>
#> Interpretation:
#>   P(Y(1, M(1)) > Y(1, M(0))) = 0.55
#>   P that the mediator shift (M(0) -> M(1)) leaves a random individual better off, holding X = 1.

summary(result)
```

**Interpretation**: - **$`P_{med}`$ = 0.55**: Holding treatment at
$`X = 1`$, there is a 55% probability that the outcome under the treated
mediator level exceeds the outcome under the control mediator level.
Since 0.50 represents “no mediation effect”, this indicates a modest
positive mediation effect. - **Indirect Effect = 0.2**: The traditional
product-of-coefficients indirect effect ($`a \times b`$) quantifies the
average change in outcome due to the mediated path.

## Learn more

- [Cookbook](https://data-wise.github.io/probmed/articles/cookbook.html):
  short recipes for common tasks
- [Choosing a confidence
  interval](https://data-wise.github.io/probmed/articles/confidence-intervals.html):
  what each `method` supports, from the calibration study
- [Sensitivity
  analysis](https://data-wise.github.io/probmed/dev/articles/sensitivity-analysis.html):
  tipping bias for mean-based shares and probability scenarios under
  confounding or cross-world dependence (development guide)
- Technical notes: [the P_med
  estimand](https://data-wise.github.io/probmed/articles/technical-note-estimand.html)
  and the [validation
  record](https://data-wise.github.io/probmed/articles/technical-note-validation.html)
- [Working with lavaan
  Models](https://data-wise.github.io/probmed/articles/lavaan-integration.html)
  and [the mediation
  package](https://data-wise.github.io/probmed/articles/mediation-integration.html):
  the other ways to supply fitted models
- [Contributing](https://data-wise.github.io/probmed/dev/CONTRIBUTING.md),
  including how the site and checks run

## Features

Single-mediator plug-in calls honor an explicit `seed`. MBCO is
deterministic and reports numerical statuses in `result@diagnostics`;
only verified likelihood-ratio endpoints set `converged = TRUE`, and
detected disconnected sets or failed profiles return missing interval
bounds. Parallel mediation keeps its legacy inversion path.

- **Flexible Modeling**: Gaussian (identity link) and binary (logit or
  probit link) mediators and outcomes, with covariates. Binary models
  are standardized over the observed covariate rows. Other families
  (Poisson, ordinal, …), interactions and transformed treatment/mediator
  terms are rejected with an informative error rather than simulated
  incorrectly.
- **Comprehensive Effect Reporting**: Provides both $`P_{med}`$
  (probabilistic effect size) and the traditional Indirect Effect
  ($`a \times b`$) with bootstrap confidence intervals.
- **Robust Inference**: Implements multiple methods for constructing
  confidence intervals:
  - **Parametric Bootstrap**: Efficient and accurate for large samples
    with known distributions.
  - **Nonparametric Bootstrap**: Robust to distributional assumptions
    (resampling-based).
  - **Plug-in Estimator**: Fast point estimation.
  - **MBCO** (Gaussian): deterministic likelihood-ratio interval with
    verified endpoints. No undercoverage failure was detected under the
    study’s decision rule in the reported finite calibration design;
    this is not a uniform coverage guarantee. It can be conservative
    near the double null; `@diagnostics$pmed$near_double_null` flags the
    core of this region.
  - **Model-based bootstrap** (opt-in, `method = "model_bootstrap"`):
    refits both equations on data simulated from the fitted models, so
    residual scales are re-estimated too. Coverage varies by design; see
    `docs/reports/CALIBRATION-2026-10-14.md` in the repository.
- **Modern Architecture**: Built on the **S7** object-oriented system,
  ensuring type safety, stability, and easy extensibility.
- **Ecosystem Integration**: Works seamlessly with popular R packages:
  - **lavaan**: Extract from fitted Structural Equation Models (the
    variables in the models must be complete; see [Working with lavaan
    Models](https://data-wise.github.io/probmed/articles/lavaan-integration.html))
  - **mediation**: Direct integration with `mediate()` objects
  - Standard **lm/glm**: Native support for regression models
- **User-Friendly Interface**: Designed to work with standard R
  `formula` interfaces and `data.frame` inputs.

## Modern estimands

Beyond the core
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md),
the package ships cross-fitted, influence-function-based estimators,
each with its own S7 result class. These estimators are
**experimental**: they are not yet published or fully verified, and they
are available from GitHub releases only. See the [Modern estimands
article](https://data-wise.github.io/probmed/articles/modern-estimands.html)
for details and caveats, and its [verification
status](https://data-wise.github.io/probmed/articles/modern-estimands.html#verification-status)
table for what each has and has not been checked against.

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
