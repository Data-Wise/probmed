# SPEC: natural indirect effect on the response scale; `as.data.frame()`, `confint()`, `autoplot()` (#191, rest of #195)

Status: approved by the author 2026-12-22 (rev 3). Plan tasks T8 and T9, release 0.8.0. Two parts that can ship separately; Part B's NIE rows need Part A.

## Problem

`ie_estimate` is the coefficient product. It ignores the treatment contrast (probe: the same value for contrasts of 1, 2 and -1 within each method: 0.3108 under plug-in and MBCO, 0.3058 under the parametric bootstrap) and, for a binary outcome, is on the logit scale. `PmedResult` also has no tidy export, no `confint()` and no ggplot2 plot.

## Part A: NIE

**Estimand:** E[Y(x, M(x))] - E[Y(x, M(x*))], averaged over the same covariate rows P_med uses. With `X:M`, the outcome-model treatment is held at h, as for P_med.

**New properties,** default missing or empty: `nie_estimate`, `nie_ci_lower`, `nie_ci_upper`, `nie_boot_estimates`. `ie_*` does not change.

| Mediator, outcome | NIE | Interval |
|---|---|---|
| Gaussian, Gaussian | `ie * D` | `ie` interval times D; swap the endpoints when D < 0 |
| any, binary | the risk difference p1 - p0, computed exactly (below) | percentiles of the same quantity per draw |
| binary, Gaussian | `b * mean(g(lp + a*x) - g(lp + a*x*))` over rows, g the inverse link, lp the rest of the mediator's linear predictor | percentiles of the same quantity per draw |
| parallel Gaussian | total `ie * D` | as in row 1 |

- **Binary outcome.** The identity NIE = 2 * P_med - 1 holds for 0/1 outcomes, whatever their dependence, but the stored P_med is simulated. In the review, at a contrast of 0.1 and `n_sim = 10000`, `2 * P_med - 1` had Monte Carlo SD 0.0061 around 0.0069 and the wrong sign for 12% of seeds; the interval was (-0.0082, 0.0209) against (0.0038, 0.0092) computed exactly. So the NIE does not reuse the simulated P_med:
  - binary mediator: the exact sum over M = 0, 1;
  - Gaussian mediator, probit outcome: the closed form;
  - Gaussian mediator, logit outcome: a trapezoid rule on standard normal z in [-8.5, 8.5] with step at most `min(0.1, 1 / |b * sigma_M|)`, chosen once per draw. Checked against `stats::integrate()` for `|b * sigma_M|` from 0.01 to 100: largest error 1.3e-9 (171 nodes up to 10, 511 at 30, 1701 at 100). Gauss-Hermite with a fixed count is not used: it converges slowly for steep slopes.
  - Cost: about 12 ms per draw at n = 5000 and 171 nodes, so about 12 s for 1000 draws; proportional to n. Evaluate rows in blocks to bound memory. For n above 1000, evaluate the integral on a grid of the linear predictor and interpolate with a spline, provided a test shows an error below 1e-8; otherwise keep the direct rule.
  - Printed NIE and `2 * P_med - 1` will therefore differ by simulation noise. Document that.
- For a binary mediator with a Gaussian outcome, `2 * P_med - 1` is not the NIE: probe values are -0.0115 for that, -0.0262 for the NIE and -0.1130 for a*b.
- Rows: the original analysis rows for all three bootstraps. The nonparametric bootstrap refits on resampled rows but standardizes over the original ones, as P_med does.
- `nie_estimate` for Gaussian models is the stored `ie_estimate` times D. That is the mean of the draws for complete parametric and nonparametric runs, and the plug-in value for the model bootstrap and for incomplete runs. The other rows follow the same rule by method.
- D = 0 gives exactly 0.
- MBCO scales the IE interval by the known constant D and follows the status of the IE scan, not the P_med scan.
- When a bootstrap interval is withheld (too few valid draws), the NIE interval is missing too.
- Append the new properties last, so positional construction does not shift, and have the validator check the bound order.
- **Old saved objects** lack the new properties. `print()`, `summary()` and Part B must not fail on them. Defaults do not apply to a loaded object, so read the properties through one accessor that uses `S7::prop_exists()` and returns `NA`. Test with a file saved by an installed 0.7.1.
- `print()` and `summary()` show the NIE below the indirect effect and keep the present label "Product of Coefficients", which tests pin.

## Part B: methods

1. **`as.data.frame(x)`**: one row per effect (`"p_med"`, `"nie"`) with columns `effect`, `estimate`, `ci_lower`, `ci_upper`, `ci_level`, `method`, `n_boot`. The `nie` row is always present and is `NA` for old objects. Unname the stored bounds, which otherwise become row names. Accept and ignore `row.names` and `optional`.
2. **`confint(object, parm, level)`**: a matrix with rows `p_med` and `nie` and the usual percent column names.
   - `level` defaults to the level stored in the result (compared with a tolerance) and then returns the stored bounds, including `NA` when an interval was withheld.
   - Another level is recomputed from the draws only when `all(is.finite(draws))`; otherwise stop. This is stricter than the 99% rule on purpose.
   - MBCO at another level stops and says to rerun `pmed(ci_level = )`. Plug-in stops: it has no interval.
3. **`autoplot(object)`**: a histogram of the draws, the estimate and the interval, matching `plot()`. It drops non-finite draws, sets limits with `coord_cartesian()`, and has the same no-draws messages (`SPEC-194-195a`). Registered with `S3method(ggplot2::autoplot, ...)`, so ggplot2 stays optional; a probe package confirmed this works with ggplot2 4.0.3 and S7 0.2.2.
4. The dichotomized-outcome helper in #195 is deferred.

## Tests

- NIE against an independent oracle for each table row: exact for Gaussian, `stats::integrate()` over the mediator for a binary outcome, tolerance 1e-6, including `|b * sigma_M|` of 0.01, 10 and 30. Contrasts of 1, 2 and -1; `X:M` at two values of h; `lower <= upper` always.
- For a binary outcome, `2 * P_med - 1` at `n_sim = 1e6` agrees within 4 Monte Carlo standard errors.
- Positive controls that must fail: `a*b` and `2 * P_med - 1` for a binary mediator with a Gaussian outcome, the wrong h, and resampled rows in the nonparametric bootstrap.
- `ie_*` and every existing property identical to 0.7.1.
- For a bootstrap interval that was not withheld, the endpoints equal the quantiles of `nie_boot_estimates` within 1e-12.
- A 0.7.1 result file prints, summarizes and converts.
- `confint()`: default equals the stored bounds for every method that has an interval; `NA` for a withheld one; the refusals above; `parm` by name and by number.
- `autoplot()`: returns a ggplot object, builds without warnings, and is skipped when ggplot2 is missing. One draw set contains an `NA`. The package loads and all else runs without ggplot2.

## Documentation

NEWS names the four new properties and three methods; `_pkgdown.yml`; `?PmedResult`; one short example in the introduction.

## Author decisions (2026-12-22)

1. The binary-outcome NIE is computed exactly, not as `2 * P_med - 1`; the extra code and run time are accepted.
2. ggplot2 may be added to Suggests, for `autoplot()`.

## Out of scope

Natural direct or total effects; odds ratios; NIE for the sensitivity classes; the dichotomized-outcome helper.

## Commands

```bash
export VECLIB_MAXIMUM_THREADS=1 NOT_CRAN=true
Rscript -e 'devtools::document(); devtools::test(filter = "nie|result-methods|print|estimand")'
Rscript -e 'devtools::test()'
Rscript -e 'rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "error")'
```

## Style and boundaries

- Follow `CLAUDE.md`: native pipe, namespaced non-base calls, dot-prefixed internals, scalar `if`/`else`, US spelling.
- Always: write the failing test first; run a mutation check on each new branch; run the full suite before calling the work done.
- Ask first: a new dependency, a changed default, a changed estimate for any call that runs today (beyond what this spec lists).
- Never: edit medfit or the manuscript repository; release or submit anything.

## Review record

- Rev 1, independent `probmed-reviewer`, 2026-12-22: FAIL with no blocker; the formulas were confirmed for all four model pairs, `X:M` and parallel. Applied: exact risk difference in place of the noisy identity, original rows, the point-estimate rule by method, `confint()` refusals, old objects, bound names, non-finite draws, print label, contrast 0, validator and positive controls.
- Rev 2, second independent review, 2026-12-22: FAIL on one major finding in Part A, applied: the quadrature rule was not implementable as stated. The replacement rule was checked here. No findings in Part B.
- Rev 3 has not been reviewed again.
