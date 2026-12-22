# Where to start

[Home](https://data-wise.github.io/probmed/dev/) › Where to start

**Use this when:** you are new to probmed, or you are not sure which
article or function you need.

Find the question closest to yours. Each row names one place to start.

| Your question | Start here |
|----|----|
| What is \\P\_{med}\\, and how do I compute it from fitted models? | [Introduction to probmed](https://data-wise.github.io/probmed/dev/articles/introduction.md) |
| I already fitted [`lm()`](https://rdrr.io/r/stats/lm.html) or [`glm()`](https://rdrr.io/r/stats/glm.html) models | [Using probmed with medfit](https://data-wise.github.io/probmed/dev/articles/medfit-integration.md) |
| I have a lavaan model | [Working with lavaan Models](https://data-wise.github.io/probmed/dev/articles/lavaan-integration.md) |
| I already ran [`mediation::mediate()`](https://rdrr.io/pkg/mediation/man/mediate.html) | [Integration with the mediation Package](https://data-wise.github.io/probmed/dev/articles/mediation-integration.md) |
| Which confidence interval should I use? | [Choosing a confidence interval for P_med](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.md) |
| [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md) stopped with an error or the interval is missing | [Troubleshooting](https://data-wise.github.io/probmed/dev/articles/troubleshooting.md) |
| I want a short recipe for a common task | [Cookbook: common tasks](https://data-wise.github.io/probmed/dev/articles/cookbook.md) |
| How robust is \\P\_{med}\\ to unmeasured confounding or cross-world dependence? | [Sensitivity analysis](https://data-wise.github.io/probmed/dev/articles/sensitivity-analysis.md) |
| Treatment acts through several mediators at once | [Parallel mediation](https://data-wise.github.io/probmed/dev/articles/parallel-mediation.md) |
| Where is the definition? | [the estimand](https://data-wise.github.io/probmed/dev/articles/technical-note-estimand.md) |

For what the package does not support, and what its confidence intervals
do and do not guarantee, read [Status and known
limitations](https://data-wise.github.io/probmed/dev/#status-and-known-limitations)
on the home page.

## Related packages

probmed is part of the mediationverse for mediation analysis in R.

| Package | Purpose | Role |
|----|----|----|
| [medfit](https://github.com/data-wise/medfit) | Model fitting, extraction, bootstrap | Foundation (probmed requires medfit 0.21.3 or later) |
| probmed (this package) | Probabilistic effect size (P_med) | Application |
| [RMediation](https://github.com/data-wise/rmediation) | Confidence intervals (DOP, MBCO) | Application |
| [medrobust](https://github.com/data-wise/medrobust) | Sensitivity analysis for measurement error (bounds) | Application |
| [medsim](https://github.com/data-wise/medsim) | Simulation infrastructure | Support |

## References

- MacKinnon, D. P. (2008). *Introduction to Statistical Mediation
  Analysis*. Lawrence Erlbaum Associates.

**Next:** read [Introduction to
probmed](https://data-wise.github.io/probmed/dev/articles/introduction.md).
