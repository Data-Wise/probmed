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
| [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md) `"residual_correlation"` | P_med | residual correlation | `rho` |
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

## Assumption numbers

Assumption numbers belong to a paper and collide across papers: in the
gauge and incremental papers A4 is "no exposure-induced mediator-outcome
confounding", while in the probability manuscript (`pmed.qmd`) A4 is
positivity and mediator-outcome unconfoundedness sits inside A1. The
catalog therefore keys on mechanism names and shows numbers only as
aliases scoped to a paper.

## See also

[`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md),
[`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)

Other sensitivity analyses:
[`incr_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/incr_sensitivity.md),
[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md),
[`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md),
[`sensitivity_catalog()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_catalog.md),
[`sensitivity_info()`](https://data-wise.github.io/probmed/dev/reference/sensitivity_info.md)
