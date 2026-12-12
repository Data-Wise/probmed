# Spec: `pmed_probability_sensitivity()` — V1 (revision 4, awaiting approval)

Issue: Data-Wise/probmed#75. Status: **matches the Psych Methods manuscript
(`~/projects/research/pmed/pmed.qmd`, eq. `rho-sens` and `a5-var`, supplement
Appendix C); reviewed by Fable and Codex at revisions 1 and 3, by Fable at
revision 2 (Codex's revision-2 review never reported); no code written.**
Findings and resolutions are in the Review log.

## Objective

Sensitivity analysis and plots for the tie-adjusted probability of mediated
shift `P_med` (Definition 1, `.pmed_core_simple()`), additive Gaussian fits only.
`pmed_sensitivity()` (indirect/total ratio) is untouched. Both methods are
**scenario analyses, not identified estimates**, reproducing the manuscript's
confounding trace (Figure S1) and A5 coupling traces (Figure S2).

`P_med` is defined on the joint law of the two potential outcomes. A5 selects the
independence joint law; Method 2 evaluates the same functional under Gaussian
cross-world couplings, so it is "`P_med` with A5 relaxed", not a different
functional. Method 1 is the two-draw probability **under A5** evaluated at
structural marginals shifted by `rho`. Output columns stay named `p_med`; print,
docs and plot titles state which assumption is relaxed or held.

Estimand (contrast `Delta = x_value - x_ref`):
`P = P(Y(x_h, M(x_value)) ≻ Y(x_h, M(x_ref))) + ½ P(tie)`; `≻` is `>` for
`outcome_order = "higher"`, `<` for `"lower"`. `held_arm = 1L` is `x_value`,
`0L` is `x_ref`; validated and recorded, a no-op for the Gaussian value in V1.

## Eligibility (both methods)

Error before computing unless: lm/glm extract with Gaussian(identity) mediator
and outcome (lavaan and binary: "unsupported in V1"); additive terms (existing
`.check_supported_extract()` guards); mediator-equation covariates are a subset
of the outcome-equation covariates and the outcome equation contains treatment
and mediator; `sM > 0`, `s > 0`, finite. **Weights:** `MediationData` has no
weights field, so a weighted `lm` extracts silently; V1 errors when
`attr(extract@data, "medfit_weights")` is present (medfit sets it in its lm and
lavaan extractors; confirm per extractor in implementation) and otherwise
documents "unweighted fits only" as a user obligation. Assumed, not checkable:
errors independent of treatment and covariates; correctly specified mediator
equation.

## Model and math

Notation: `a, b, sM, s` = fitted (`ahat, bhat`, mediator residual SD, outcome
residual SD `shat`); `beta = b sM`; `mu = a b Delta`; `z_t = qnorm(t)` for
`higher`, `-qnorm(t)` for `lower` (**never form `1 - t`**: `1 - 1e-20` rounds to 1).
Continuous outcome, no ties: `P = Phi(z)` (`higher`) or `1 - Phi(z)` (`lower`).

**Reference.** `P0 = Phi(mu / sqrt(2 (b^2 sM^2 + s^2)))`.

**Method 1 `residual_correlation` (rho) — manuscript eq. `rho-sens`.**
`rho = Cor(e_M, e_Y)` between the structural equations (Imai et al.). OLS
identifies `b = b_s + rho tau / sM`, `s^2 = tau^2 (1 - rho^2)`:
`tau(rho) = s / sqrt(1 - rho^2)`, `b_s(rho) = b - rho tau(rho) / sM`,
`P(rho) = Phi( a Delta b_s / sqrt(2 (b_s^2 sM^2 + tau^2)) )`.
**Evaluation draws are A5 draws: the two worlds are independent and, within a
world, `e_Y` is drawn independent of `e_M`; `rho` changes only the structural
marginals.** This is not a complete joint specification when confounding and
cross-world dependence vary together (stated in `print()` and docs). `rho = 0`
gives `P0`. Domain `(-1, 1)` open (`|rho| = 1` errors).
With `u = rho / sqrt(1 - rho^2)` (bijection onto R), `Q(u) = beta^2 + s^2 -
2 beta s u + 2 s^2 u^2`, `z(u) = a Delta (beta - u s) / (sM sqrt(2 Q(u)))`.
- **Level 0.5** (the default; `z_t` exactly 0): the only root is `b_s = 0`,
  `rho* = beta / sqrt(beta^2 + s^2)`, unique when `a Delta != 0`; coincides with the
  NIE crossing. The general quadratic is **not** used at `z_t = 0`.
- **Level `t != 0.5`:** square `z(u) = z_t`: `A u^2 + B u + C = 0`,
  `A = a^2 D^2 s^2 - 4 z_t^2 sM^2 s^2`, `B = -2 a^2 D^2 beta s + 4 z_t^2 sM^2 beta s`,
  `C = a^2 D^2 beta^2 - 2 z_t^2 sM^2 (beta^2 + s^2)` (`D = Delta`). Rules:
  scale `S = max(|A|, |B|, |C|)`; if `|A| <= 1e-12 S` solve the linear equation
  (none if `|B| <= 1e-12 S`); if the discriminant is below `-1e-12 S^2` there are no
  roots, else clamp it at 0; keep roots with
  `sign(a Delta (beta - u s)) = sign(z_t)`; map `rho = u / sqrt(1 + u^2)`; **every
  candidate is verified** by evaluating `z(rho)` (reject if
  `|z - z_t| > 1e-9 max(1, |z_t|)` or `|rho| = 1`; the z scale is the same check as
  `P` in the Phi metric but stays sharp in the tails). Each reported root carries `crosses` (TRUE when `P - t` changes sign;
  FALSE at tangency). At most two roots; monotonicity in `rho` is **not** assumed.
- **Attainable range** (`beta != 0`, `a Delta != 0`): `z` has one attained
  extremum `E = sign(a Delta beta) |a Delta| sqrt((beta^2 + s^2)/(beta^2 + 2 s^2)) /
  (sqrt(2) sM)` at `u = -s/beta`, and two non-attained limits `±|a Delta| / (2 sM)`
  as `u -> ±inf` (the one with sign opposite to `E` bounds the other side of the
  range). So `P` lies in `Phi` of the half-open interval between `E` and the opposite
  limit, **bounded away from 0 and 1**. `beta = 0`: `z` is odd in `u`, range is
  `(-|a Delta|/(2 sM), |a Delta|/(2 sM))`-limited with 0.5 at `u = 0`: special case.
  `a Delta = 0`: `P = 0.5` for all `rho`, computed directly. `b = 0`,
  `a Delta != 0`: not flat; `rho* = 0`.

**Method 2 `gaussian_cross_world` (rho_m, rho_y) — manuscript eq. `a5-var`.**
Fitted marginals fixed; `corr(e_M, e_M') = rho_m`, `corr(e_Y, e_Y') = rho_y`; all
other error pairs independent:
`v = 2 b^2 sM^2 (1 - rho_m) + 2 s^2 (1 - rho_y)`, `P = Phi(mu / sqrt(v))`.
Domain: closed square `[-1, 1]^2`; `(0, 0)` is `P0`. Degenerate (`v = 0`) iff
`rho_y = 1` and (`rho_m = 1` or `b = 0`): `D = mu`, `P = 1 / 0 / 0.5` by `sign(mu)`
(tie rule), flagged `degenerate`. `P - 0.5` has the sign of `mu`; at `mu = 0`
(`a = 0`, `b = 0` or `Delta = 0`) the whole square is 0.5. Attainable range:
`mu > 0`: `[Phi(mu / (2 sqrt(b^2 sM^2 + s^2))), 1]` (upper end only at degenerate
points); `mu < 0`: the mirror image `[0, Phi(mu / (2 sqrt(b^2 sM^2 + s^2)))]`.
**Level `t`:** requires `sign(mu) = sign(z_t)` and `mu != 0` (else the level set is
empty; at `mu = 0` it is empty for every `t != 0.5` and the whole domain for
`t = 0.5`); then `v = (mu / z_t)^2`, solved for `rho_y` along each grid `rho_m`,
reported only if `rho_y` lies in `[-1, 1]` (**NA otherwise, never clipped**). The
sign condition is applied before squaring: `v = (mu/z_t)^2` alone also solves level
`1 - t`.

`lower` returns `1 - P` and uses `z_t = -qnorm(t)`; endpoint flags follow.
`@crossings` empty with `identically_at_threshold = TRUE` only when `P` equals the
stored threshold everywhere; a flat `P != threshold` is just "no crossing".

## API

```r
pmed_probability_sensitivity(fit, method = c("residual_correlation",
  "gaussian_cross_world"), held_arm = 1L, outcome_order = c("higher", "lower"),
  rho = seq(-0.6, 0.6, by = 0.01), scenarios = NULL, threshold = 0.5, ...)
```

- `rho`: Method 1 only (numeric in `(-1, 1)`); `scenarios`: Method 2 only
  (data frame with numeric `rho_m`, `rho_y` in `[-1, 1]`; default
  `expand.grid(seq(-1, 1, 0.1), seq(-1, 1, 0.1))`). The other method's argument
  errors. `threshold`: one number in `(0, 1)`.
- `fit`: `PmedResult` (uses its `x_ref`, `x_value`, `source_extract`) or
  `medfit::MediationData` (defaults `x_ref = 0`, `x_value = 1`, as `pmed()`).
- Returns S7 `PmedProbabilitySensitivity`: `@scenarios` (`rho` or `rho_m, rho_y`;
  `p_med`; `degenerate`), `@reference` (`closed_form` = `P0`; `fit_estimate` =
  `list(estimate, method)` from a `PmedResult`, **informational only**, not a test
  target), `@threshold`, `@contrast` (`Delta`, `mu`), `@crossings` (`rho`,
  `in_grid`, `crosses`), `@range_attainable`, `@range_evaluated` (each with
  endpoint-inclusion flags), `@diagnostics`, `@method`, `@held_arm`,
  `@outcome_order`, `@call`.
- `print()`; `plot(x, type = c("trace", "contour", "range"))` in **base graphics**
  (`contour` needs a regular grid, else a clear error). Plots draw the stored
  threshold, mark the independence reference, state "sensitivity range, no
  sampling uncertainty", and name the relaxed/held assumption in the title.

## Commands

```
Rscript -e 'devtools::document()'
Rscript -e 'devtools::test(filter = "sensitivity-probability")'
Rscript -e 'devtools::test()'
Rscript -e 'rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "error")'
```

## Project structure

`R/sensitivity-probability.R`; `tests/testthat/test-sensitivity-probability.R`;
roxygen to `man/`; NEWS; declare `graphics` in Imports (used today, undeclared;
`grDevices` only if used).

## Code style

Native pipe, snake_case, internals dot-prefixed, `package::fn()`, S7 classes
CamelCase, no `ifelse()` on scalars.

## Testing strategy

1. **Manuscript oracle:** the supplement's `pmed_sensitivity(data, rho)` formula
   (copied into the test by value) agrees with Method 1 to `1e-12`; eq. `a5-var`
   agrees with Method 2 to `1e-12`; the manuscript tipping `rho*` agrees.
2. **Closed-form checks:** stationary-point range; level roots (verified, with
   `crosses`); every dense-grid sign change has a returned root (tangent roots
   with `crosses = FALSE` are checked separately, never against the grid count);
   `rho*` at the default level; `A = 0`, negative discriminant, `t` near 0 and 1
   (`z_t` from `qnorm` directly); `a Delta` of either sign and `Delta != 1`; `b = 0`
   (Method 1 not flat) vs `a Delta = 0` (flat); `lower`; Method 2 degenerate set,
   sign condition, NA off-domain; `|rho| = 1`, `sM`, `s`, weights and ineligible-model
   errors.
3. **Independent structural Monte Carlo (does not reuse the `b_s`/`tau`
   inversion).** *Observational data* are generated with correlated structural
   errors `(e_M, e_Y)`. *Evaluation draws* use A5: `M(x_value)`, `M(x_ref)` drawn
   independently from the structural mediator marginal; `Y` drawn from
   `N(c x + b_s M, tau^2)` with an independent error per world. Simulating
   within-world correlation in the evaluation draws would target the revision-2
   formula and must fail. `n_draw = 4e6`, fixed seed (MC SE <= 0.00025);
   (i) formula at the true `(b_s, tau)` vs the direct draw, tolerance 0.001 (an
   algebra check only); (ii) `N = 1e6` data, OLS refit, formula at fitted values vs
   the direct draw from the true structural parameters, tolerance 0.004 (about 11 SD
   of the refit error). Method 2: direct bivariate-normal paired draws, tolerance
   0.001. Control parameters are pinned in the test file.
4. **Positive controls** (the checks must fail on each; parameters pinned so each
   differs from the correct value by at least 0.01): flipped `rho` sign;
   within-world-coupled variant (revision 2); fixed-`b, s` variant; Method 2 with
   `rho_m`/`rho_y` swapped; Method 2 level curve without the sign condition;
   Method 1 level roots without the sign filter (the verification step is
   defensive and not observable by a test: 40,000 random parameter sets found no
   case it changes); `lower` returning `P`
   instead of `1 - P`; `Delta` ignored.
5. `plot()` for each `type`: invisible return; plotted threshold equals
   `@threshold`; evaluated vs attainable ranges checked. `@reference$closed_form`
   agrees with `pmed(fit, method = "plugin", n_sim = 1e6, seed)` within 4 MC SE
   (about 0.002); `fit_estimate` is never a test target.
Target 100% on new code.

## Boundaries

- Always: reuse support guards; validate arguments before computing.
- Ask first: new dependencies, changes to `pmed_sensitivity()` or the core,
  anything in medfit or other repos.
- Never: edit other repos (including the manuscript); change `.STATUS` holds; call
  scenario results identified estimates.

## Success criteria

All oracles and positive controls behave as specified; Method 1 and 2 reproduce
the manuscript's formulas; `R CMD check` clean; no behavior change to existing
exports.

## Out of scope (deferred)

Weighted fits (JOBS II), treatment-by-mediator interactions (manuscript B.5;
`medfit::InteractionMediationData` exists, probmed's guard rejects `X:M`), binary
residual-confounding models, `autoplot()`, sampling-uncertainty bands, the
finite-support bounds and joint total-variation sensitivity of the JRSS-B paper
(linear-programming code lives in the manuscript repo), a dispatcher covering
`PmedSensitivity` / `incr_sensitivity()`.

## Open questions

1. The default `rho` grid reaches only `|rho| = 0.6`; `rho*` may lie outside it.
   Closed-form roots are always reported, so is that acceptable?

## Review log

| Finding | Resolution |
|---|---|
| Rev 1 (Fable, Codex): coupling unstated; Method 2 labeled a different estimand; non-independent oracle; eligibility; edge cases; crossings; reference vs MC | Rev 2 fixes |
| Manuscript check: Method 1 in the paper uses independent (A5) draws | Rev 3 adopted it |
| Rev 2 (Fable): zero-effects line; oracle tolerance; clipped level curve | Rev 3 fixes |
| Rev 3 (Codex blocker): Method 2 level curve false crossings | Sign condition before squaring; test and positive control added |
| Rev 3 (both): MC oracle ambiguous about evaluation draws | Observational vs A5 evaluation draws specified; revision-2 variant must fail |
| Rev 3 (both): default level 0.5, `A = 0`, tangency, `t` near 0/1 | Explicit branching rules, verification, `crosses` flag, `qnorm` used directly |
| Rev 3 (Fable): `fit@estimate` wrong target for most methods | Informational only; closed form tested against `pmed(method = "plugin", n_sim = 1e6)` |
| Rev 3 (Fable): no-weights unenforceable | Check the `medfit_weights` attribute; otherwise documented obligation |
| Rev 3 (Codex): "different estimand" label contradicts Definition 1 and manuscript | Relabeled "P_med with A5 relaxed" (same functional, different joint law); this narrows the user-approved "alternative estimand" label, so confirm |
| Rev 3 minor: header, two limits, positive controls, open question 1, unsupported git-history citation | Fixed |
| Rev 4 | **Not yet re-reviewed** |
