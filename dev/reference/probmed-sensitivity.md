# Sensitivity Analyses in probmed

probmed has several sensitivity analyses. They answer different
questions, so tell them apart by what they **vary**, what they **hold**,
which **estimand** they target and what kind of **evidence** they give.
[`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md)
lists them;
[`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)
describes the one that produced a result.

|  |  |  |  |
|----|----|----|----|
| Function | Estimand | Varies | Parameter |
| [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md) | indirect/total ratio | additive numerator offset | `b` |
| [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md) `"residual_correlation"` | P_med | unmeasured mediator-outcome confounding | `rho` |
| [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md) `"gaussian_cross_world"` | P_med | cross-world couplings | `rho_m`, `rho_y` |
| [`incr_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/incr_sensitivity.md) | incremental ratio share | additive numerator offset per `delta` | `b` |

Not yet available: sensitivity analyses for
[`sobol_pmed()`](https://data-wise.github.io/probmed/dev/reference/sobol_pmed.md),
[`wasserstein_pmed()`](https://data-wise.github.io/probmed/dev/reference/wasserstein_pmed.md)
and
[`rg_flow_contrast()`](https://data-wise.github.io/probmed/dev/reference/rg_flow_contrast.md).
The package medrobust bounds effects under differential
misclassification (a different mechanism and a different kind of
evidence: bounds, not scenarios).

## Reading thresholds

[`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md)
reports additive bias `b` in numerator units. `tipping_indirect` brings
the indirect effect to zero. `tipping_threshold` brings the
indirect-to-total ratio to the requested ratio target. At each tilt
factor,
[`incr_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/incr_sensitivity.md)
reports the bias in the mediated derivative that makes the incremental
share zero or reaches a ratio target.

For
[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md),
`threshold` targets the tie-adjusted probability for the chosen outcome
order (default target 0.5). The residual correlation `rho` indexes
unmeasured mediator-outcome confounding. A crossing gives the unitless
correlation at which the probability reaches the target. The Gaussian
cross-world method instead reports pairs of correlations that reach the
target for the supplied `rho_m` values, if any.

## Probability ranges

For `gaussian_cross_world`, `range_evaluated` covers the evaluated grid,
`range_attainable` covers the Gaussian dependence family and
`range_class_a` covers class A. Crossings refer to the Gaussian family
only. These ranges describe sensitivity to assumptions, without sampling
uncertainty.

## Assumption labels

[`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)
displays related assumption labels with their sources. A label can mean
different things in different sources. Filter the catalog by mechanism
key even when several labels apply.

## See also

[`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md),
[`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)

Other sensitivity analyses:
[`incr_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/incr_sensitivity.md),
[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md),
[`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md),
[`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md),
[`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)
