# Spec Delta: one-coupling slices of the Gaussian dependence family — V1 (revision 1, awaiting review)

Status: proposed; **statistical-methods delta, to be reviewed before the front door is approved** (Codex finding 3, [REVIEW-codex-front-door-2026-12-12.md](../reports/REVIEW-codex-front-door-2026-12-12.md)). Delta on `SPEC-pmed-probability-sensitivity-2026-12-11.md` (built, #76/#79). **No code written.**
Author decision (2026-12-12): keep two cross-world keys, each backed by its own analysis.

## Objective
Give `mediator_cross_world_independence` and `outcome_cross_world_independence` real, exactly labeled analyses. Each varies one coupling of the Gaussian dependence family and holds the other at 0 (its A5 value). The manuscript does this in its Figure S2 ("one cross-world coupling at a time, holding the other at independence", `pmed.qmd`); JRSS-B's table in supplement C.5 treats the two parts of A5 as separately retained or dropped.

## Scope
Two new `method` values of `pmed_probability_sensitivity()`; existing methods, signature defaults and the joint method `gaussian_cross_world` unchanged (additive change). Same result class and slots.

## Definitions (additive Gaussian model; `beta = b * sM`, `mu = a * b * Delta`, `s` outcome residual SD)
| Method (proposed name) | Varies | Held | Variance `v` | `P = Phi(mu / sqrt(v))` |
|---|---|---|---|---|
| `mediator_coupling` | `rho_m` in [-1, 1] | `rho_y = 0` | `2 beta^2 (1 - rho_m) + 2 s^2` | |
| `outcome_coupling` | `rho_y` in [-1, 1] | `rho_m = 0` | `2 beta^2 + 2 s^2 (1 - rho_y)` | |
At `v = 0` the existing tie rule applies (1, 0 or 0.5 by sign of `mu`). Reuse `.pps_m2_p()` / `.pps_m2_v()`.

## Contracts to specify and test (each independently of the joint analysis)
1. **Domain.** The grid argument is `rho` on **[-1, 1]** for these two methods (method 1 keeps (-1, 1)); default `seq(-1, 1, by = 0.01)`. `scenarios` is not accepted with these methods.
2. **Attainable range within the slice** (not the joint range): mediator slice, `mu > 0`: `[Phi(mu / sqrt(2 s^2 + 4 beta^2)), Phi(mu / (sqrt(2) s))]`; outcome slice: `[Phi(mu / sqrt(2 beta^2 + 4 s^2)), Phi(mu / (sqrt(2) |beta|))]`, upper end 1 when `beta = 0` (tie rule); mirrored for `mu < 0`; flat at 0.5 for `mu = 0`. Ends are attained (closed). The slice range is narrower than the joint range.
3. **Threshold solution.** Closed form: with `v* = (mu / z_t)^2`, `rho_m = 1 - (v* - 2 s^2) / (2 beta^2)` (mediator), `rho_y = 1 - (v* - 2 beta^2) / (2 s^2)` (outcome); sign condition `sign(mu) = sign(z_t)` first; keep roots in [-1, 1] (clamp within 1e-12), verify on the z scale; `crosses` is TRUE except a tangent. No root when the level is outside the slice range.
4. **Constant slices.** `beta = 0` (so `mu = 0`) makes either slice flat at 0.5; `a * Delta = 0` likewise. Whole-domain status as in method 2.
5. **Result identity.** Own method values and own catalog ids (`pmed_probability_sensitivity:mediator_coupling`, `:outcome_coupling`), `relaxes` = the one coupling key, `held` = `mediator_outcome_confounding` and the other coupling. The fixed coupling and its value are stored in `@diagnostics$held_values` (for example `list(rho_y = 0)`) and printed in the header and help.
6. **Evaluation draws and reference.** Same A5 evaluation draws and `@reference$closed_form` (independence value) as method 2; at `rho = 0` the slice equals the reference.
7. **Plots.** `plot()` types work (trace shows the one curve; contour is not offered for a one-parameter slice; range shows slice attainable vs evaluated).

## Tests (written first; not only direct-call parity)
- Probability against direct bivariate-normal paired draws (tolerance as in the method-2 tests) and against the closed form.
- Range ends and attainment, including `beta = 0`, `mu = 0`, negative `mu`, the `lower` outcome order (`pnorm(-z)`, never `1 - P`).
- Roots: both signs, tangent, clamped boundary, level outside the range, constant slice.
- **Codex's positive control:** with `2 beta^2 = 2 s^2 = 1`, `mu = 1`, either slice tops out at `Phi(1) = 0.841`, while `rho_m = rho_y = 0.75` (joint analysis) gives `Phi(sqrt(2)) = 0.921`; a threshold of 0.9 is reached by the joint analysis and by neither slice. Mutants: swap the two slices, use the joint range, drop the sign condition.
- Result identity: `sensitivity_info()` and the header name one varied coupling and the held one with its value; joint result unchanged.

## Boundaries
Always: exact labels, closed forms checked against draws, tie rule at `v = 0`. Ask first: new default grids, a `scenarios` path for slices. Never: reuse the joint range or the joint method id for a slice; claim a slice result as robustness to the joint analysis.

## Success criteria
1. Each slice's probability, range and thresholds match independent closed forms and draws.
2. The joint threshold example above fails for both slices and passes for the joint analysis.
3. Existing method tests and the joint method are unchanged and pass.

## Open questions
1. Method names `mediator_coupling` / `outcome_coupling` (proposed; confirm).
2. Whether the help should warn that a slice with no crossing says nothing about the joint analysis (recommended: yes).
