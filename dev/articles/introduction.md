# Introduction to probmed

[Home](https://data-wise.github.io/probmed/dev/) › Introduction to
probmed

**Use this when:** you want to compute P_med for the first time from lm
or glm models.

## Overview

The `probmed` package provides a framework for computing
**\\P\_{med}\\**, the probability of mediated shift: a scale-free
probabilistic effect size for causal mediation analysis. Unlike
traditional effect sizes like the “Proportion Mediated” (\\P_M\\), which
can be unstable or difficult to interpret (especially with inconsistent
mediation or non-linear models), \\P\_{med}\\ offers a clear
probabilistic interpretation.

### What is \\P\_{med}\\?

\\P\_{med}\\ is defined with treatment held at its treated level \\x\\
for both potential outcomes, so only the mediator varies. It is the
probability that the outcome under the mediator’s treated level exceeds
the outcome under its control level, with ties counted as one half.

Mathematically, for a treatment \\X\\ (treated \\x\\, control \\x^\*\\),
mediator \\M\\, and outcome \\Y\\:

\\ P\_{med} = P(Y(x, M(x)) \> Y(x, M(x^\*))) + \tfrac{1}{2} P(Y(x, M(x))
= Y(x, M(x^\*))) \\

Only the mediator input varies. The shared treatment term cancels for an
additive Gaussian outcome. With a binary outcome it can change the risk
difference.

Key advantages:

1.  **Scale-Free**: It does not depend on the units of \\Y\\ or \\M\\.
2.  **Bounded**: It ranges from 0 to 1, with 0.5 as the neutral score.
3.  **Robust**: It works well for both linear and generalized linear
    models (GLMs).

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

This installs the latest release from the Data-Wise r-universe.

This site documents the development version. Install it from GitHub:

``` r

# install.packages("pak")
pak::pak("Data-Wise/probmed@dev")
```

probmed requires `medfit` 0.32.0 or later, which is not on CRAN. Both
commands above install it too. S7 1.0.0 needs R 4.2 or later.

## Basic Example: Linear Mediation

Let’s demonstrate `probmed` with a simple linear mediation model. We
will simulate data where \\X\\ affects \\M\\, and both \\X\\ and \\M\\
affect \\Y\\.

### 1. Simulate Data

``` r

library(probmed)

set.seed(123)
n <- 500

# Confounder / Covariate
C <- rnorm(n)

# Treatment (Continuous)
X <- rnorm(n)

# Mediator: M ~ X + C
# Path a = 0.5
M <- 0.5 * X + 0.3 * C + rnorm(n)

# Outcome: Y ~ M + X + C
# Path b = 0.4, Path c' = 0.2
Y <- 0.4 * M + 0.2 * X + 0.2 * C + rnorm(n)

data <- data.frame(X, M, Y, C)
head(data)
```

### 2. Estimate \\P\_{med}\\

To estimate \\P\_{med}\\, we use the
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
function. We need to specify:

- The **outcome model** formula (`Y ~ ...`).
- The **mediator model** formula (`formula_m = ...`).
- The names of the **treatment** and **mediator** variables.

By default
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
compares treatment 1 with treatment 0. Code a two-group treatment as
0/1. For a continuous treatment, as here, set `x_ref` and `x_value` to
the two values you want to compare; see [Choose the treatment
contrast](https://data-wise.github.io/probmed/dev/articles/cookbook.html#choose-the-treatment-contrast).

We will use the **parametric bootstrap** method for inference, which is
fast and accurate for standard models.

``` r

result <- pmed(
    Y ~ X + M + C, # Outcome model
    formula_m = M ~ X + C, # Mediator model
    data = data,
    treatment = "X",
    mediator = "M",
    method = "parametric_bootstrap",
    n_boot = 1000, # Number of bootstrap samples
    seed = 42
)
```

### 3. Interpret Results

We can print and summarize the results.

``` r

print(result)
```

The output shows the estimated \\P\_{med}\\ and the natural indirect
effect with their 95% confidence intervals.

**Understanding the Output:**

- **\\P\_{med}\\ estimate.** A value of 0.535 means that, with treatment
  held fixed, the probability of a higher outcome under the treated
  mediator value plus half the probability of a tie is 0.535.
- **Natural indirect effect (NIE)**: How much the mean outcome changes
  when only the mediator moves from its control to its treated value,
  here in the units of `Y`. For linear models it is the product of
  coefficients \\a \times b\\ times the treatment contrast.
- **Confidence Intervals**: Each interval has its own null value, 0.50
  for \\P\_{med}\\ and 0 for the NIE. Decide before the analysis which
  one you will report as the test.

**What a causal reading needs.** The interval does not test the causal
assumptions. Reading \\P\_{med}\\ as a causal effect requires no
unmeasured confounding of the treatment-mediator, treatment-outcome and
mediator-outcome relations, and no mediator-outcome confounder that the
treatment affects. \\P\_{med}\\ also takes the mediator draws under
treatment and control as independent. See the [technical
note](https://data-wise.github.io/probmed/dev/articles/technical-note-estimand.html#identification)
and [Sensitivity
analysis](https://data-wise.github.io/probmed/dev/articles/sensitivity-analysis.md).

Output of the call above:

    P_med: Probability of Mediated Shift
    ====================================

    Estimate: 0.535
    95% CI: [ 0.521 ,  0.55 ]

    Natural Indirect Effect (outcome scale):
    Estimate: 0.13
    95% CI: [ 0.0767 ,  0.185 ]

    Inference: parametric_bootstrap
    P_med: exact
    Bootstrap samples: 1000

    Treatment contrast: X = 1 vs. X* = 0

    Interpretation:
      Compare Y(1, M(1)) with Y(1, M(0)).
      P_med = P(first outcome is higher) + 0.5 * P(tie).

You can also get a more detailed summary including bootstrap
distribution statistics:

``` r

summary(result)
```

And visualize the bootstrap distribution
([`plot()`](https://rdrr.io/r/graphics/plot.default.html) needs a
bootstrap method; `"plugin"` and `"mbco"` have no draws):

``` r

plot(result)
```

### Model-based bootstrap (opt-in)

`method = "model_bootstrap"` simulates complete synthetic datasets from
the fitted mediator and outcome models, with the observed treatment and
covariate rows held fixed, refits both equations on the same rows, and
recomputes \\P\_{med}\\. Unlike the parametric bootstrap, it
re-estimates the residual scales as well as the coefficients. The
estimate is the fitted-model plug-in; the percentile interval is
reported only when at least 99% of the draws are valid (see
`result@diagnostics`). It is not the default. In our simulations, how
often its interval contained the true value depended on the sample size
and the model; see [Choosing a confidence
interval](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.md)
before reporting it.

``` r

result_mb <- pmed(
  Y ~ X + M + C,
  formula_m = M ~ X + C,
  data = data,
  treatment = "X",
  mediator = "M",
  method = "model_bootstrap",
  n_boot = 1000,
  seed = 1
)
result_mb@diagnostics$interval_status
```

### MBCO intervals (deterministic)

For Gaussian models you can use the Model-Based Constrained Optimization
(MBCO) interval, which inverts a likelihood-ratio test instead of
resampling — so it is deterministic and needs no `n_boot` or `seed`:

``` r

result_mbco <- pmed(
  Y ~ X + M + C,
  formula_m = M ~ X + C,
  data = data,
  treatment = "X",
  mediator = "M",
  method = "mbco"
)
print(result_mbco)
```

MBCO returns likelihood-ratio intervals for both P_med and the indirect
effect `a*b`. It supports a Gaussian outcome and mediator (with
covariates); use bootstrap methods for binary responses with logit or
probit links. Check that the printed interval status reads `ok`: a
missing bound means that no verified endpoint was found. [Choosing a
confidence
interval](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.html#mbco)
describes its coverage and numerical checks.

## Advanced Example: Binary Outcome (GLM)

`probmed` is particularly valuable when dealing with non-linear models
where traditional coefficients are on different scales (e.g., logit
scale for binary outcomes). \\P\_{med}\\ provides a scale-free
interpretation, and the natural indirect effect gives the difference in
risk. Let’s look at a case with a **binary outcome**.

### 1. Simulate Binary Data

``` r

set.seed(456)
n <- 500
X <- rnorm(n)
M <- 0.5 * X + rnorm(n)

# Outcome is binary (Logistic model)
# logit(P(Y=1)) = 0.5*M + 0.2*X
logits <- 0.5 * M + 0.2 * X
probs <- 1 / (1 + exp(-logits))
Y_bin <- rbinom(n, 1, probs)

data_bin <- data.frame(X, M, Y_bin)
```

### 2. Estimate with GLM

We simply specify `family_y = binomial()` to tell `probmed` that the
outcome model is a logistic regression.

``` r

result_bin <- pmed(
    Y_bin ~ X + M,
    formula_m = M ~ X,
    data = data_bin,
    family_y = binomial(), # Specify binomial family
    treatment = "X",
    mediator = "M",
    method = "parametric_bootstrap",
    n_boot = 1000,
    seed = 42
)

print(result_bin)
```

The indirect-effect part of the output is

    Natural Indirect Effect (risk difference):
    Estimate: 0.0616
    95% CI: [ 0.0398 ,  0.0841 ]

    Product of Coefficients (fitted scales):
    Estimate: 0.272
    95% CI: [ 0.168 ,  0.385 ]

Moving only the mediator from its control to its treated value raises
the risk of `Y_bin = 1` by about 6 percentage points. The product of
coefficients is on the log-odds scale here, so it is shown separately.

For binary outcomes, a tie means both outcomes are 0 or both are 1. The
score counts each tie as one half, so \\\mathrm{NIE} = 2 P\_{med} - 1\\.
In a bootstrap this holds for every draw, the estimates and the interval
limits.

**Next:** read [Choosing a confidence
interval](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.md).
