# probmed

<div class="pm-intro" id="probmed-">

**Which way does the mediator shift the outcome?**

probmed is an R package for causal mediation analysis with `lm`, `glm` or
lavaan models. It computes P<sub>med</sub>, a scale-free effect size.

Hold treatment fixed and switch the mediator from its control value to
its treated value. A higher outcome scores 1, a tie ½ and a lower outcome 0.
P<sub>med</sub> is the average score: a probability from 0 to 1 with no units,
where 0.5 is neutral: a higher and a lower outcome are equally likely.

probmed is on GitHub and not on CRAN. Install it with
`pak::pak("Data-Wise/probmed")`.

<p class="pm-actions">
<a href="articles/start-here.html">Where to start</a>
<a href="reference/index.html">All functions</a>
<a href="#installation">Install</a>
</p>

</div>

<p class="pm-badges">
<a href="#installation">r-universe and GitHub · not on CRAN</a>
</p>

## Why P<sub>med</sub>

- **No units.** The score is a probability, so it does not depend on the outcome's scale.
- **Bounded.** It runs from 0 to 1, and 0.5 is neutral: a higher and a lower outcome are equally likely.
- **Ties count as one half.** A tie neither helps nor hurts the score.
- **A choice of interval.** Parametric and nonparametric bootstrap, a deterministic MBCO interval
  for Gaussian models, and a model-based bootstrap for Gaussian and binary models.

## Quick example

<div class="pm-example">

<div>

```r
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

<pre class="pm-console" aria-label="Console output, first lines"><code>P_med: Probability of Mediated Shift
====================================

Estimate: 0.55
95% CI: [ 0.533 ,  0.569 ]</code></pre>

</div>

<div class="pm-score">

<p><strong>P<sub>med</sub> 0.550</strong><br>95% CI 0.533 to 0.569</p>

<div class="pm-scale" role="img" aria-label="Scale from 0 to 1. Estimate 0.550, 95% interval 0.533 to 0.569, neutral mark at 0.5." style="--point:55%;--low:53.3%;--high:56.9%"><span></span></div>

<p class="pm-ends"><span>0</span><span>0.5 neutral</span><span>1</span></p>

<p id="what-is-p_med">With treatment held at 1, the comparison slightly favors a higher outcome under M(1) than under M(0). A neutral score can hide individual shifts.</p>

[Interpret the score](articles/technical-note-estimand.html)

</div>

</div>

## Install {#installation}

```r
install.packages(
  "probmed",
  repos = c(
    "https://data-wise.r-universe.dev",
    "https://cloud.r-project.org"
  )
)
```

This installs the latest release from the Data-Wise r-universe.

You can also install the release from GitHub:

```r
# install.packages("pak")
pak::pak("Data-Wise/probmed")
```

probmed is not on CRAN. It needs `medfit` 0.32.0 or later, which is not on CRAN either; the command installs both. S7 1.0.0 needs R 4.2 or later.

## What would you like to do next? {#which-function-do-i-need}

<span id="learn-more"></span>

- [Fit a model](articles/cookbook.html) with continuous or binary outcomes.
- [Choose an interval](articles/confidence-intervals.html) for your model.
- [Read the estimand](articles/technical-note-estimand.html) and its assumptions.

## Status and known limitations {#status-and-known-limitations}

<span id="features"></span>

`pmed()` supports Gaussian and binary models. For a Gaussian mediator and outcome it also accepts a
treatment-by-mediator interaction `X:M`, with the outcome-model treatment level set by `outcome_treatment`, and a
`medfit::InteractionMediationData` object. Check for missing
values before fitting. For models fitted outside `pmed()`, pass `data =` to `extract_mediation()` so that
`pmed()` can check them against an unweighted refit. A `lavaan` extract is not checked for sampling weights.
See the guides for [lavaan](articles/lavaan-integration.html) and
[mediation](articles/mediation-integration.html).

This release contains `pmed()`, the sensitivity tools, parallel mediation and the `multilevel_designs` data. Earlier GitHub
releases (v0.3.0 to v0.4.2) include additional experimental estimators that are
not developed here.
