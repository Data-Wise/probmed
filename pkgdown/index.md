# probmed

<div class="pm-intro" id="probmed-">

**Which way does the mediator shift the outcome?**

Hold treatment fixed and switch the mediator from its control value to
its treated value. A higher outcome scores 1, a tie ½ and a lower outcome 0.

<p class="pm-actions">
<a href="articles/start-here.html">Where to start</a>
<a href="reference/index.html">All functions</a>
<a href="#installation">Install</a>
</p>

</div>

<p class="pm-badges">
<a href="articles/technical-note-validation.html">pmed() core · stable</a>
<a href="articles/modern-estimands.html#verification-status">Modern estimands · experimental</a>
</p>

## Quick example

<div class="pm-example">

<div>

```r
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

</div>

<div class="pm-score">

<p><strong>P<sub>med</sub> 0.550</strong><br>95% CI 0.530 to 0.572</p>

<div class="pm-scale" role="img" aria-label="Scale from 0 to 1. Estimate 0.550, 95% interval 0.530 to 0.572, neutral mark at 0.5." style="--point:55%;--low:53%;--high:57.2%"><span></span></div>

<p class="pm-ends"><span>0</span><span>0.5 neutral</span><span>1</span></p>

<p id="what-is-p_med">With treatment held at 1, the comparison slightly favors a higher outcome under M(1) than under M(0). A neutral score can hide individual shifts.</p>

[Interpret the score](articles/technical-note-estimand.html)

</div>

</div>

## Install the [v0.4.2 release](https://github.com/Data-Wise/probmed/releases/tag/v0.4.2) {#installation}

```r
# install.packages("devtools")
devtools::install_github("Data-Wise/probmed", ref = "v0.4.2")
```

probmed needs `medfit` 0.21.3 or later from CRAN. S7 1.0.0 needs R 4.2 or later.
Installation with this version of `medfit` has yet to be verified on R 4.1.3.

## What would you like to do next? {#which-function-do-i-need}

<span id="learn-more"></span>

- [Fit a model](articles/cookbook.html) with continuous or binary outcomes.
- [Choose an interval](articles/confidence-intervals.html) for your model.
- [Check sensitivity](articles/sensitivity-analysis.html) for tipping bias in mean-based shares.
- [Explore modern estimands](articles/modern-estimands.html) and their assumptions.

## Status and known limitations {#status-and-known-limitations}

<span id="features"></span>

The core `pmed()` function supports Gaussian and binary models. Check for missing values before fitting.
See the guides for [lavaan](articles/lavaan-integration.html) and
[mediation](articles/mediation-integration.html).

<span id="modern-estimands"></span>

For binary outcomes, the experimental Wasserstein proportion
can be unstable near a zero mediation path. Use the Fieller interval and read the
[boundary guidance](articles/modern-estimands.html#boundary-behavior).
