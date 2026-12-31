# Working with lavaan Models

[Home](https://data-wise.github.io/probmed/dev/) › Working with lavaan
Models

**Use this when:** you have a fitted lavaan model.

`probmed` reads mediation models fitted with `lavaan`, the R package for
structural equation modeling (SEM). This article shows how to extract
the mediation structure from a `lavaan` model and compute the
probability of mediated shift (\\P\_{med}\\).

## Prerequisites

[Install
probmed](https://data-wise.github.io/probmed/dev/articles/introduction.html#installation)
from r-universe or GitHub (it is not on CRAN), and `lavaan` from CRAN:

``` r

install.packages("lavaan")
```

Load the packages:

``` r

library(probmed)
library(lavaan)
```

## Simple Mediation Model

Let’s start with a simple mediation model where \\X\\ affects \\M\\, and
both \\X\\ and \\M\\ affect \\Y\\.

### 1. Simulate Data

First, we generate some data consistent with a mediation process:

``` r

set.seed(123)
n <- 200
X <- rnorm(n)
M <- 0.5 * X + rnorm(n)
Y <- 0.4 * M + 0.2 * X + rnorm(n)
data <- data.frame(X = X, M = M, Y = Y)
```

### 2. Fit Model with lavaan

We specify the model using `lavaan` syntax. Note that we don’t strictly
need to label the parameters, but it’s good practice.

``` r

model <- '
  # Mediator model
  M ~ a*X
  
  # Outcome model
  Y ~ b*M + cp*X
  
  # Variances (optional, lavaan adds them by default)
  M ~~ M
  Y ~~ Y
'

fit <- sem(model, data = data)
summary(fit)
```

### 3. Extract Mediation Structure

Use
[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
to convert the `lavaan` object into a format `probmed` understands. You
need to specify the treatment and mediator variables. The outcome
variable is usually auto-detected, but you can specify it explicitly if
needed. [Using probmed with
medfit](https://data-wise.github.io/probmed/dev/articles/medfit-integration.md)
lists the extracts that
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
accepts and how it checks them.

``` r

extract <- extract_mediation(fit, treatment = "X", mediator = "M")
print(extract)
```

### 4. Compute \\P\_{med}\\

Now you can compute \\P\_{med}\\ with any of the five methods:
`"plugin"`, `"parametric_bootstrap"`, `"nonparametric_bootstrap"`,
`"mbco"` and `"model_bootstrap"` (see [Choosing a confidence
interval](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.md)).

``` r

# Plugin estimator (fast, point estimate only)
pmed(extract, method = "plugin")

# Parametric bootstrap (with confidence intervals)
# Note: Increase n_boot for production use
pmed(extract, method = "parametric_bootstrap", n_boot = 200, seed = 456)
```

Each call warns once:

    pmed() could not check this extract for weights or an offset: extracts from "lavaan" are not checked.
    The estimate assumes unweighted fits without offsets; the formula interface of pmed() checks this
    (GitHub #209).

The warning is expected. Since version 0.7.1,
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
checks an `lm`/`glm` extract against an unweighted refit of its stored
data. This check does not refit lavaan models, so it cannot confirm that
a lavaan fit used no sampling weights. The estimate assumes that the
model was fitted without `sampling.weights`; such weights are not
detected directly (GitHub \#219). `method = "nonparametric_bootstrap"`
refits the model without weights, and warns when the other paths of the
refit alone move P_med by more than 0.01, or the other paths and
residual standard deviations together do (beyond the small difference
that every maximum-likelihood fit has). The other methods use the
weighted estimates and give only the general warning. When the model is
an ordinary pair of regressions, the formula interface,
`pmed(Y ~ X + M, formula_m = M ~ X, data = data, treatment = "X", mediator = "M")`,
fits and checks both models itself. See
[Troubleshooting](https://data-wise.github.io/probmed/dev/articles/troubleshooting.html#the-extract-does-not-match-its-data).

A treatment-by-mediator interaction is not supported for lavaan models,
either as `X:M` in the model syntax or as a product column that you
compute and enter as a covariate.
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
stops in both cases, because it would hold the product fixed while the
mediator varies (GitHub \#219). For `X:M`,
[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
can stop first and ask for `meanstructure = TRUE`;
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
stops after that refit too. For a Gaussian mediator and outcome, fit the
interaction with the formula interface,
`pmed(Y ~ X * M, formula_m = M ~ X, data = data, treatment = "X", mediator = "M")`.

**Rerun older bootstrap results.** Since version 0.7.4,
`"nonparametric_bootstrap"` and `"model_bootstrap"` refit a
single-mediator lavaan or
[`medfit::fit_sem()`](https://data-wise.github.io/medfit/reference/fit_sem.html)
extract with intercepts. Earlier versions refitted it without them. The
nonparametric bootstrap then gave a wrong estimate and interval, and the
model bootstrap gave an interval that was too narrow (GitHub \#243).
Centering the variables makes the error small but does not remove it. On
an earlier version, use `"parametric_bootstrap"`, `"mbco"` or the
formula interface.

**Intercepts fixed at 0.** Both of these bootstraps refit with a free
intercept, also when your model fixes an intercept at 0. The extract
does not record the constraint, but `"nonparametric_bootstrap"` warns
when the refit has other paths than your model and they alone would move
P_med by more than 0.01. `"model_bootstrap"` does not give this warning.
For such a model, use `"parametric_bootstrap"` with an unstandardized
extract.

## Models with Covariates

`probmed` handles covariates included in the `lavaan` model.
`method = "model_bootstrap"` stops for a lavaan model with covariates
(GitHub \#242); use one of the other methods.

``` r

# Add covariates
C1 <- rnorm(n)
C2 <- rnorm(n)
data_cov <- data.frame(X = X, M = M, Y = Y, C1 = C1, C2 = C2)

# Model with covariates
model_cov <- '
  M ~ X + C1 + C2
  Y ~ M + X + C1 + C2
'

fit_cov <- sem(model_cov, data = data_cov)

# Extract
extract_cov <- extract_mediation(fit_cov, treatment = "X", mediator = "M")

# Compute P_med
pmed(extract_cov, method = "plugin")
```

## Interactions and product terms

A treatment-by-mediator interaction is supported through the formula
interface (`Y ~ X * M + C`; see the
[Cookbook](https://data-wise.github.io/probmed/dev/articles/cookbook.md)),
not through lavaan. Do not add a precomputed product column such as
`XM = X * M`, or `H = X * M + C`, to a lavaan outcome model:
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
stops when it finds one, but it does not find every form of a product
(GitHub \#219; see
[`` ?`pmed-formula` ``](https://data-wise.github.io/probmed/dev/reference/pmed-formula.md)).

## Residual Variances

The parametric bootstrap draws the residual variances with the standard
errors of the fit, also robust and clustered ones. It finds them by
their names, `M~~M` and `Y~~Y`. A variance with a label (`M ~~ v*M`) or
a fixed one (`Y ~~ 1*Y`) stays constant, with a warning. For a fixed
variance that is right. For a labeled one, compare the interval with
that of [`lm()`](https://rdrr.io/r/stats/lm.html) fits, if your model is
an ordinary pair of regressions.

In small samples the default intervals of a lavaan fit are too narrow,
because its residual variances and standard errors do not count the
estimated coefficients. In our simulations with a strong effect, 95%
intervals held the true value in 94% of data sets with 100 rows, 89%
with 40 rows and four covariates, and 82% with 20 rows and three.
[`lm()`](https://rdrr.io/r/stats/lm.html) fits gave 93% to 94%.

## Standardized Estimates

You can set `standardized = TRUE` in
[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md).
The default contrast, from 0 to 1, is then one standard deviation of the
treatment. Such an extract works with `method = "plugin"` only. Its data
and covariance matrix are not standardized, so
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
stops for every other method (GitHub \#241).

With medfit 0.31.0 or later and several mediators, the default method
works too, because the extract then has the covariance matrix of the
standardized estimates. `x_ref` and `x_value` count standard deviations
of the treatment there;
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
cannot remind you, because the extract does not say that it is
standardized.

``` r

extract_std <- extract_mediation(
  fit, 
  treatment = "X", 
  mediator = "M", 
  standardized = TRUE
)

print(extract_std)
pmed(extract_std, method = "plugin")
```

For an interval, standardize the columns before you fit the model, and
extract without `standardized = TRUE`:

``` r

data_std <- as.data.frame(scale(data))
fit_std <- sem(model, data = data_std)
extract_z <- extract_mediation(fit_std, treatment = "X", mediator = "M")
pmed(extract_z, method = "parametric_bootstrap", n_boot = 200, seed = 456)
```

This interval treats the standard deviations used for scaling as known.

## Troubleshooting

### “Outcome variable not found”

If `probmed` cannot auto-detect the outcome variable (e.g., if there are
multiple endogenous variables besides the mediator), you must specify it
explicitly:

``` r

extract_mediation(fit, treatment = "X", mediator = "M", outcome = "Y")
```

### “Path not found”

The model must contain the paths \\M \sim X\\ and \\Y \sim M\\. If you
leave out the direct effect \\Y \sim X\\,
[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
warns and sets it to 0.

**Next:** read [Comparing probmed
Workflows](https://data-wise.github.io/probmed/dev/articles/package-comparison.md).
