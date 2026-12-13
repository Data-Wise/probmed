# Sensitivity to confounding and cross-world dependence

[Home](https://data-wise.github.io/probmed/) › Sensitivity to
confounding and cross-world dependence

**Use this when:** you want to check how mediator-outcome confounding
could change a mediated share or how assumptions about dependence could
change the probability of mediated shift.

**Status:** experimental.
[`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md)
and
[`incr_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/incr_sensitivity.md)
are in the 0.4.2 GitHub release.
[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md),
[`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md)
and
[`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)
are in the development version on `dev` and are not in 0.4.2. See the
[verification
status](https://data-wise.github.io/probmed/dev/articles/modern-estimands.html#verification-status)
table.

Randomizing the treatment does not remove mediator-outcome confounding.
[`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md)
reports how a specified additive bias $`b`$ in the mean-based indirect
effect changes the share $`(\text{indirect} + b) / \text{total}`$,
holding the total effect fixed. In the gauge and incremental frameworks,
this perturbation represents bias in the cross-world mean when their
assumption A4 (no exposure-induced mediator-outcome confounding) fails.

**Scope.** The bias grid is a sensitivity analysis for the gauge and
incremental shares. It does not cover the tie-adjusted probability from
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md);
for that, see [the probability of mediated
shift](#the-probability-of-mediated-shift) below. A Sobol variance share
would require a separately specified perturbation of its variance
component.

## From components

If you have an indirect and a total effect from any source:

``` r

library(probmed)
pmed_sensitivity(indirect = 0.30, total = 0.50, threshold = 0, evalue = TRUE)
```

The printed result gives the tipping bias that drives the indirect
effect to zero and the bias that drives the share to `threshold`. With
`evalue = TRUE` it adds a coarse E-value, which needs the suggested
package EValue; `se` (the standard error of `indirect`) is used only for
the E-value’s interval bound.

## From a fitted object

``` r

fit <- ward_residual(data.frame(A, M, Y, C))
pmed_sensitivity(fit, threshold = 0)
```

The default grid spans plus and minus the absolute indirect effect in 11
points; pass `bias_grid` to change it. The share can leave \[0, 1\] on
the grid. That signals an implausibly large bias, not a valid share.

## Incremental version

[`incr_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/incr_sensitivity.md)
gives the same tipping analysis per shift value delta for
[`incr_pmed()`](https://data-wise.github.io/probmed/dev/reference/incr_pmed.md).
See [Incremental
P_med](https://data-wise.github.io/probmed/dev/articles/incremental-pmed.md).

## The probability of mediated shift

[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
is the scenario analysis for the tie-adjusted probability $`P_{med}`$
itself, in an additive Gaussian model with one mediator. It takes a
`PmedResult` or a
[`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
from `lm`/`glm` fits with a Gaussian mediator and outcome, no case
weights and no treatment-by-mediator interaction. It has two methods:

| `method` | What it varies | What it holds |
|----|----|----|
| `"residual_correlation"` | The correlation `rho` between the mediator and outcome equations (unmeasured mediator-outcome confounding; manuscript A2) | Independent draws across the two worlds (A5) |
| `"gaussian_cross_world"` | The two cross-world couplings `rho_m` (potential mediators) and `rho_y` (outcome errors), each in \[-1, 1\] (A5 relaxed within a Gaussian family) | The fitted marginals and the residual correlation |

``` r

# Reproduce the example below, or use your own data with columns X, M and Y.
library(probmed)
set.seed(1)
X <- rbinom(400, 1, 0.5)
M <- 0.5 * X + rnorm(400)
Y <- 0.3 * X + 0.6 * M + rnorm(400)
d <- data.frame(X, M, Y)
fit <- extract_mediation(
  lm(M ~ X, data = d), treatment = "X", mediator = "M",
  model_y = lm(Y ~ X + M, data = d), data = d
)
s1 <- pmed_probability_sensitivity(fit)                              # confounding trace
s2 <- pmed_probability_sensitivity(fit, method = "gaussian_cross_world")  # A5 coupling
s1@crossings
s2@range_class_a
s2@range_attainable
plot(s2, type = "range")
plot(s1)
```

For this simulated example, the reference value at independence is
0.581. The confounding trace reaches 0.5 at `rho` of about 0.51, so a
residual correlation that large would bring $`P_{med}`$ to the 0.5 null.
Over `rho` in \[-0.6, 0.6\] the evaluated range is 0.479 to 0.616.

For the same fit, the answer to “Can the direction reverse?” depends on
which cross-world scenarios you allow.

| Result | Range in this example | Can it fall below 0.5? |
|----|----|----|
| Class A (`s2@range_class_a`) | (0.1151, 1.0000\] | Yes |
| Gaussian dependence family (`s2@range_attainable`) | \[0.5576, 1.0000\] | No |
| Evaluated grid (`s2@range_evaluated`) | \[0.5576, 1.0000\] | No |

The grid includes the Gaussian extremes here. A narrower grid can miss
them. The open parenthesis means the class A lower endpoint cannot be
attained. The displayed endpoints are rounded.

Class A relaxes both A5 restrictions and keeps the fitted mediator and
outcome margins. Given covariates, each controlled outcome at a fixed
mediator value is independent of the pair of potential mediators (joint
A2). Given that pair and the covariates, each nested outcome follows the
fitted conditional distribution at its own mediator value and the held
treatment. Use `threshold` to ask about another level.

Three things to keep straight:

1.  These are **scenario analyses, not identified estimates**. The
    ranges are sensitivity ranges, not sampling uncertainty, and no
    confidence interval is computed.
2.  For cross-world dependence, compare `range_class_a` with
    `range_attainable` (the Gaussian family) and `range_evaluated` (your
    grid). Parentheses and open circles mark unattained endpoints. The
    crossings describe only the Gaussian family.
3.  `"residual_correlation"` evaluates the two-draw probability under
    A5, so it is not a complete joint specification when confounding and
    cross-world dependence vary together.

## Which analysis fits my question?

The package has several sensitivity analyses that answer different
questions. Assumption numbers differ between papers (A4 is positivity in
the probability manuscript and no exposure-induced mediator-outcome
confounding in the gauge papers), so the catalog names what each
analysis varies instead of numbering it.

| Question | Function |
|----|----|
| How much bias would tip a mean-based share mediated to a threshold? | [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md) |
| The same, per shift value delta, for the incremental curve | [`incr_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/incr_sensitivity.md) |
| How does $`P_{med}`$ change with residual mediator-outcome correlation? | `pmed_probability_sensitivity(method = "residual_correlation")` |
| How does $`P_{med}`$ change if the two worlds’ draws are dependent? | `pmed_probability_sensitivity(method = "gaussian_cross_world")` |
| Measurement error (misclassification), with bounds on the natural effects | `medrobust::bound_ne()` (a separate package) |

``` r

sensitivity_catalog()   # one row per analysis, including those not built yet
sensitivity_info(s1)    # the row for the analysis that produced a result
```

[`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md)
also lists the estimands with no sensitivity analysis yet (Sobol,
Wasserstein, rg-flow), so a missing row is a real gap and not an
omission.

## Reading the result

**Mean-based shares.** Report the chosen threshold and the bias in the
indirect effect needed to reach it. Compare that bias with a plausible
change on the same scale. If you report an E-value, treat it as a
summary rather than a test.

**Probability of mediated shift.** A tie-adjusted score of 0.5 means
neither outcome is more likely to be higher. For the confounding trace,
report the residual correlation at which the score reaches your
threshold, if any. For cross-world dependence, name the range you used
and say whether it includes values on both sides of the threshold.

Neither approach corrects for treatment-mediator confounding or
measurement error. For boundary behavior, see [Modern
estimands](https://data-wise.github.io/probmed/dev/articles/modern-estimands.html#boundary-behavior).

**Next:** read [Modern
estimands](https://data-wise.github.io/probmed/dev/articles/modern-estimands.md).
