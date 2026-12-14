# Introduction to probmed

[Home](https://data-wise.github.io/probmed/) › Introduction to probmed

**Use this when:** you want to compute P_med for the first time from lm
or glm models.

## Overview

The `probmed` package provides a framework for computing
**\\P\_{med}\\**, a scale-free probabilistic effect size for causal
mediation analysis. Unlike traditional effect sizes like the “Proportion
Mediated” (\\P_M\\), which can be unstable or difficult to interpret
(especially with inconsistent mediation or non-linear models),
\\P\_{med}\\ offers a clear probabilistic interpretation.

### What is \\P\_{med}\\?

\\P\_{med}\\ is defined with treatment held at its treated level \\x\\
for both potential outcomes, so only the mediator varies. It is the
probability that the outcome under the mediator’s treated level exceeds
the outcome under its control level, with ties counted as one half.

Mathematically, for a treatment \\X\\ (treated \\x\\, control \\x^\*\\),
mediator \\M\\, and outcome \\Y\\:

\\ P\_{med} = P(Y(x, M(x)) \> Y(x, M(x^\*))) + \tfrac{1}{2} P(Y(x, M(x))
= Y(x, M(x^\*))) \\

The direct effect of \\X\\ on \\Y\\ cancels, because \\X\\ is the same
in both potential outcomes, so \\P\_{med}\\ is mediation-only.

Key advantages:

1.  **Scale-Free**: It does not depend on the units of \\Y\\ or \\M\\.
2.  **Bounded**: It ranges from 0 to 1, with 0.5 as the neutral score.
3.  **Robust**: It works well for both linear and generalized linear
    models (GLMs).

## Installation

Install the tagged GitHub release to reproduce these examples.

``` r

# install.packages("devtools")
devtools::install_github("Data-Wise/probmed", ref = "v0.4.2")
```

probmed requires `medfit` 0.21.3 or later from CRAN, which loads with S7
1.0.0. S7 1.0.0 requires R 4.2 or later. On R 4.1.3 the install was
verified with S7 0.2.2 and `medfit` 0.20.0; it has not been rechecked
with `medfit` 0.21.3.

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
[`pmed()`](https://data-wise.github.io/probmed/reference/pmed.md)
function. We need to specify:

- The **outcome model** formula (`Y ~ ...`).
- The **mediator model** formula (`formula_m = ...`).
- The names of the **treatment** and **mediator** variables.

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

The output shows both the estimated \\P\_{med}\\ and the traditional
Indirect Effect with their 95% confidence intervals.

**Understanding the Output:**

- **\\P\_{med}\\ estimate.** A value of 0.56 means that, with treatment
  held fixed, the probability of a higher outcome under the treated
  mediator value plus half the probability of a tie is 0.56.
- **Indirect Effect (IE)**: The traditional product-of-coefficients (\\a
  \times b\\) measure, useful for comparing with other mediation
  analyses.
- **Confidence Intervals**: If the \\P\_{med}\\ CI excludes 0.50, or if
  the IE CI excludes 0, the mediation effect is statistically
  significant.

Example output:

    P_med: Probability of Mediated Shift
    ====================================

    Estimate: 0.563
    95% CI: [0.520, 0.605]

    Indirect Effect (Product of Coefficients):
    Estimate: 0.198
    95% CI: [0.134, 0.268]

    Inference: parametric_bootstrap
    Bootstrap samples: 1000

You can also get a more detailed summary including bootstrap
distribution statistics:

``` r

summary(result)
```

And visualize the bootstrap distribution:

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
`result@diagnostics`). It is not the default, and its coverage has not
yet been calibrated.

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

At the exact null, the Gaussian procedure compares the reduced models
`a = 0` and `b = 0` and retains their maximum likelihood. This repair
does not establish coverage calibration; the expanded validation plan
remains pending.

Single-mediator MBCO uses ML SSE/n residual variances consistently in
its point estimate and likelihood. Inspect `result@diagnostics` for
endpoint and interval status. Truncated bounds are not verified LR
roots; detected disconnected sets and numerical failures return missing
bounds. A full bounded-domain scan checks re-entry at its recorded
resolution, but it can miss narrower components. The parallel-mediator
implementation retains its legacy inversion behavior.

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
covariates); for binary or other non-Gaussian models, use the bootstrap
methods.

## Advanced Example: Binary Outcome (GLM)

`probmed` is particularly valuable when dealing with non-linear models
where traditional coefficients are on different scales (e.g., logit
scale for binary outcomes). \\P\_{med}\\ provides a scale-free
interpretation, while the Indirect Effect gives the traditional measure
for comparison. Let’s look at a case with a **binary outcome**.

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

The interpretation remains the same: \\P\_{med}\\ is the probability of
the outcome being “better” (higher latent utility or probability class)
due to mediation.

## Conclusion

The `probmed` package makes it easy to compute interpretable, scale-free
effect sizes for mediation analysis. Whether you are working with simple
linear models or complex GLMs, \\P\_{med}\\ provides a unified metric
for understanding the magnitude of indirect effects.

**Next:** read [Choosing a confidence
interval](https://data-wise.github.io/probmed/articles/confidence-intervals.md).
