# SPEC: natural indirect effect on the response scale; `as.data.frame()` and `confint()` (#191, part of #195)

Status: rev 5, 2026-12-26, DRAFT: reviewed, findings applied; waits for the author. Rev 3 was approved on 2026-12-22; this revision follows `plan-release-0.8.0.md` (rev 9, approved 2026-12-26), task P2. Release 0.8.0.
What changed is listed at the end.

## Problem

`ie_estimate` is the coefficient product. It ignores the treatment contrast and, for a binary mediator or outcome, it is on the link scale. `PmedResult` also has no tidy export and no `confint()`.

## Part A: the NIE

**Estimand:** `NIE = E[Y(x, M(x))] - E[Y(x, M(x*))]`, with x = `x_value` and x* = `x_ref`, averaged over the covariate rows that P_med uses. The treatment is held at x in both terms, as in P_med. (Some
authors call this the total natural indirect effect.) With `X:M` the outcome model holds the treatment at h, chosen by `outcome_treatment`, as P_med does. The causal reading needs the usual no-confounding assumptions; the help page says so.

### Formulas

D = x - x*. For row r: `m_t = l_M + a * t` for t = x or x*, where `l_M` is the rest of the mediator's linear predictor with its intercept; `u = l_Y + c' * x`, where `l_Y` is the rest of the outcome's
linear predictor, without the mediator, with its intercept. `g_M` and `g_Y` are inverse links, `q_t = g_M(m_t)`, `s = |b * sigma_M|`.

| Mediator, outcome | NIE |
|---|---|
| Gaussian, Gaussian | `a * b * D`; with `X:M`, `a * (b + d * h) * D`; parallel, `D * sum(a_j * b_j)`. The mediators' residual correlation does not matter |
| binary, Gaussian | mean over rows of `b * (q_x - q_x*)` |
| binary, binary | mean over rows of `(q_x - q_x*) * (g_Y(u + b) - g_Y(u))` |
| Gaussian, binary | mean over rows of `R(u + b * m_x) - R(u + b * m_x*)`, with `R(v) = E[g_Y(v + s * Z)]`, Z standard normal |

- Average the row values, not the factors: the mean of products is not the product of means.
- Each equation has its own link, logit or probit, in any combination. Every other family or link stops before this code, as today, and `R/nie.R` stops for it too.
- **R for a probit outcome:** `pnorm(v / sqrt(1 + s^2))`.
- **R for a logit outcome:**
  - s = 0: `plogis(v)`.
  - 0 < s <= 300: the trapezoid rule on [-8.5, 8.5] with `n = max(170, ceiling(17 * s))` panels, n + 1 nodes and half weights at the ends. Error below 2e-9 per risk (largest seen 1.4e-9, near s = 10).
  - s > 300: `pnorm(mu) - pi^2 / (6 * s^2) * mu * dnorm(mu)` with `mu = v / s`. Error at most 1.3e-10 per risk.
  - One s for each draw, so both arms use the same rule. b may have either sign: its sign stays in `b * m_t`, and only s uses the absolute value.
- **Binary outcome:** `NIE = 2 * P_med - 1` for the true values. The stored P_med is simulated, so the NIE is computed by the table and never taken from P_med. For a binary mediator with a Gaussian outcome there is no such identity.
- D = 0 gives exactly 0, stored as +0 (`1 / x` is `Inf`).

### Where it is computed

- **All Gaussian models:** once, where `.pmed_compute()` and `.pmed_compute_parallel()` return, from the stored `ie_*` values, or from the extract's paths where the table
  below says "formula at the fit". A parallel extract has no family slots and counts as Gaussian. The bootstrap and MBCO code is not edited.
- **Binary models:** `.nie_binary()` in `R/nie.R` takes the same coefficients, intercepts, `lp_m0` and `lp_y0` as `.pmed_core_simple()`; `lp_m0` and `lp_y0`
  already contain the intercepts, so they replace them and are not added to them. It is called for the plug-in and for each valid draw, next to the P_med call.
- Both come after every stop of 0.7.6, so a model that stops today never gets an NIE. No random numbers are used: seeds give the same results as before.
- Rows: the original analysis rows, also in the nonparametric bootstrap, which refits on resampled rows but averages over the original ones, as P_med does. Rows are evaluated in blocks.

### Estimate and interval, by method

| Method | `nie_estimate` | `nie_boot_estimates` | Interval |
|---|---|---|---|
| plug-in | formula at the fit | empty | none |
| parametric bootstrap, one mediator | mean of the draws | every draw | percentiles, as `ie_*` |
| nonparametric bootstrap, and both parallel bootstraps, at least 99% valid | mean of the valid draws | `NA` where the draw is not valid | percentiles of the valid draws |
| model bootstrap | formula at the fit | `NA` where the draw is not valid | the same, when at least 99% are valid |
| any bootstrap with status `"bootstrap_incomplete"` | formula at the fit | `NA` where the draw is not valid | `NA` |
| MBCO, one mediator | `ie_estimate * D` | empty | `ie` interval times D |
| MBCO, parallel | `ie_estimate * D` | empty | **always `NA`** (#248) |

- Percentiles use `stats::quantile()` with its default type. For Gaussian models "times D" applies to the stored estimate, draws and bounds; for D < 0 the bounds are exchanged. Bounds are unnamed. `NA` stays `NA`, also when D = 0.
- **MBCO:** the interval follows the status of the indirect-effect limits (`diagnostics$ie`), not that of P_med. Both MBCO routes keep stopping at D = 0.
- **An NIE that is not finite for a draw whose P_med is valid** (overflow): the P_med and `ie_*` results stay as they are, that NIE draw is `NA`, the NIE interval is `NA`, and `nie_estimate` is the formula at the fit
  (or `NA` if that is not finite either). No draw is dropped silently. An estimate or a limit that is not finite after the scaling becomes `NA` in the same way.
- `diagnostics$nie` is a list with `status` and `reason`. The first row that applies counts:

  | `status` | When | `reason` |
  |---|---|---|
  | `"withheld"` | parallel MBCO | "limits for several mediators can be too narrow, GitHub #248" |
  | `"bootstrap_incomplete"` | fewer than 99% valid draws | "fewer than 99% valid draws" |
  | `"nonfinite"` | the rule for a value that is not finite | "the NIE is not finite", for a draw "the NIE of a draw is not finite" |
  | that of `diagnostics$ie` | MBCO, one mediator | `diagnostics$ie$reason`; if that is `NA` and the limits are missing or not verified, "the limits were not verified" |
  | `"none"` | plug-in | `NA` |
  | `"ok"` | a bootstrap interval is given | `NA` |

### Properties

`nie_estimate`, `nie_ci_lower`, `nie_ci_upper` (default `NA_real_`) and `nie_boot_estimates` (default `numeric(0)`) come after `call`, so positional construction does not shift. The validator adds "nie_ci_lower must be <= nie_ci_upper" to its
list of messages. `ie_*` and every other property keep their values.

**Old saved results** lack these properties. All package code reads them through `.nie(x, name)`, which uses `S7::prop_exists()` and returns the default.

### Printing

P_med comes first, unchanged. The second block becomes:

```text
Natural Indirect Effect (risk difference):
Estimate: 0.0835
95% CI: [ 0.021 ,  0.151 ]

Product of Coefficients (fitted scales):
Estimate: 0.43
95% CI: [ 0.1 ,  0.79 ]
```

- The unit is "risk difference" for a binary outcome and "outcome scale" for a Gaussian outcome. With `X:M` the title is
  "Natural Indirect Effect (outcome scale) at h = 1:" (the held level); the product block, when shown, keeps its 0.7.6 title.
- **The product block is hidden** only when the mediator and the outcome are Gaussian, D = 1, the NIE estimate is finite and the method is not parallel MBCO. This is a rule on the model, not a comparison of numbers.
- Where the interval is `NA` for a reason, one line replaces it: "95% CI: not reported (<reason>)". The plug-in prints no interval line, as today. A new result whose NIE is `NA` prints
  "Estimate: NA" and the reason.
- **Parallel MBCO**, also for results saved by older versions, adds one line under the interval status: "Note: with several mediators these limits can be too narrow in small samples with strongly correlated mediators (GitHub #248)."
- A result without an NIE (saved by an older version) prints as it did, apart from that line. The saved printouts in `fixtures/results-probmed-0.7.1.rds` and `-0.7.6.rds` are the test.
- Everything else stays: "Inference", "Interval status (P_med / IE)", the double-null note, the residual-correlation lines, bootstrap size, refit notes, valid and failed draws, the contrast, the interpretation, and what `summary()` adds.

## Part B: methods

1. **`as.data.frame(x)`**: two rows, `effect` = `"p_med"` and `"nie"`, with columns `effect`, `estimate`, `ci_lower`, `ci_upper`, `ci_level`, `method`, `n_boot`. The `nie` row is `NA` for old results. Bounds are unnamed; `row.names` and `optional` are accepted and ignored.
2. **`confint(object, parm, level)`**: a matrix with rows `p_med` and `nie` and column names as `stats::confint()` writes them ("2.5 %"), also for one effect. The rows follow
   the order of `parm`.
   - Checked in this order: `parm` (names or whole numbers from 1 to 2, no duplicates, not empty), the plug-in (stops: it has no interval), then `level` (one finite number between 0 and 1).
   - `level` defaults to the stored level. The stored level (within 1e-8) returns the stored bounds, including `NA`.
   - Another level uses the draws of the requested effects, only when there are `n_boot` of them and all are finite; otherwise it stops. MBCO stops and says to rerun `pmed(ci_level = )`. An old result has no NIE draws, so another level with `parm = "nie"` stops there, while `"p_med"` works.
3. **Warnings, in both methods:** for a requested MBCO limit that was not verified, and for every P_med limit of parallel MBCO, whatever its status, because these exports do not show it. `confint()` also warns, with the reason, for a requested NIE
   interval that is withheld. Each call warns once.
4. The dichotomized-outcome helper and `autoplot()` stay in #195.

## Tests

- **Formulas** against an oracle that does not use `R/nie.R`: exact sums for a binary mediator; `stats::integrate()` for a Gaussian one, over the normal variable up to s = 30 and, for steeper slopes, over the outcome's own latent
  variable: logit, `E[pnorm((v - L) / s)]` with L standard logistic on [-40, 40]; probit, `E[pnorm((v - W) / s)]` with W standard normal on [-10, 10]. (The logistic one is wrong by 3.1e-6 for a probit outcome at s = 300.)
  Every `integrate()` call sets `rel.tol = 1e-12` and `subdivisions = 2000`, or splits the range where that fails.
  Slopes s = 0, 0.01, 10, 30, 300, 300 + 1e-8, 301, 1e4 and 1e8; both signs of b; logit, probit and mixed links; `v / s` = 0, 1 and -1 (v = 0, 1 and -1 at s = 0); intercepts and c' not 0; contrasts (0, 1), (1, 0), (0, 2) and (1, 3); covariates in both models.
- **Tolerances:** 1e-8 for the trapezoid rule, 2e-10 per risk above 300, 1e-12 where the value is exact (relative for sums, absolute against an integral). Panel counts 170, 171, 510 and 5100 at s = 10, 10.01, 30 and 300.
- **Wrong versions that must fail:** no correction term, the reversed sign, a correction 10% too small; the grid on [-5, 5]; the product of means; `a * b` and `2 * P_med - 1` for a binary mediator with a Gaussian outcome; the other h; resampled rows; shuffled draws; treatment at x* in the outcome model.
- **Draws:** each indexed draw equals the oracle at that draw's own coefficients and residual SDs, for the three bootstraps. 989 and 990 valid draws of 1000, no valid draw, and one draw where only the NIE is not finite.
- **Estimates and bounds:** `nie_estimate` and both bounds are compared with the method table for every method, on a binary fit where the mean of the draws and the formula at the fit differ by more than 1e-4.
- **Scaling:** D of 1, 2, -1 and 0, with `X:M` at both levels of h; the mixed MBCO statuses in both directions; parallel MBCO with an "ok" indirect-effect status still has `NA` bounds and a reason.
- For the plug-in with a binary outcome, `2 * P_med - 1` at `n_sim = 1e6` agrees within 4 standard errors, `sqrt((P(A != B) - NIE^2) / n_sim)`.
- Old results: read in a fresh session, print as saved (plus the parallel MBCO line), summarize, validate and convert.
- `confint()` and `as.data.frame()`: the rules above, from an installed package, with `stats::confint()` and `base::as.data.frame()`.
- **Nothing else changes:** `scripts/compare-builds.R` against 0.7.6, allowing only `nie_estimate`, `nie_ci_lower`, `nie_ci_upper`, `nie_boot_estimates` and `diagnostics$nie`.

## Documentation

NEWS; `?PmedResult`, `?pmed`; `_pkgdown.yml`; the printed output in the introduction; the cookbook line on `ie_estimate`; the interval and parallel articles (which limits are missing and why). For binary outcomes the printed NIE and `2 * P_med - 1` differ by simulation noise.

## Author decisions

1. The NIE for binary outcomes is computed exactly, not from the simulated P_med (2026-12-22).
2. P_med is printed first; the NIE leads the block below it; no `autoplot()` in 0.8.0 (2026-12-25).
3. No NIE interval for parallel MBCO, and warnings on its old limits in `print()`, `confint()` and `as.data.frame()` (2026-12-26).

## Out of scope

Natural direct and total effects, odds ratios, the NIE for the sensitivity classes, interpolation for speed (only if E6 finds more than 60 s), any change to the MBCO search.

## Boundaries

- Follow `CLAUDE.md`. Always write the failing test first, and break each new branch on purpose.
- Ask first: a new dependency, a changed default, a changed estimate for any call that runs today.
- Never edit medfit or the manuscript repository; never release or submit anything.

## Review record

- Rev 1 and rev 2, two independent reviews, 2026-12-22: the formulas were confirmed; every finding was applied (exact risk difference, original rows, the estimate by method, refusals of `confint()`, old results, the quadrature rule).
- **Rev 5**, after the math review of rev 4 (2026-12-26: not ready; no blocker, 3 major, 14 minor). The formulas, signs, bounds and standard error were confirmed. All findings were checked again with separate code and applied: a valid oracle for
  steep probit slopes, a reason for every missing interval, a test of the estimate and bounds by method, the smaller error and tolerance of the trapezoid rule, the parallel parametric bootstrap, and the wording points.
- **Rev 4** takes in the plan reviews of 2026-12-25 and 2026-12-26: the panel rule and the steep-slope formula; the single place of computation; the rule for a draw that is not finite; `diagnostics$nie`; the exact printout; no parallel MBCO interval; the
  traps in `confint()`; tolerances that catch a 10% error in the correction. Removed: interpolation, `autoplot()`, 0.7.1 as the comparison baseline.
