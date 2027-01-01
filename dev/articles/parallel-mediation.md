# Parallel mediation: joint P_med

[Home](https://data-wise.github.io/probmed/dev/) › Parallel mediation:
joint P_med

**Use this when:** treatment acts through more than one mediator at
once.

## Overview

When a treatment influences an outcome through **several mediators at
once** — each modeled in its own equation but all entering a single
outcome equation — the structure is *parallel mediation*:

\\ X \rightarrow M_1, \quad X \rightarrow M_2, \quad \dots, \quad X
\rightarrow M_k, \qquad Y \sim X + M_1 + \dots + M_k . \\

`probmed` extends \\P\_{med}\\ to this setting with a **joint**
estimand: the probability that the outcome is higher when *all*
mediators are set to their treated levels than when all are set to their
control levels. This vignette derives the estimand, gives its closed
form, and demonstrates the four inference methods. It covers the
**Gaussian** case (continuous mediators and outcome).

## The joint estimand

Write the treated and control treatment levels as \\x\\ (`x_value`) and
\\x^\ast\\ (`x_ref`), with contrast \\\delta = x - x^\ast\\. As in the
single-mediator case, the treatment is **held at \\x\\ for both**
potential outcomes; only the mediators vary between their treated levels
\\M_j(x)\\ and control levels \\M_j(x^\ast)\\, drawn independently. The
direct effect \\c'\\ therefore cancels and \\P\_{med}\\ reflects
mediation only.

Each mediator follows \\M_j = i\_{m_j} + a_j X + \varepsilon\_{m_j}\\
with \\\varepsilon\_{m_j} \sim N(0, \sigma\_{m_j}^2)\\, and the outcome
follows \\Y = i_y + c' X + \sum_j b_j M_j + \varepsilon_y\\ with
\\\varepsilon_y \sim N(0, \sigma_Y^2)\\. The two potential outcomes
(treatment fixed at \\x\\) are

\\ Y_t = i_y + c' x + \sum_j b_j M_j(x) + \varepsilon_t, \qquad Y_c =
i_y + c' x + \sum_j b_j M_j(x^\ast) + \varepsilon_c . \\

The residuals of the mediators can be correlated, for example because of
a common cause, or because one mediator affects another. Write
\\\Omega\\ for their covariance matrix, with \\\sigma\_{m_j}^2\\ on its
diagonal. The two worlds are independent, but within a world the
mediators are one vector. So the vector of mediator differences is
Gaussian,

\\ M(x) - M(x^\ast) \sim N\\\big(\delta\\ a,\\ 2\\\Omega\big), \\

and so is the outcome difference:

\\ Y_t - Y_c \\\sim\\ N\\\Big(\\ \delta\\ a^\top b,\\\\ 2\\ b^\top
\Omega\\ b + 2\sigma_Y^2 \\\Big). \\

The **joint parallel \\P\_{med}\\** is then a clean closed form:

\\ \boxed{\\P\_{med} = \Phi\\\left( \frac{\delta\\ a^\top b} {\sqrt{2\\
b^\top \Omega\\ b + 2\sigma_Y^2}} \right)\\} \\

With independent residuals \\b^\top \Omega\\ b\\ is \\\sum_j b_j^2
\sigma\_{m_j}^2\\. The formula recovers the single-mediator one,
\\\Phi\\\big(ab / \sqrt{2(b^2\sigma_M^2 + \sigma_Y^2)}\big)\\, exactly
at \\k = 1\\. Reversing the contrast (\\\delta \to -\delta\\) maps
\\P\_{med} \to 1 - P\_{med}\\. The associated **total indirect effect**
is \\\sum_j a_j b_j\\.

## Correlated mediators

[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
estimates the correlation of the residuals from the data in the extract
and uses it in \\P\_{med}\\, with every method except `"mbco"`. The
default method also uses it when it draws the \\a\\ paths, which are
then correlated across mediators. Versions before 0.13.0 treated the
residuals as independent.

This matters. The true value was in this share of the 95% intervals of
the default method (2,000 simulated data sets with 100 rows for each
line, from our simulation code for the formulas):

| Mediators | Correlation | Effect | Indirect effect, before | now | \\P\_{med}\\, before | now |
|---:|---:|----|---:|---:|---:|---:|
| 4 | 0 | moderate | 96% | 96% | 95% | 95% |
| 2 | .3 | none | 93% | 96% | 93% | 96% |
| 4 | .5 | none | 83% | 95% | 83% | 95% |
| 4 | .5 | moderate | 84% | 95% | 79% | 96% |
| 4 | .5 | strong | 80% | 95% | 23% | 94% |

- **`"mbco"` still assumes independent residuals,** so its \\P\_{med}\\
  differs from that of the other methods when they are correlated.
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  warns when \\P\_{med}\\ would change by more than 0.01, or when the
  interval is probably too narrow; smaller differences get no warning.
  Then use another method.
- **When the correlation is not available,** the plug-in and the default
  method assume independent residuals and warn; the other two methods
  stop for most of these models, because they refit them. This happens
  without data in the extract, with
  [`poly()`](https://rdrr.io/r/stats/poly.html) or a factor made in the
  formula, such as `factor(arm)`, in a mediator model (make it a column
  of the data), and for a lavaan fit that least squares does not
  reproduce.
- **You know that the residuals are not correlated:** state it with
  `extract_mediation(..., residual_cov = M1 ~~ 0*M2)`, for every pair of
  mediators (medfit after 0.31.0; for
  [`lm()`](https://rdrr.io/r/stats/lm.html) and
  [`glm()`](https://rdrr.io/r/stats/glm.html) fits). Then
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  uses independent residuals. A right 0 gains little: with a true
  correlation of 0 the interval is 2% narrower. A wrong one costs much:
  with .5 the 95% interval held \\P\_{med}\\ in 80% of our simulated
  data sets.
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  warns when the data speak against the 0. In a lavaan model, write
  `M1 ~~ 0*M2` for every pair, or use `residual_cov` too. Only leaving
  `M1 ~~ M2` out does not count as a statement: then
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  uses the correlation in the data.
- **lavaan:** you can leave `M1 ~~ M2` out of the model. With robust or
  clustered standard errors, include it;
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  keeps those standard errors and reminds you.
- **One mediator that affects another:** the joint \\P\_{med}\\ is still
  right when the models are linear and each mediator model has only the
  treatment and baseline covariates. It says nothing about the single
  paths.

`fit@diagnostics$parallel` has the largest correlation, and the plug-in
\\P\_{med}\\ with and without it.

## A worked example

We simulate two parallel mediators, fit each equation, and extract a
`ParallelMediationData` object with **medfit**.

``` r

n <- 1500
X <- rnorm(n)
M1 <- 0.5 * X + rnorm(n)
M2 <- 0.4 * X + rnorm(n)
Y <- 0.3 * X + 0.5 * M1 + 0.6 * M2 + rnorm(n)
dat <- data.frame(X, M1, M2, Y)

fit_m1 <- lm(M1 ~ X, data = dat)
fit_m2 <- lm(M2 ~ X, data = dat)
fit_y <- lm(Y ~ X + M1 + M2, data = dat)

ex <- medfit::extract_mediation(
  object = fit_m1, model_y = fit_y,
  treatment = "X", mediator = c("M1", "M2"),
  mediator_models = list(fit_m2),
  structure = "parallel", data = dat
)
```

### Plugin (point estimate)

``` r

library(probmed)
pmed(ex, method = "plugin")
#> 
#> P_med: Probability of Mediated Shift
#> ====================================
#> 
#> Estimate: 0.61 
#> 
#> Natural Indirect Effect (outcome scale):
#> Estimate: 0.508 
#> 
#> Inference: plugin 
#> P_med: exact
#> 
#> Treatment contrast: X = 1 vs. X* = 0 
#> 
#> Interpretation:
#>   Compare Y(1, M(1)) with Y(1, M(0)).
#>   P_med = P(first outcome is higher) + 0.5 * P(tie).
```

The point estimate is the closed form above; the natural indirect effect
is \\\Delta \sum_j a_j b_j\\, with \\\Delta\\ the treatment contrast.

### Parametric bootstrap

Draws the structural coefficients \\(a_1, \dots, b_k)\\ from
\\N(\hat\theta, \widehat{\mathrm{Var}})\\, with the covariances of the
\\a\\ paths across mediators, draws the residual variances, and
evaluates the closed form per draw.

``` r

pmed(ex, method = "parametric_bootstrap", n_boot = 500, seed = 1)
#> 
#> P_med: Probability of Mediated Shift
#> ====================================
#> 
#> Estimate: 0.61 
#> 95% CI: [ 0.599 ,  0.621 ]
#> 
#> Natural Indirect Effect (outcome scale):
#> Estimate: 0.508 
#> 95% CI: [ 0.452 ,  0.564 ]
#> 
#> Inference: parametric_bootstrap 
#> P_med: exact
#> Bootstrap samples: 500 
#> 
#> Treatment contrast: X = 1 vs. X* = 0 
#> 
#> Interpretation:
#>   Compare Y(1, M(1)) with Y(1, M(0)).
#>   P_med = P(first outcome is higher) + 0.5 * P(tie).
```

### Nonparametric bootstrap

Resamples rows, refits the mediator and outcome models, and evaluates
the closed form per resample.

``` r

pmed(ex, method = "nonparametric_bootstrap", n_boot = 300, seed = 1)
#> 
#> P_med: Probability of Mediated Shift
#> ====================================
#> 
#> Estimate: 0.61 
#> 95% CI: [ 0.6 ,  0.62 ]
#> 
#> Natural Indirect Effect (outcome scale):
#> Estimate: 0.506 
#> 95% CI: [ 0.457 ,  0.562 ]
#> 
#> Inference: nonparametric_bootstrap 
#> P_med: exact
#> Bootstrap samples: 300 
#> 
#> Treatment contrast: X = 1 vs. X* = 0 
#> 
#> Interpretation:
#>   Compare Y(1, M(1)) with Y(1, M(0)).
#>   P_med = P(first outcome is higher) + 0.5 * P(tie).
```

### MBCO (deterministic)

Inverts a constrained likelihood-ratio test for both the joint
\\P\_{med}\\ and the total indirect effect. It does not resample, so it
needs no seed. A limit is reported only when the search finds that no
accepted value lies beyond it by more than a ten-thousandth of the
interval width (proved in exact arithmetic, with rounding allowed for by
estimates). Otherwise the interval is missing, with the reason.

Results of versions before 0.12.0 came from a search that could miss, so
their limits can be too narrow ([GitHub
\#248](https://github.com/Data-Wise/probmed/issues/248)). Rerun them;
the estimates do not change.

``` r

pmed(ex, method = "mbco")
#> 
#> P_med: Probability of Mediated Shift
#> ====================================
#> 
#> Estimate: 0.608 
#> 95% CI: [ 0.599 ,  0.619 ]
#> 
#> Natural Indirect Effect (outcome scale):
#> Estimate: 0.508 
#> 95% CI: [ 0.456 ,  0.563 ]
#> 
#> Inference: mbco 
#> P_med: exact
#> Interval status (P_med / IE): ok / ok 
#> 
#> Treatment contrast: X = 1 vs. X* = 0 
#> 
#> Interpretation:
#>   Compare Y(1, M(1)) with Y(1, M(0)).
#>   P_med = P(first outcome is higher) + 0.5 * P(tie).
```

## When an interval is withheld

The parallel methods follow the same completeness rule as the
single-mediator bootstraps, and the result records what happened in
`@diagnostics`.

**Bootstraps.** The nonparametric bootstrap counts a draw as valid when
every refit succeeds, no treatment, mediator or covariate coefficient is
aliased, the residual SDs are positive, and enough distinct rows are
left to correlate the residuals (not needed with a stated covariance of
0); the parametric bootstrap refits nothing and counts a draw as valid
when its estimates are finite. The percentile interval is reported only
when at least 99% of the requested draws are valid. Otherwise the bounds
are `NA`, `converged` is `FALSE`, and the point estimate is the plug-in
value, because failed resamples can select a biased subset of draws. If
no draw is valid,
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
stops.

``` r

fit_np <- pmed(ex, method = "nonparametric_bootstrap", n_boot = 300, seed = 1)
fit_np@converged
#> [1] TRUE
fit_np@diagnostics[c("interval_status", "n_requested", "n_valid", "failures")]
#> $interval_status
#> [1] "ok"
#> 
#> $n_requested
#> [1] 300
#> 
#> $n_valid
#> [1] 300
#> 
#> $failures
#> fit_error rank_loss nonfinite 
#>         0         0         0
```

With the nonparametric bootstrap, a large count under `rank_loss` means
resamples lost the variation the estimand needs, for example a treatment
or covariate with very few non-zero rows. Simplify the model or collect
more data.

**MBCO.** An interval is reported only when both limits pass these
checks. Otherwise both are `NA`, and the printed result,
[`confint()`](https://rdrr.io/r/stats/confint.html) and
`fit@diagnostics$pmed$reason` say why. The most common reason is that
the search did not finish within its limit of 3,000 steps, mostly with
10 rows or fewer, or for \\P\_{med}\\ with nine or more mediators. Such
a search can take half a minute. \\P\_{med}\\ and the indirect effect
are searched apart (`fit@diagnostics$ie`), so one can be missing alone.
`converged` refers to \\P\_{med}\\. A bootstrap can give an interval in
these cases.

## Scope and limitations

- **Gaussian only.** Parallel \\P\_{med}\\ requires continuous mediators
  and a continuous outcome. A non-Gaussian `ParallelMediationData` (one
  lacking finite residual SDs) raises an informative error; non-Gaussian
  support is blocked pending family slots in the medfit parallel
  container.
- **Unweighted fits only.** Every method first refits the stored
  [`lm()`](https://rdrr.io/r/stats/lm.html) or
  [`glm()`](https://rdrr.io/r/stats/glm.html) models without weights and
  stops when they do not match, so a weighted fit stops, and so do
  models fitted to different rows: drop incomplete rows before fitting.
  A model with a transformed response, such as `lm(log(Y) ~ ...)`, stops
  too: store the transformed variable as its own column of `data`. An
  extract that cannot be checked (lavaan, no stored data, or a
  [`poly()`](https://rdrr.io/r/stats/poly.html) term) runs with a
  warning; weights in it are found only if medfit recorded them
  ([`lm()`](https://rdrr.io/r/stats/lm.html) and
  [`glm()`](https://rdrr.io/r/stats/glm.html) extracts from medfit
  0.27.0 or later).
- **A factor treatment needs a reference arm.**
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  stops when the treatment coefficient is not the difference between two
  arms: a mediator model with a coefficient for every arm
  (`M1 ~ 0 + arm`), or an arm with sum contrasts. Fit every model with
  an intercept and treatment contrasts; see
  [Troubleshooting](https://data-wise.github.io/probmed/dev/articles/troubleshooting.md).
- **Linear paths only.** A transformed treatment in a mediator model
  (`I(X^2)`), a treatment-by-covariate interaction there (`arm * age`),
  a transformed mediator in the outcome model, or one mediator in
  another mediator’s model stops, because the closed form would leave
  out part of the effect. A product of the treatment and a mediator
  entered as a covariate also stops when
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
  finds it, alone or together with other covariates; the interaction is
  not supported here. A transformed column that you add to the data
  yourself is not found.
- **Joint estimand only.** This release reports the single joint
  \\P\_{med}\\ for moving all mediators together. Path-specific
  (\\P\_{med}\\ per mediator) decomposition is planned future work.
- **Object entry.** Reach the method via
  `medfit::extract_mediation(..., structure = "parallel")` then
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md);
  a formula convenience wrapper is planned.
- **Serial / sequential** mediation (\\X \to M_1 \to M_2 \to Y\\) is a
  separate estimand and is not covered here. With such a path the joint
  \\P\_{med}\\ above is that of all mediators together.

**Next:** read [Choosing a confidence
interval](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.md).
