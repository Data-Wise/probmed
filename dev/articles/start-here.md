# Where to start

[Home](https://data-wise.github.io/probmed/) › Where to start

**Use this when:** you are new to probmed, or you are not sure which
article or function you need.

Find the question closest to yours. Each row names one place to start.

| Your question | Start here |
|----|----|
| What is $`P_{med}`$, and how do I compute it from fitted models? | [Introduction to probmed](https://data-wise.github.io/probmed/dev/articles/introduction.md) |
| I have a lavaan model | [Working with lavaan Models](https://data-wise.github.io/probmed/dev/articles/lavaan-integration.md) |
| I already ran [`mediation::mediate()`](https://rdrr.io/pkg/mediation/man/mediate.html) | [Integration with the mediation Package](https://data-wise.github.io/probmed/dev/articles/mediation-integration.md) |
| I have more than one mediator | [Parallel mediation: joint P_med](https://data-wise.github.io/probmed/dev/articles/parallel-mediation.md) |
| Which confidence interval should I use? | [Choosing a confidence interval for P_med](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.md) |
| How sensitive is the result to M-Y confounding or to cross-world dependence? (a mean-based ratio, and $`P_{med}`$ itself; experimental) | [Sensitivity to confounding and cross-world dependence](https://data-wise.github.io/probmed/dev/articles/sensitivity-analysis.md) |
| Does the effect decompose additively enough to interpret one proportion? (experimental) | [Gauge-calibrated proportion mediated: the residual W](https://data-wise.github.io/probmed/dev/articles/gauge-residual.md) |
| I want a short recipe for a common task | [Cookbook: common tasks](https://data-wise.github.io/probmed/dev/articles/cookbook.md) |
| Where is the definition, and how was it validated? | [the estimand](https://data-wise.github.io/probmed/dev/articles/technical-note-estimand.md) and [the validation record](https://data-wise.github.io/probmed/dev/articles/technical-note-validation.md) |

Other estimands, such as the incremental curve, the Sobol and
Wasserstein versions and the scale-indexed flow, are compared in [Modern
estimands](https://data-wise.github.io/probmed/dev/articles/modern-estimands.md).

For what the package does not support, and what its confidence intervals
do and do not guarantee, read [Status and known
limitations](https://data-wise.github.io/probmed/#status-and-known-limitations)
on the home page.

## Related packages

probmed is part of the mediationverse for mediation analysis in R.

| Package | Purpose | Role |
|----|----|----|
| [medfit](https://github.com/data-wise/medfit) | Model fitting, extraction, bootstrap | Foundation (probmed requires medfit 0.21.3 or later) |
| probmed (this package) | Probabilistic effect size (P_med) | Application |
| [RMediation](https://github.com/data-wise/rmediation) | Confidence intervals (DOP, MBCO) | Application |
| [medrobust](https://github.com/data-wise/medrobust) | Sensitivity analysis | Application |
| [medsim](https://github.com/data-wise/medsim) | Simulation infrastructure | Support |

## References

- Tofighi, D. (In Press). *Probabilistic Effect Sizes for Mediation
  Analysis*.
- MacKinnon, D. P. (2008). *Introduction to Statistical Mediation
  Analysis*. Lawrence Erlbaum Associates.

**Next:** read [Introduction to
probmed](https://data-wise.github.io/probmed/dev/articles/introduction.md).
