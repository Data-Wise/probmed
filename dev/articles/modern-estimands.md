# Modern estimands: gauge, incremental, Sobol, Wasserstein and rg-flow

[Home](https://data-wise.github.io/probmed/dev/) › Modern estimands:
gauge, incremental, Sobol, Wasserstein and rg-flow

**Use this when:** you want to know which estimand fits your question.

## Overview

[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
computes the core \\P\_{med}\\: with treatment held at \\x\\ for both
potential outcomes, the probability that \\Y(x, M(x))\\ exceeds \\Y(x,
M(x^\*))\\, ties counted as one half. This article maps the other
estimands in the package, what each is for, and the caveats the package
states openly. The code chunks are not evaluated here; see each
function’s help page for runnable examples.

| Function | Result class | What it estimates | Where to read more |
|----|----|----|----|
| [`ward_residual()`](https://data-wise.github.io/probmed/dev/reference/ward_residual.md) | `GaugePmedResult` | Gauge-calibrated P_med (residual over observed effect), with weak-identification gates | [`ward_residual()`](https://data-wise.github.io/probmed/dev/reference/ward_residual.md), the gauge-residual article |
| [`incr_pmed()`](https://data-wise.github.io/probmed/dev/reference/incr_pmed.md) | `IncrPmedResult` | Incremental P_med at shift \\\delta\\ | [`incr_pmed()`](https://data-wise.github.io/probmed/dev/reference/incr_pmed.md), the incremental article |
| [`incr_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/incr_sensitivity.md) | (tipping table) | Per-\\\delta\\ mediator-outcome tipping analysis | [`incr_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/incr_sensitivity.md) |
| [`sobol_pmed()`](https://data-wise.github.io/probmed/dev/reference/sobol_pmed.md) | `SobolPmedResult` | Variance-scale P_med | [`sobol_pmed()`](https://data-wise.github.io/probmed/dev/reference/sobol_pmed.md) |
| [`wasserstein_pmed()`](https://data-wise.github.io/probmed/dev/reference/wasserstein_pmed.md) | `WassersteinPmedResult` | \\P^W\_{med} = NIE^W / (NIE^W + NDE^W)\\ from 2-Wasserstein distances between corner laws | [`wasserstein_pmed()`](https://data-wise.github.io/probmed/dev/reference/wasserstein_pmed.md) |
| [`rg_flow_contrast()`](https://data-wise.github.io/probmed/dev/reference/rg_flow_contrast.md) | `RgFlowResult` | Scale-indexed NIE/TE with cluster-robust influence-function inference | [`rg_flow_contrast()`](https://data-wise.github.io/probmed/dev/reference/rg_flow_contrast.md) |
| [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md) | `PmedSensitivity` | Tipping bias for a mean-based indirect-to-total effect ratio | [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md) |

[`rg_flow_contrast()`](https://data-wise.github.io/probmed/dev/reference/rg_flow_contrast.md)
and the `multilevel_designs` dataset are deliberately not P_med
variants: they estimate the classical proportion mediated and describe
cluster designs.

## Choosing an estimand

- **Plain P_med** for Gaussian or binary models with a single mediator:
  [`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md).
- **Interaction between treatment and mediator, or non-additive
  effects:** the Wasserstein proportion mediated, whose synergy term
  \\G^W = NIE^W + NDE^W - TE^W \ge 0\\ absorbs interaction.
- **Weak identification of one path:** the gauge residual, which reports
  when \\P\_{med}\\ is unreliable rather than returning a number.
- **Clustered data:**
  [`rg_flow_contrast()`](https://data-wise.github.io/probmed/dev/reference/rg_flow_contrast.md).

## Verification status

The estimators in this article are **experimental** and are available
from GitHub releases only. Their accompanying manuscript (`pmed-modern`)
is not yet published, and the package has not adopted a verification
standard for them like the one behind
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md).
The table records what the repository documents; “no record located”
means a review of this repository found none, not that the estimator is
wrong.

| Function | What the repository records | Status |
|----|----|----|
| [`ward_residual()`](https://data-wise.github.io/probmed/dev/reference/ward_residual.md) | The article states its `weak_id` flag is not a coverage diagnostic. | Experimental |
| [`incr_pmed()`](https://data-wise.github.io/probmed/dev/reference/incr_pmed.md), [`incr_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/incr_sensitivity.md) | NEWS records that confidence intervals were calibrated across \\\delta\\ after a standard-error fix (#20). That record predates the later change to the shared corner-EIF engine that [`incr_pmed()`](https://data-wise.github.io/probmed/dev/reference/incr_pmed.md) now uses, so a calibration record for the current engine was not located. | Experimental |
| [`sobol_pmed()`](https://data-wise.github.io/probmed/dev/reference/sobol_pmed.md) | Coverage transfers from the standardized input interval to Procedure B. Procedure B is conservative at the exact null (0.998 in the documented run) and under-covers near full mediation (0.887 at `Delta_d = 3/sqrt(n)`; the package flags `P_med >= 0.9`) and in the documented binary-mediator cell (0.87 at n = 2000). The `ci_B2` variant is labeled experimental. See [`?sobol_pmed`](https://data-wise.github.io/probmed/dev/reference/sobol_pmed.md). | Experimental |
| [`wasserstein_pmed()`](https://data-wise.github.io/probmed/dev/reference/wasserstein_pmed.md), [`pmedW_dr()`](https://data-wise.github.io/probmed/dev/reference/pmedW_dr.md), [`pmedW_md()`](https://data-wise.github.io/probmed/dev/reference/pmedW_md.md), [`sinkhorn_div()`](https://data-wise.github.io/probmed/dev/reference/sinkhorn_div.md) | No point estimator is adopted at the exact boundary; the Fieller interval is the supported statement near it; one lemma is not yet independently audited (see Boundary behavior). The scientific hold on the boundary diagnostics is not cleared. | Experimental |
| [`rg_flow_contrast()`](https://data-wise.github.io/probmed/dev/reference/rg_flow_contrast.md), [`rg_coarse_grain()`](https://data-wise.github.io/probmed/dev/reference/rg_coarse_grain.md), [`g_hat_eif()`](https://data-wise.github.io/probmed/dev/reference/g_hat_eif.md) | No calibration record located. | Experimental |
| [`pmed_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_sensitivity.md) | Analyzes a mean-based indirect-to-total ratio, a different quantity from the A2 and A5 sensitivity analyses of the \\P\_{med}\\ manuscript. | Experimental |
| [`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md) | Scenario analysis for the A2 and A5 sensitivity of \\P\_{med}\\ in an additive Gaussian single-mediator model. It computes no interval, and it is in the development version, not in the 0.4.2 release. | Experimental |

For comparison, the core
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
path (plug-in, parametric and nonparametric bootstrap, and the Gaussian
MBCO interval) is the one the \\P\_{med}\\ manuscript describes. Its
confidence-interval coverage statements are limited to the calibrated
design; see [Choosing a confidence
interval](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.md).

## Boundary behavior

For the binary-outcome Wasserstein proportion mediated, \\P =
\sqrt{\|d_1\|} / (\sqrt{\|d_1\|} + \sqrt{\|d_2\|})\\ has a cusp wherever
a contrast \\d_j\\ is zero. Findings from the boundary point-risk study
(documented in the repository):

- The plug-in bias at an exact zero contrast is of order \\n^{-1/4}\\,
  with coefficient \\E\|Z\|^{1/2} \approx .822\\.
- Thresholding or snapping estimators relocate the bias to a
  neighborhood of the null; they do not improve the rate.
- The frozen gate \\\|\text{bias}\|/\text{SD} \< .10\\ cannot be passed
  by any estimator with values in \\\[0, 1\]\\ in both the zero-direct
  and weak-direct cells at \\n = 500\\ (total variation between their
  data laws is about .14, against about .18 needed).
- A pilot of five reference estimators failed the author-set RMSE
  tolerances at the exact boundary; no point estimator is adopted for
  that case.
- The Fieller interval passes coverage in every archived binary cell and
  is the supported uncertainty statement near the boundary.

The full derivations, checks and decision report are in `docs/specs/`
and `docs/reports/REPORT-boundary-point-risk-2026-10-21.md`. One lemma
(a local-minimax two-point bound) is derived but not yet independently
audited.

**Next:** read [Gauge-calibrated proportion
mediated](https://data-wise.github.io/probmed/dev/articles/gauge-residual.md).
