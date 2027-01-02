# probmed

**Which way does the mediator shift the outcome?**

probmed is an R package for causal mediation analysis with `lm`, `glm`
or lavaan models. It computes P_(med), a scale-free effect size.

Hold treatment fixed and switch the mediator from its control value to
its treated value. A higher outcome scores 1, a tie ½ and a lower
outcome 0. P_(med) is the average score: a probability from 0 to 1 with
no units, where 0.5 is neutral: a higher and a lower outcome are equally
likely.

probmed is on GitHub and not on CRAN. Install the Dev version with
`pak::pak("Data-Wise/probmed@dev")`.

[Where to
start](https://data-wise.github.io/probmed/dev/articles/start-here.md)
[All
functions](https://data-wise.github.io/probmed/dev/reference/index.md)
[Install](#installation)

[r-universe and GitHub · not on CRAN](#installation)

## Why P_(med)

- **No units.** The score is a probability, so it does not depend on the
  outcome’s scale.
- **Bounded.** It runs from 0 to 1, and 0.5 is neutral: a higher and a
  lower outcome are equally likely.
- **Ties count as one half.** A tie neither helps nor hurts the score.
- **A choice of interval.** Parametric and nonparametric bootstrap, a
  deterministic MBCO interval for Gaussian models, and a model-based
  bootstrap for Gaussian and binary models.

## Quick example

``` r

library(probmed)
set.seed(123)
n <- 300
# Simulated data: treatment X, mediator M, outcome Y, covariate C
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

``` pm-console
P_med: Probability of Mediated Shift
====================================

Estimate: 0.55
95% CI: [ 0.533 ,  0.569 ]
```

**P_(med) 0.550**  
95% CI 0.533 to 0.569

00.5 neutral1

With treatment held at 1, the comparison slightly favors a higher
outcome under M(1) than under M(0). A neutral score can hide individual
shifts.

[Interpret the
score](https://data-wise.github.io/probmed/dev/articles/technical-note-estimand.md)

## Install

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

probmed is not on CRAN. It needs `medfit` 0.32.0 or later, which is not
on CRAN either; the command installs both. S7 1.0.0 needs R 4.2 or
later.

## What would you like to do next?

- [Fit a
  model](https://data-wise.github.io/probmed/dev/articles/cookbook.md)
  with continuous or binary outcomes.
- [Choose an
  interval](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.md)
  for your model.
- [Read the
  estimand](https://data-wise.github.io/probmed/dev/articles/technical-note-estimand.md)
  and its assumptions.

## Status and known limitations

[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
supports Gaussian and binary models. For a Gaussian mediator and outcome
it also accepts a treatment-by-mediator interaction `X:M`, with the
outcome-model treatment level set by `outcome_treatment`, and a
[`medfit::InteractionMediationData`](https://data-wise.github.io/medfit/reference/InteractionMediationData.html)
object. Check for missing values before fitting. For models fitted
outside
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md),
pass `data =` to
[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md)
so that
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
can check them against an unweighted refit. A `lavaan` extract is not
checked for sampling weights. See the guides for
[lavaan](https://data-wise.github.io/probmed/dev/articles/lavaan-integration.md)
and
[mediation](https://data-wise.github.io/probmed/dev/articles/mediation-integration.md).

The development version contains the latest release and any changes
since. Earlier GitHub releases (v0.3.0 to v0.4.2) include additional
experimental estimators that are not developed here.
