# Sensitivity: functions, arguments, labels, taxonomy (ADHD-friendly)
*Updated 2026-12-12 (key names revised: the key is the assumption in plain words; the method string keeps the parametrization). After the grill, architect review, Codex review and the author's decisions. **Built** = in `dev` (PR #82). **Specified** = in a spec, not built. Mechanism words follow `pmed.qmd` and `jrssb.qmd`.*

## TL;DR
- **3 functions run analyses today. 2 functions describe them (built). 1 would run any of them (specified).**
- **Two cross-world keys** (`mediator_cross_world_independence`, `outcome_cross_world_independence`), each with its own one-coupling analysis. **Both keys together = the joint analysis.**
- **Blocked on a statistical review** of the two new one-coupling analyses (`SPEC-pmed-coupling-methods`). Then the front door.
- Nothing from this round is built or committed.

## 1. Functions and settings
| Function | Status | Signature (defaults) |
|---|---|---|
| `pmed_sensitivity()` | exists | `(object = NULL, indirect = NULL, total = NULL, bias_grid = NULL, threshold = NA, evalue = FALSE, se = NA, scale = NA, ...)` |
| `pmed_probability_sensitivity()` | exists | `(fit, method = c("residual_correlation", "gaussian_cross_world"), held_arm = 1L, outcome_order = c("higher","lower"), rho = seq(-0.6, 0.6, by = 0.01), scenarios = NULL, threshold = 0.5, ...)` |
| `incr_sensitivity()` | exists | `(object, threshold = 0, ...)` |
| `sensitivity_catalog()` | built | `(relaxes = NULL, estimand = NULL)`; **will be** `(mechanism = NULL, estimand = NULL)`, no alias |
| `sensitivity_info(x)` | built | `(x)` |
| `sensitivity_run()` | specified | `(fit, mechanism, ..., threshold = NULL)`; arguments after `mechanism` are named-only |
| two new methods of `pmed_probability_sensitivity()` | specified | `method = "mediator_coupling"` / `"outcome_coupling"` (proposed names); `rho` on [-1, 1], default `seq(-1, 1, by = 0.01)` |

Default grids: method 1 `rho` -0.6 to 0.6; joint method default `scenarios` 21 x 21 on [-1, 1]^2. `threshold`: probability analyses 0.5, offset none, incremental 0.

## 2. `sensitivity_run()` rules
- **`fit`** required. Classes: `PmedResult`, `MediationData` (probability), `GaugePmedResult`, `IncrPmedResult` (offset). No plain `indirect`/`total` numbers: use `pmed_sensitivity()` directly.
- **`mechanism`** required, no default. Read as an **exact, order-independent set** of keys. Missing, empty, `NA`, duplicated, unknown or mixed sets are errors, and the error prints the valid sets for your `fit`.
- Returns the chosen function's **own result**; `@call` records your call. Typos in `...` error for the offset routes.
- Dropped: `which`, `grid`, a batch of mechanisms, a `front_door` column.

| `mechanism` | Fit | Runs |
|---|---|---|
| `"mediator_outcome_confounding"` | PmedResult, MediationData | `pmed_probability_sensitivity(method = "residual_correlation")` |
| `"mediator_cross_world_independence"` | same | `method = "mediator_coupling"` (outcome coupling held at 0) |
| `"outcome_cross_world_independence"` | same | `method = "outcome_coupling"` (mediator coupling held at 0) |
| `c("mediator_cross_world_independence", "outcome_cross_world_independence")` | same | `method = "gaussian_cross_world"` (both varied) |
| `"additive_indirect_bias"` | GaugePmedResult | `pmed_sensitivity()` |
| `"additive_indirect_bias"` | IncrPmedResult | `incr_sensitivity()` |

## 3. Mechanism keys and labels
| Key | Plain words | Display alias (paper-scoped) | Runnable |
|---|---|---|---|
| `mediator_outcome_confounding` | no unmeasured confounding of mediator and outcome (method `residual_correlation`, rho between their errors) | today "A2" only; should be A1(ii) and A2 joint form in both papers (A1(i), the treatment part, is never varied): issue #84 | yes (P_med) |
| `mediator_cross_world_independence` | tests: the two what-if mediator values M(1), M(0) are independent (method `mediator_coupling`, rho_m) | A5(i), both papers | specified |
| `outcome_cross_world_independence` | tests: the two what-if outcome errors are independent (method `outcome_coupling`, rho_y) | A5(ii), both papers | specified |
| `additive_indirect_bias` | tests nothing specific: a plain additive shift on the indirect effect, no confounding model | none (the gauge papers call it A4; in `pmed.qmd` A4 is positivity) | yes (ratio, incremental) |
| `positivity` | tests: both treatment arms occur for every covariate pattern | A4 | no analysis yet |
| `model_form` | tests: Gaussian, additive, no interaction | none | no analysis yet |
| `misclassification` | tests: exposure or mediator measured without error | none | medrobust (external) |

Other labels: **estimand** `P_med (Definition 1)`, `indirect/total ratio`, `incremental ratio share`, `NIE and NDE`. **Status** `available`, `delegated`, `none_yet`, `external`. **Print header** `Estimand | Relaxes | Held at evaluation`; a one-coupling result also names the fixed coupling and its value (`held_values`).
Catalog filter vs front door: `sensitivity_catalog(mechanism = k)` returns rows whose `relaxes` **contains** `k` (the joint row shows for either coupling key); `sensitivity_run` uses the **exact set**.
**Naming rule (decided, grill decision 10):** the key names the assumption in plain words; the method string names the parametrization (`residual_correlation`, `gaussian_cross_world`, `mediator_coupling`, `outcome_coupling`, later a total-variation radius).

## 4. Taxonomy: what type of sensitivity?
Four questions place any analysis: **(1) what is varied, (2) on which estimand, (3) with which parameter, (4) what kind of evidence.**

| Mechanism varied | Estimand | Parameter | Evidence | Where |
|---|---|---|---|---|
| hidden M-Y confounding | P_med | `rho` | scenario | probmed, built |
| mediator coupling only | P_med | `rho_m` | scenario | specified |
| outcome coupling only | P_med | `rho_y` | scenario | specified |
| both couplings (A5) | P_med | `rho_m`, `rho_y` | scenario | probmed, built |
| additive offset | ratio share | `b` | scenario | probmed, built |
| additive offset, per tilt | incremental ratio share | `b` | scenario | probmed, built (delegated) |
| positivity, model form | any | none | none yet | not built |
| misclassification | NIE, NDE | `sn0`, `sp0`, `psi_sn`, `psi_sp` | bounds, falsification, power | medrobust |
| joint A1(ii) + A2 + A5, finite supports | P_med | radii `delta`, `r_M`, `r_Y` | bounds | JRSS-B only |
| Sobol, Wasserstein, rg-flow estimands | their own | none | none yet | not built |

| Evidence kind | You get |
|---|---|
| scenario | a value at an assumed setting, and where it crosses a level |
| bounds | a range that must contain the truth |
| falsification | which settings the data rule out |
| power | sample size needed to narrow the range |

Rules: compare tipping points only inside one evidence kind, estimand and parameter scale. A slice with no crossing says nothing about the joint analysis (joint example: mean difference 1, slice max 0.841, both couplings 0.75 gives 0.921).
`range_attainable` in probmed is the range **within the Gaussian dependence family**; JRSS-B's "attainable range" is over all couplings (issue #84).

## 5. Status of the documents
| Document | State |
|---|---|
| Catalog spec, ADR-001 | built (#82), ADR accepted |
| Front-door spec rev 4, proposal, ADR-002 | proposed, blocked on the coupling spec |
| `SPEC-pmed-coupling-methods` | proposed; needs statistical review first |
| Reviews: architect, Codex | done, accepted |
| Manuscript name fixes | issue #84 |
| Production strip list | open; needs your go-ahead |

## 6. Left to decide
1. Review and approve the coupling-methods spec (method names, `rho` grids, ranges).
2. Skipped question: rename `model_form`, `misclassification`, `mediator_outcome_confounding`?
3. Commit these docs and open a PR; then build.
