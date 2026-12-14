# probmed

**Which way does the mediator shift the outcome?**

Hold treatment fixed and switch the mediator from its control value to
its treated value. A higher outcome scores 1, a tie ½ and a lower
outcome 0.

[Where to
start](https://data-wise.github.io/probmed/articles/start-here.md) [All
functions](https://data-wise.github.io/probmed/reference/index.md)
[Install](#installation)

[pmed() core ·
stable](https://data-wise.github.io/probmed/articles/technical-note-validation.md)
[Modern estimands ·
experimental](https://data-wise.github.io/probmed/articles/modern-estimands.html#verification-status)

## Quick example

``` r

library(probmed)
set.seed(123)
n <- 300
d <- data.frame(X = rnorm(n), C = rnorm(n))
d$M <- .5*d$X + .3*d$C + rnorm(n)
d$Y <- .4*d$M + .2*d$X + .2*d$C + rnorm(n)

result <- pmed(
  Y ~ X + M + C,
  formula_m = M ~ X + C,
  data = d, treatment = "X",
  mediator = "M",
  method = "parametric_bootstrap",
  n_boot = 1000, seed = 42
)
print(result)
```

**P_(med) 0.550**  
95% CI 0.530 to 0.572

00.5 neutral1

With treatment held at 1, the comparison slightly favors a higher
outcome under M(1) than under M(0). A neutral score can hide individual
shifts.

[Interpret the
score](https://data-wise.github.io/probmed/articles/technical-note-estimand.md)

## Install the [v0.4.2 release](https://github.com/Data-Wise/probmed/releases/tag/v0.4.2)

``` r

# install.packages("devtools")
devtools::install_github("Data-Wise/probmed", ref = "v0.4.2")
```

probmed needs `medfit` 0.21.3 or later from CRAN. S7 1.0.0 needs R 4.2
or later. Installation with this version of `medfit` has yet to be
verified on R 4.1.3.

## What would you like to do next?

- [Fit a
  model](https://data-wise.github.io/probmed/articles/cookbook.md) with
  continuous or binary outcomes.
- [Choose an
  interval](https://data-wise.github.io/probmed/articles/confidence-intervals.md)
  for your model.
- [Check
  sensitivity](https://data-wise.github.io/probmed/articles/sensitivity-analysis.md)
  for tipping bias in mean-based shares.
- [Explore modern
  estimands](https://data-wise.github.io/probmed/articles/modern-estimands.md)
  and their assumptions.

## Status and known limitations

The core
[`pmed()`](https://data-wise.github.io/probmed/reference/pmed.md)
function supports Gaussian and binary models. Check for missing values
before fitting. See the guides for
[lavaan](https://data-wise.github.io/probmed/articles/lavaan-integration.md)
and
[mediation](https://data-wise.github.io/probmed/articles/mediation-integration.md).

For binary outcomes, the experimental Wasserstein proportion can be
unstable near a zero mediation path. Use the Fieller interval and read
the [boundary
guidance](https://data-wise.github.io/probmed/articles/modern-estimands.html#boundary-behavior).
