# Choosing a confidence interval for P_med

[Home](https://data-wise.github.io/probmed/dev/) › Choosing a confidence
interval for P_med

**Use this when:** you are choosing among the plugin, bootstrap, MBCO
and model-bootstrap methods.

`pmed(method = )` offers five inference modes. This article states what
each does and what our simulation studies support. The numbers in the
MBCO and model-bootstrap sections come from the calibration run of
2026-10-14 (36 cells, 2000 replications each) and its rerun of the model
bootstrap ([the calibration
report](https://github.com/Data-Wise/probmed/blob/main/docs/reports/CALIBRATION-2026-10-14.md)
is in the repository), unless another study is named. The \\P\_{med}\\
coverage of the three bootstraps comes from a [study of
2026-12-26](#percentile-bootstrap), and the numbers for the natural
indirect effect from [another one](#natural-indirect-effect).

## Decision guide

| Situation | Use | Why |
|----|----|----|
| Quick look, no interval | `"plugin"` | Point estimate only |
| Gaussian M and Y, default | `"parametric_bootstrap"` | Fast; samples the coefficients from N(theta, Sigma) and the residual variances |
| lavaan fit with few rows for its covariates | [`lm()`](https://rdrr.io/r/stats/lm.html) fits with the default | The default intervals of an SEM fit are too narrow there: 82% coverage with 20 rows, three covariates and a strong effect |
| Normality questionable | `"nonparametric_bootstrap"` | Resamples rows and refits |
| Gaussian with covariates, want a deterministic interval | `"mbco"` | Likelihood-ratio inversion; evaluated on a finite calibration design. Several mediators: assumes that their residuals are not correlated |
| Binary M or Y with covariates | `"model_bootstrap"` | Re-estimates residual scales on simulated data |

The nonparametric and model bootstraps require at least 99% valid draws
for intervals. For binary models install `lpSolve` 5.6.18 or later to
check separation. Separated or unchecked draws are excluded. Compare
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
- **A lower result in the second study.** For Gaussian M and Y at N =
  1000, P_med coverage was .939 (95% range .927 to .949) in the [study
  of
  2026-12-26](https://github.com/Data-Wise/probmed/blob/main/docs/reports/COVERAGE-NIE-2026-12-26.md).
  It was .947 at N = 50 and .951 at N = 250.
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
  computed in two ways. Parallel mediators use another search, which
  reports an interval only when it finds no accepted value beyond a
  limit by more than a ten-thousandth of the interval width. See
  [Parallel
  mediation](https://data-wise.github.io/probmed/dev/articles/parallel-mediation.html#mbco-deterministic).
- **Null and residual variance.** The test of no mediation takes the
  better of the two reduced models, a = 0 and b = 0. For a single
  mediator, the point estimate and the likelihood both use the
  maximum-likelihood residual variance (residual sum of squares divided
  by n).

## Model bootstrap

Opt-in; the suggested method for binary designs. Coverage varies by
design. The numbers in this section are from the [calibration
study](https://github.com/Data-Wise/probmed/blob/main/docs/reports/CALIBRATION-2026-10-14.md),
which simulated \\P\_{med}\\ (now `evaluator = "simulate"`). For the
exact default with a Gaussian outcome, use the table in the next
section.

In the calibration study, 9 of 15 cells pass, 8 of them among the 10
cells at N = 250 and N = 1000. Gaussian M and Y at N = 1000 is
inconclusive and leans low (.934, 95% CI .923 to .945); exact intervals
on the same datasets cover .940. A 5% binary outcome at N = 50 or 250 is
a fit-failure regime: at N = 250 about 75% of replications return no
interval, and coverage among the complete ones is .955. At N = 50 the
other binary designs also lose intervals. Do not quote 95% coverage for
this method in general.

## Percentile bootstrap

The parametric and nonparametric bootstraps report percentiles of their
draws. Use at least 1000 draws, and report `n_boot` and the seed.

The table shows how often the 95% \\P\_{med}\\ intervals of the three
bootstraps contained the true value: 2,000 datasets per cell, a Gaussian
outcome, standard error about .005. For the parametric column the
residual SDs were kept fixed, as the default method did then; now it
draws them, and the intervals for a Gaussian variable are a little
wider. A percentage in parentheses is the share of datasets that gave an
interval, when it was not all of them.

| Design            | N    | Parametric | Nonparametric | Model       |
|-------------------|------|------------|---------------|-------------|
| Gaussian M        | 50   | 0.943      | 0.939         | 0.945       |
| Gaussian M        | 250  | 0.944      | 0.948         | 0.943       |
| Gaussian M        | 1000 | 0.933      | 0.940         | 0.940       |
| binary M          | 50   | 0.989      | 0.990 (92%)   | 0.989 (95%) |
| binary M          | 250  | 0.948      | 0.948         | 0.948       |
| binary M          | 1000 | 0.948      | 0.948         | 0.948       |
| Gaussian M, b = 0 | 250  | 0.943      | 0.941         | 0.946       |
| Gaussian M, b = 0 | 1000 | 0.956      | 0.955         | 0.951       |
| binary M, b = 0   | 250  | 0.981      | 0.981         | 0.980       |
| binary M, b = 0   | 1000 | 0.959      | 0.955         | 0.957       |
| Gaussian M, a = 0 | 250  | 0.947      | 0.950         | 0.951       |
| Gaussian M, a = 0 | 1000 | 0.950      | 0.948         | 0.952       |
| binary M, a = 0   | 250  | 0.956      | 0.954         | 0.957       |
| binary M, a = 0   | 1000 | 0.954      | 0.952         | 0.952       |

- **N = 250 or 1000:** coverage is .933 to .959, except with a binary
  mediator, b = 0 and N = 250, where the intervals are too wide.
- **Gaussian mediator, N = 1000:** the default method covers .933 (95%
  range .922 to .944), the other two .940. This may be chance or a small
  shortfall.
- **No effect (a = 0 or b = 0):** at N = 1000 the intervals exclude .5
  in 4% to 5% of the datasets, as they should. At N = 250 it is 4% to
  6%, but only 2% with a binary mediator and b = 0. Both paths 0 was not
  studied.
- **N = 50:** with a binary mediator the intervals are too wide, and the
  nonparametric and model bootstraps sometimes give none. With a
  Gaussian mediator coverage is .939 to .945; the nonparametric
  bootstrap is the low one (95% range .928 to .949).

The
[report](https://github.com/Data-Wise/probmed/blob/main/docs/reports/COVERAGE-EXACT-2026-12-26.md)
has every cell with its 95% range and what was not studied.

Each draw’s \\P\_{med}\\ is computed exactly from its coefficients.
Versions that simulated it (before exact values became the default, new
in version 0.9.0) used `n_sim` pairs of outcomes (10,000 by default),
and that noise made these intervals too wide, most visibly in large
samples: in the [coverage study of
2026-12-26](https://github.com/Data-Wise/probmed/blob/main/docs/reports/COVERAGE-NIE-2026-12-26.md),
made with simulated values, they covered .969 to .999 at N = 1000
instead of .95. With an effect they were 1.2 to 1.6 times as wide as
those of the model bootstrap. `evaluator = "simulate"` still gives
intervals of that kind.

With a binary outcome the exact interval is the interval of the natural
indirect effect on another scale, \\P\_{med} = (\mathrm{NIE} + 1) / 2\\.
The table in the next section therefore implies its coverage.

## Natural indirect effect

The table shows how often 95% intervals for the natural indirect effect
(`nie_ci_lower`, `nie_ci_upper`) contained the true value: 2,000
datasets per cell, standard error about .005. It counts only the
datasets that gave an interval; a percentage in parentheses is their
share when it was not all of them. MBCO needs a Gaussian mediator and
outcome.

| Design | N | Parametric | Nonparametric | Model | MBCO |
|----|----|----|----|----|----|
| Gaussian M, Gaussian Y | 50 | 0.944 | 0.936 | 0.947 | 0.946 |
| Gaussian M, Gaussian Y | 250 | 0.945 | 0.946 | 0.946 | 0.950 |
| Gaussian M, Gaussian Y | 1000 | 0.939 | 0.941 | 0.941 | 0.945 |
| Gaussian M, binary Y (5%) | 50 | 0.999 (36%) | none (0%) | none (0%) |  |
| Gaussian M, binary Y (5%) | 250 | 0.948 (98%) | 0.949 (25%) | 0.965 (25%) |  |
| Gaussian M, binary Y (5%) | 1000 | 0.950 | 0.939 | 0.943 |  |
| Gaussian M, binary Y (50%) | 50 | 0.935 | 0.947 (92%) | 0.951 (95%) |  |
| Gaussian M, binary Y (50%) | 250 | 0.946 | 0.947 | 0.947 |  |
| Gaussian M, binary Y (50%) | 1000 | 0.944 | 0.944 | 0.943 |  |
| binary M, Gaussian Y | 50 | 0.988 | 0.988 (92%) | 0.989 (94%) |  |
| binary M, Gaussian Y | 250 | 0.949 | 0.950 | 0.952 |  |
| binary M, Gaussian Y | 1000 | 0.948 | 0.948 | 0.945 |  |
| binary M, binary Y (50%) | 50 | 0.997 (\>99%) | 1.000 (78%) | 0.999 (85%) |  |
| binary M, binary Y (50%) | 250 | 0.946 | 0.943 | 0.944 |  |
| binary M, binary Y (50%) | 1000 | 0.954 | 0.954 | 0.953 |  |
| Gaussian M, binary Y (50%), a = 0 | 250 | 0.963 | 0.960 | 0.962 |  |
| Gaussian M, binary Y (50%), a = 0 | 1000 | 0.946 | 0.943 | 0.944 |  |
| binary M, Gaussian Y, a = 0 | 250 | 0.956 | 0.956 | 0.954 |  |
| binary M, Gaussian Y, a = 0 | 1000 | 0.954 | 0.954 | 0.951 |  |

- **N = 250 or 1000, outcome not rare:** coverage is .939 to .963, and
  every dataset gives an interval.
- **N = 50:** the intervals are too wide when the mediator is binary.
  With a Gaussian mediator, coverage was low in two cells: .935
  (parametric, 50% binary outcome) and .936 (nonparametric, Gaussian
  outcome). In the designs with a binary variable, the nonparametric and
  model bootstraps often give none.
- **Rare outcome (5%):** below N = 1000 most datasets give no interval
  from the nonparametric and model bootstraps. The parametric bootstrap
  does not refit the models, so it has no such check.
- **Not studied:** both paths 0, several mediators, an `X:M`
  interaction, transformed variables and misspecified models.

The
[report](https://github.com/Data-Wise/probmed/blob/main/docs/reports/COVERAGE-NIE-2026-12-26.md)
has every cell with its 95% range.

## Reporting checklist

1.  State the treatment contrast (`x_ref`, `x_value`) and the method.
    For a bootstrap, add `n_boot` and the seed, and `n_sim` if you used
    `evaluator = "simulate"`. With an `X:M` interaction, add
    `outcome_treatment`.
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
