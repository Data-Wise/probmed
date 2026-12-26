# Choosing a confidence interval for P_med

[Home](https://data-wise.github.io/probmed/dev/) › Choosing a confidence
interval for P_med

**Use this when:** you are choosing among the plugin, bootstrap, MBCO
and model-bootstrap methods.

`pmed(method = )` offers five inference modes. This article states what
each does and what the calibration study supports. The numbers come from
the frozen calibration run of 2026-10-14 (36 cells, 2000 replications
each; [the calibration
report](https://github.com/Data-Wise/probmed/blob/main/docs/reports/CALIBRATION-2026-10-14.md)
is in the repository); the model-bootstrap numbers come from the rerun
described in the same report.

## Decision guide

| Situation | Use | Why |
|----|----|----|
| Quick look, no interval | `"plugin"` | Point estimate only |
| Gaussian M and Y, default | `"parametric_bootstrap"` | Fast; samples from N(theta, Sigma) |
| Normality questionable | `"nonparametric_bootstrap"` | Resamples rows and refits |
| Gaussian with covariates, want a deterministic interval | `"mbco"` | Likelihood-ratio inversion; evaluated on a finite calibration design |
| Binary M or Y with covariates | `"model_bootstrap"` | Re-estimates residual scales on simulated data |

The nonparametric and model bootstraps require at least 99% valid draws
for intervals. For binary models install `lpSolve` to check separation.
Separated or unchecked draws are excluded. Compare
`result@diagnostics$n_valid` with `result@n_boot`.

## MBCO

MBCO (model-based constrained optimization; Tofighi and Kelley, 2020)
inverts a likelihood-ratio test for the product of the two paths. The
result is deterministic.

No undercoverage failure was detected under the study’s decision rule in
the reported finite calibration design. This does not establish a
uniform coverage guarantee. The coverage statements below apply only to
the tested configurations; the `near_double_null` flag marks the core of
the conservative region, not all of it.

- **Coverage.** All but one of the nominal cells with a well identified
  nonzero path pass (coverage .944 to .958 across N = 50, 250, 1000).
  The exception, a = 0.5 and b = 0 at N = 50, is inconclusive at .973,
  on the conservative side.
- **Conservative at the double null.** At a = b = 0 coverage is about
  .997, and next to it (a = b = 0.05) about .994 at N = 50 and 250.
  Every failure in the study is over-coverage. The flag
  `@diagnostics$pmed$near_double_null` marks this region.
- **A calibrated cutoff was rejected.** The conservativeness is not
  confined to the null test, and the candidate recalibrations failed
  ([the feasibility
  report](https://github.com/Data-Wise/probmed/blob/main/docs/reports/MBCO-NULL-T5-FEASIBILITY-2026-10-14.md)).
- **Numerical status.** Only verified endpoints set `converged = TRUE`.
  A disconnected confidence set or a failed profile returns missing
  bounds, and a truncated bound is not a verified likelihood-ratio
  endpoint. The scan for a disconnected P_med set has a finite
  resolution, recorded in `@diagnostics`, and can miss narrower pieces.
  With one mediator, the interval for the indirect effect needs no such
  scan: the accepted values always form one interval, and each limit is
  computed in two ways. Parallel mediators use a separate scan, whose
  limits can be too narrow; the natural indirect effect therefore has no
  MBCO interval there. See [Parallel
  mediation](https://data-wise.github.io/probmed/dev/articles/parallel-mediation.html#mbco-deterministic).
- **Null and residual variance.** The test of no mediation takes the
  better of the two reduced models, a = 0 and b = 0. For a single
  mediator, the point estimate and the likelihood both use the
  maximum-likelihood residual variance (residual sum of squares divided
  by n).

## Model bootstrap

Opt-in; the suggested method for binary designs. Coverage varies by
design. In the [calibration
study](https://github.com/Data-Wise/probmed/blob/main/docs/reports/CALIBRATION-2026-10-14.md),
9 of 15 cells pass, 8 of them among the 10 cells at N = 250 and N =
1000. Gaussian M and Y at N = 1000 is inconclusive and leans low (.934,
95% CI .923 to .945). A 5% binary outcome at N = 50 or 250 is a
fit-failure regime: at N = 250 about 75% of replications return no
interval, and coverage among the complete ones is .955. At N = 50 the
other binary designs also lose intervals. Do not quote 95% coverage for
this method in general.

## Percentile bootstrap

Percentile intervals from the parametric and nonparametric bootstraps
carry Monte Carlo inflation. Each draw evaluates \\P\_{med}\\ by
simulating `n_sim` pairs of outcomes (10,000 by default), and that noise
widens the interval, most visibly in large samples. To reduce it, raise
`n_sim`, for example to 1e5; a larger `n_boot` does not remove it. Use
at least 1000 draws, and report `n_boot`, `n_sim` and the seed.

## Reporting checklist

1.  State the treatment contrast (`x_ref`, `x_value`) and the method.
    For a bootstrap, add `n_boot`, `n_sim` and the seed. With an `X:M`
    interaction, add `outcome_treatment`.
2.  For MBCO, report the interval status and whether `near_double_null`
    is set.
3.  For the nonparametric and model bootstraps, report the number of
    valid draws (`result@diagnostics$n_valid` out of
    `result@diagnostics$n_requested`).
4.  Do not claim nominal coverage outside the calibrated design: single
    mediator, binary treatment, with or without one binary covariate.

## References

- Tofighi, D., & Kelley, K. (2020). Improved inference in mediation
  analysis: Introducing the model-based constrained optimization
  procedure. *Psychological Methods*, *25*(4), 496-515.
  <https://doi.org/10.1037/met0000259>

**Next:** read [Cookbook: common
tasks](https://data-wise.github.io/probmed/dev/articles/cookbook.md).
