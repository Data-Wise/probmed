# Sensitivity analysis: confounding and cross-world dependence

[Home](https://data-wise.github.io/probmed/dev/) › Sensitivity to
confounding and cross-world dependence

**Use this when:** you want to see how additive bias changes a mediated
share or how confounding and cross-world dependence affect the
probability of mediated shift in separate scenarios.

**Status:** These sensitivity tools are experimental and their
interfaces may change.

[`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md)
adds a specified bias \\b\\ to the mean-based indirect effect while
holding the total effect fixed. The adjusted share is
\\(\text{indirect} + b) / \text{total}\\. This offset can represent bias
from several sources. It specifies no particular confounding model.

**Scope.** The bias grid is a sensitivity analysis for a mean-based
indirect-to-total share. It does not cover the tie-adjusted probability
from
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md);
for that, see [the probability of mediated
shift](#the-probability-of-mediated-shift) below.

## From components

If you have an indirect and a total effect from any source:

``` r

library(probmed)
pmed_sensitivity(indirect = 0.30, total = 0.50, threshold = 0.50)
```

The initial share is 0.30 / 0.50 = 0.60. A bias of -0.30 makes the
indirect effect zero. A bias of -0.05 reduces it to 0.25, so the share
reaches the target of 0.50. Both biases have the same units as the
indirect effect.

With `evalue = TRUE` the function adds an E-value, but only for
components that are log risk ratios. Pass log risk ratios and
`scale = "log_rr"`; the suggested package EValue is needed, and `se`
(the standard error of `indirect` on the log scale) gives the interval
bound. A mean difference such as the example above has no E-value,
because the figure changes when only the measurement units change, so
the call stops.

``` r

pmed_sensitivity(indirect = log(1.5), total = log(2), evalue = TRUE, se = 0.1,
                 scale = "log_rr")
```

## From an object

Any list or object that exposes `indirect` and `total` (or `IIE` and
`OE`) works:

``` r

pmed_sensitivity(list(indirect = 0.30, total = 0.50), threshold = 0)
```

The default grid spans plus and minus the absolute indirect effect in 11
points; pass `bias_grid` to change it. A ratio outside \[0, 1\] on the
grid cannot be interpreted as a fraction of the total.

## The probability of mediated shift

[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
is the scenario analysis for the tie-adjusted probability \\P\_{med}\\
itself, in an additive Gaussian model with one mediator. It takes a
`PmedResult` or a
[`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
from `lm`/`glm` fits with a Gaussian mediator and outcome, no case
weights and no treatment-by-mediator interaction. It refits both models
without weights and stops if the refit does not reproduce the extract
(case weights, a `subset` or a modified model); the result records the
check in `diagnostics$unweighted_verified`. It has two methods:

| `method` | What it varies | What it holds |
|----|----|----|
| `"residual_correlation"` | The correlation `rho` between unobserved structural errors, used to explore unmeasured mediator-outcome confounding | Independent draws across the two worlds (A5) |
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
ggplot2::autoplot(s2, type = "contour")  # a ggplot; needs medfit 0.28.0 or later
```

[`plot()`](https://rdrr.io/r/graphics/plot.default.html) works with
every medfit that probmed accepts. With medfit 0.28.0 or later, medfit
draws the plots. CRAN does not have it yet; GitHub does. The help page
[`?"plot-PmedProbabilitySensitivity"`](https://data-wise.github.io/probmed/dev/reference/plot-PmedProbabilitySensitivity.md)
has the install command and explains the words in the plots. If a plot
stops because its notes do not fit, make the figure taller.

You choose `rho` to explore possible confounding. The fitted residuals
cannot estimate it. In this example the outcome model includes the
mediator and its predictors, so least squares makes the two sets of
fitted residuals orthogonal.

For this simulated example, the reference value at independence is
0.581. The confounding trace reaches 0.5 at `rho` of about 0.51, so a
residual correlation that large would bring \\P\_{med}\\ to the 0.5
null. Over `rho` in \[-0.6, 0.6\] the evaluated range is 0.479 to 0.616.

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

For a positive mediated effect, the infimum over class A equals the
Makarov (1982) lower bound for the two nested outcome distributions
(given covariates, if any); it is approached but not attained within
class A. In the example it is 0.1151.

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

The catalog uses mechanism names because assumption numbers can differ
between sources. Choose the analysis by the quantity you want to vary.

| Question | Function |
|----|----|
| How much bias would tip a mean-based share mediated to a threshold? | [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md) |
| How does \\P\_{med}\\ change with residual mediator-outcome correlation? | `pmed_probability_sensitivity(method = "residual_correlation")` |
| How does \\P\_{med}\\ change if the two worlds’ draws are dependent? | `pmed_probability_sensitivity(method = "gaussian_cross_world")` |
| Measurement error (misclassification), with bounds on the natural effects | `medrobust::bound_ne()` (a separate package) |

``` r

sensitivity_catalog()   # one row per analysis, including those not built yet
sensitivity_info(s1)    # the row for the analysis that produced a result
```

To find the confounding analysis, use
`sensitivity_catalog(relaxes = "residual_correlation")`. The display in
[`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)
lists related assumptions by source. Several labels can describe one
analysis with a single parameter.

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
measurement error.

## Reference

Makarov, G. D. (1982). Estimates for the distribution function of a sum
of two random variables when the marginal distributions are fixed.
*Theory of Probability and Its Applications*, 26(4), 803–806.
<https://doi.org/10.1137/1126086>

**Next:** read [Choosing a confidence
interval](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.md).
