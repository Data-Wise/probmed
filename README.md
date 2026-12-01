# probmed

**probmed** computes **$P_{med}$**, a probabilistic effect size for mediation: the chance that
shifting the mediator from its control to its treated level leaves a person better off. It is
scale-free, lies between 0 and 1, and is 0.5 when there is no mediation.

## What is $P_{med}$?

With treatment held at its treated level $x$ for both potential outcomes, $P_{med}$ is the probability
that the outcome when the mediator takes its treated level $M(x)$ exceeds the outcome when it takes its
control level $M(x^*)$, with ties counted as one half:
$P(Y(x, M(x)) > Y(x, M(x^*))) + \tfrac12 P(Y(x, M(x)) = Y(x, M(x^*)))$.
The direct effect cancels, so $P_{med}$ is mediation-only.

- **Scale-free**: interpretable regardless of the units of $X$, $M$ or $Y$.
- **Bounded**: between 0 and 1, with 0.5 meaning no mediation effect.
- **Beyond linear models**: Gaussian (identity link) and binary (logit or probit link) mediators and
  outcomes, with covariates. Other families, interactions and transformed treatment or mediator terms
  are rejected with an informative error rather than simulated incorrectly.

## Installation

```r
# install.packages("pak")
pak::pak("data-wise/probmed")
```

probmed requires `medfit` 0.21.3 or later from CRAN.

## Quick example

```r
library(probmed)

set.seed(123)
n <- 300
data <- data.frame(X = rnorm(n), C = rnorm(n))
data$M <- 0.5 * data$X + 0.3 * data$C + rnorm(n)
data$Y <- 0.4 * data$M + 0.2 * data$X + 0.2 * data$C + rnorm(n)

result <- pmed(
  Y ~ X + M + C,             # outcome model
  formula_m = M ~ X + C,     # mediator model
  data = data,
  treatment = "X",
  mediator = "M",
  method = "parametric_bootstrap",
  n_boot = 1000,
  seed = 42
)
print(result)
summary(result)
```

## Methods

`pmed(method = )` supports `"plugin"` (point estimate), `"parametric_bootstrap"`,
`"nonparametric_bootstrap"`, `"mbco"` (deterministic likelihood-ratio interval for Gaussian models) and
`"model_bootstrap"` (binary mediators or outcomes with covariates). Pass `seed` to every call.

`pmed()` also accepts a `medfit::MediationData` object from `extract_mediation()`, so fitted lavaan and
mediation-package models can be supplied directly.
