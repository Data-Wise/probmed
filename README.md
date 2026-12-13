# probmed

With treatment held fixed, **probmed** compares outcomes under the treated and
control mediator values. $P_{med}$ counts a higher outcome as 1, a tie as 0.5
and a lower outcome as 0. The neutral score is 0.5.

Use Gaussian or binary mediators and outcomes, with optional covariates.

## Installation

```r
# install.packages("pak")
pak::pak("data-wise/probmed@production")
```

probmed requires R 4.1 or later and `medfit` 0.21.3 or later from CRAN.
The core installed on Linux with medfit 0.21.3 and S7 0.2.1 on R 4.1.3.
If you use R 4.1, choose an S7 version compatible with that release.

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

See the [interval guide](https://data-wise.github.io/probmed/articles/confidence-intervals.html)
for method choices. For fitted models, pass the result of
`extract_mediation()` to `pmed()`.
