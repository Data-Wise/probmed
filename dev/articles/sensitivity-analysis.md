# Sensitivity analysis for unmeasured M-Y confounding

[Home](https://data-wise.github.io/probmed/) › Sensitivity analysis for
unmeasured M-Y confounding

**Use this when:** you want to know how much mediator-outcome
confounding a result could tolerate.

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

# d: your data frame with treatment X, mediator M and outcome Y
fit <- extract_mediation(
  lm(M ~ X, data = d), treatment = "X", mediator = "M",
  model_y = lm(Y ~ X + M, data = d), data = d
)
s1 <- pmed_probability_sensitivity(fit)                              # confounding trace
s2 <- pmed_probability_sensitivity(fit, method = "gaussian_cross_world")  # A5 coupling
s1@crossings
s2@range_attainable
plot(s1)
```

For the simulated example in
[`?pmed_probability_sensitivity`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
(400 rows, seed 1), the reference value at independence is 0.581. The
confounding trace reaches 0.5 at `rho` of about 0.51, so a residual
correlation that large would bring $`P_{med}`$ to the 0.5 null. Over
`rho` in \[-0.6, 0.6\] the evaluated range is 0.479 to 0.616. Under
cross-world coupling the attainable range is 0.558 to 1.000, and no
scenario reaches 0.5: with a positive indirect effect, coupling cannot
push $`P_{med}`$ below 0.5. Use `threshold` to ask about another level.

Three things to keep straight:

1.  These are **scenario analyses, not identified estimates**. The
    ranges are sensitivity ranges, not sampling uncertainty, and no
    confidence interval is computed.
2.  The *evaluated* range covers the scenarios on your grid. The
    *attainable* range covers the whole domain of the parameter, in
    closed form. Report the attainable range when you want a statement
    that does not depend on the grid.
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

1.  Pick a threshold that matters substantively (zero is the usual one).
2.  Compare the tipping bias to the size of covariate effects you can
    name. A tipping bias larger than any measured confounder is evidence
    of robustness; a smaller one is not.
3.  Report the E-value, if used, as a coarse summary, not as a test.

This analysis addresses M-Y confounding only. It does not address
treatment-mediator confounding, measurement error, or the boundary
behavior described in [Modern
estimands](https://data-wise.github.io/probmed/dev/articles/modern-estimands.html#boundary-behavior).

**Next:** read [Modern
estimands](https://data-wise.github.io/probmed/dev/articles/modern-estimands.md).
