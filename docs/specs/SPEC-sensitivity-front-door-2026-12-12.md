# Spec Delta: one front door for sensitivity analyses — V1 (revision 4, grilled, reviewed by an architect agent and by Codex; awaiting approval)

Status: proposed. Delta on `docs/specs/SPEC-sensitivity-catalog-2026-12-12.md` (built, PR #82). Grilled 2026-12-12 (eight decisions: [GRILL-sensitivity-front-door-2026-12-12.md](GRILL-sensitivity-front-door-2026-12-12.md)); reviewed ([REVIEW-sensitivity-front-door-2026-12-12.md](REVIEW-sensitivity-front-door-2026-12-12.md), ADR-002). Revision 3 dropped `which` and folded in the architect review. **Revision 4 (2026-12-12)** records the author's later decisions and the Codex review ([REVIEW-codex-front-door-2026-12-12.md](../reports/REVIEW-codex-front-door-2026-12-12.md)): two cross-world keys backed by two one-coupling analyses (specified separately in [SPEC-pmed-coupling-methods-2026-12-12.md](SPEC-pmed-coupling-methods-2026-12-12.md), **to be reviewed before this spec is approved**), the joint analysis reached by a vector of both keys, no `front_door` column, catalog argument renamed `mechanism`. **Key names revised 2026-12-12 (grill decision 10): the key is the assumption in plain words; the method string keeps the parametrization.** **No code written.**
Inputs: author's choices (thin front function, no renames, argument set B), Codex adversarial review (cross-world key), manuscript name checks (`docs/reports/REPORT-manuscript-name-check-2026-12-12.md`).

## Objective
One entry point to run any available sensitivity analysis by naming the mechanism to vary. It adds no computation: it picks the existing function from the catalog and returns that function's own result.

## Current behavior
Three exported analysis functions with different signatures and result classes; `sensitivity_catalog()` lists them and `sensitivity_info(x)` describes a result. The panel refused a `sensitivity(type=)` dispatcher because it can hide which parameter is varied; the catalog now shows it, which is why this is a thin wrapper and not a registry.

## New behavior
`sensitivity_run(fit, mechanism, ..., threshold = NULL)`. Arguments after `mechanism` are named-only (`...` comes first), so a later `method` argument is additive. Name chosen by the author (candidates were `check_sensitivity()`, `how_sensitive()`, `what_if()`, `stress_test()`).
1. **`fit` is required.** No plain-numbers path (`indirect`/`total`): users with two numbers call `pmed_sensitivity()` directly; the help says so. Supported classes: `PmedResult`, `medfit::MediationData` (probability analyses), `GaugePmedResult`, `IncrPmedResult` (offset analyses).
2. **`mechanism` is required, no default.** It is a character vector of catalog `relaxes` keys, interpreted as an **exact, order-independent set** (no `front_door` column: front-door keys are the catalog's own keys). Valid sets in V1: `{residual_correlation}`, `{mediator_cross_world_independence}`, `{outcome_cross_world_independence}`, `{mediator_cross_world_independence, outcome_cross_world_independence}` (the joint analysis), `{additive_indirect_bias}`. Empty, `NA`, duplicated, unknown or mixed sets (for example `mediator_outcome_confounding` with a cross-world key) are errors. Missing or invalid `mechanism` stops with a table of the sets valid for this `fit`: key(s), one-line plain-language description (from `.sens_vocab()`), the function and method it would run. It never guesses.
3. **Routing** uses one internal table `.sens_route()` keyed by (exact mechanism set, supported fit class), giving the catalog id and the target's first-argument name (`fit` for `pmed_probability_sensitivity`, `object` for the other two). The fit-class rule is explicit: a fit matches a route by `S7::S7_inherits()` against the listed class, checked in table order. A test checks every `available` and `delegated` catalog row has exactly one route per supported fit class, and that no (set, class) pair has two routes. Catalog filter semantics are separate: `sensitivity_catalog(mechanism = k)` returns every row whose `relaxes` **contains** `k`, so the joint row appears for either coupling key; the front door never uses that rule for execution.
   **Routes in V1:**
   | key | in plain words | fit | runs |
   |---|---|---|---|
   | `mediator_outcome_confounding` | unmeasured mediator-outcome confounding, indexed by the residual correlation | `PmedResult`, `MediationData` | `pmed_probability_sensitivity(method = "residual_correlation")` |
   | `mediator_cross_world_independence` | the two potential mediators are linked; the outcome coupling is held at 0 | same | `pmed_probability_sensitivity(method = "mediator_coupling")` (new, specified in SPEC-pmed-coupling-methods) |
   | `outcome_cross_world_independence` | the two outcome errors are linked; the mediator coupling is held at 0 | same | `pmed_probability_sensitivity(method = "outcome_coupling")` (new) |
   | `c("mediator_cross_world_independence", "outcome_cross_world_independence")` | both couplings varied together (the joint analysis) | same | `pmed_probability_sensitivity(method = "gaussian_cross_world")` |
   | `additive_indirect_bias` | a plain additive shift on the indirect effect (no confounding model) | `GaugePmedResult` | `pmed_sensitivity()` |
   | `additive_indirect_bias` | same | `IncrPmedResult` | `incr_sensitivity()` |
   Not runnable here: `positivity`, `model_form` (no analysis yet), `misclassification` (medrobust). Each gets its own message.
4. **Ties.** Routes are unique per (exact mechanism set, fit class), so a request cannot match both a slice and the joint analysis. If a second analysis ever shares a (set, class) pair, stop with an error that lists the matching analyses and asks for `method =`; that argument is added only then.
5. **One-coupling analyses are real analyses** (`mediator_coupling`, `outcome_coupling`), specified and reviewed separately. A slice result states its fixed coupling and value in the header and in `@diagnostics$held_values`, and the help warns that no crossing in a slice says nothing about the joint analysis. There is no `which` argument and no front-door input building. The `scenarios` argument keeps its joint-analysis meaning.
6. **`threshold`** (default `NULL` = the chosen function's own default) is passed through unchanged. Meaning follows the analysis: a P_med level (default 0.5) for the probability analyses; a ratio level for the offset analyses (`pmed_sensitivity`: none; `incr_sensitivity`: 0). The result header names what it was applied to. The help page lists each default.
7. **`...`** goes to the chosen function. For the offset routes (`pmed_sensitivity`, `incr_sensitivity`, which ignore unknown arguments) every name in `...` must be a formal of the target, otherwise error. `method` in `...` for a mechanism that sets it is an error.
8. **The result is exactly what the chosen function returns** (same class, same slots), so `sensitivity_info()` works. One slot differs: `@call` records the user's own `sensitivity_run(...)` call (as typed; it is not guaranteed re-runnable, for example through `lapply` or `do.call`). The `incr_sensitivity()` data frame has no call slot and is unchanged.
9. No row for the combination: error naming the mechanism, the class of `fit`, and the catalog rows that exist; `none_yet`/`external` rows get their own message. All front-door errors are a classed condition (`probmed_sensitivity_error`); tests match the class, and the menu text is informational.
10. Not changed: names, signatures and results of the three existing functions.

## Files
New: `R/sensitivity-run.R`, `tests/testthat/test-sensitivity-run.R`, `man/sensitivity_run.Rd`, `_pkgdown.yml` entry, NAMESPACE (1 export), NEWS.
Edited: `R/sensitivity-catalog.R` (renames the `relaxes` argument of `sensitivity_catalog()` to `mechanism`; adds the two slice rows; the two ids go into the frozen-ids file; no `front_door` column), `R/sensitivity-probability.R` (the two methods, per the coupling-methods spec), `tests/testthat/test-sensitivity-catalog.R` (column list; front-door coverage), the `?probmed-sensitivity` overview.
Production (`scripts/make-cran-core.sh`, `test-core-only.R`): add the new file and export; needs the author's go-ahead (different branch; existing gap recorded in `.STATUS`).

## Tests (written first)
- Parity per route: the front door's result equals the direct call's (all slots except `call`): `mediator_outcome_confounding`, each slice, the joint vector (both orders), `additive_indirect_bias` for a gauge result and for an incremental result.
- `@call` of a front-door result is the user's `sensitivity_run(...)` call.
- Exact-set routing: `c(a, b)` and `c(b, a)` give the same joint result; empty, `NA`, duplicated, unknown and mixed vectors error; a single coupling key never returns the joint result and the joint pair never returns a slice. Parity alone is not enough: each result's identity (`sensitivity_info()`), varied and held couplings are checked against independent expectations.
- A typo or wrong-route name in `...` for the offset routes errors (`thresold`, `rho`); the same names on the probability routes follow that function's own rules.
- `pmed_sensitivity` route given a `PmedResult` or `MediationData` errors with the existing 'Cannot extract indirect/total' message.
- Missing or unknown `mechanism`: the error lists every valid key for that `fit` with its description. `mediator_cross_world_independence` / `outcome_cross_world_independence` are not front-door keys.
- Unsupported `(mechanism, fit class)`, `none_yet`, `external`: the specified messages. `fit` missing or a plain number: error.
- Coverage: every `available`/`delegated` catalog row has exactly one route per supported fit class in `.sens_route()`; two routes on one (mechanism set, fit class) without a `method` route fail; the fit-class inheritance rule is tested.
- Frozen: the two slice ids are in `_sens_ids.txt`. Catalog filter semantics (contains) versus front-door semantics (exact set) are documented and tested.
- Arguments after `mechanism` are named-only: a positional third argument errors.
- `threshold`: given, equals the direct call with the same `threshold`; omitted, equals the direct call's default; the header names its scale.
- `sensitivity_info()` on a front-door result returns the same row as on the direct result.

## Boundaries
Always: required mechanism, existing functions do the work, errors over guesses. Ask first: any default for `mechanism`, a new result class, a rename or deprecation, any further shared argument (`grid =`, `which =`, a batch `mechanism` vector, `indirect`/`total` were rejected for V1). Never: a second registry, computation inside the front door, guessing from `...`.

## Success criteria
1. Every analysis available today is reachable through the front door and returns an identical result (except `@call`).
2. A bad request errors and says what would work.
3. Adding a catalog row without a route, or two rows on one key without a method route, fails a test.
4. NAMESPACE gains exactly one name; suite and `rcmdcheck` pass with no new NOTE.

## Companion fixes found by the manuscript check (not part of this delta unless approved)
1. Crosswalk: `mediator_outcome_confounding` maps to "A2" only. It should map to **A1(ii)** (the mediator-outcome part of A1; the treatment part A1(i) is never varied) and **A2, joint form**, in both papers. `jrssb.qmd` labels A1(i)/(ii) and A5(i)/(ii) explicitly; `pmed.qmd` writes A1 as two unlabeled conditions (treatment, then within-arm mediator-outcome) and A2 as pairwise vs joint forms (not parts). Needs a row per paper per label, with sub-part labels where the paper has them and a plain description ("A1, second condition") where it does not.
2. Reword the `mediator_outcome_confounding` vocabulary entry to "unmeasured mediator-outcome confounding, indexed by the residual correlation".
3. Say in the help which "tipping" is meant.
4. Docs and print line for `range_attainable`: say "within the Gaussian dependence family" (JRSS-B's "attainable range" is over all couplings, class A).

## Out of scope (deferred)
A unified `grid =` argument; several mechanisms in one call; a plain-numbers path; renaming or deprecating the three existing functions; falsification/power kinds; the JRSS-B bounds analysis (finite supports, total-variation radii; would add a `method`); analyses for the `none_yet` estimands; a medrobust adapter.

## Open questions
0. **Blocked on** [SPEC-pmed-coupling-methods-2026-12-12.md](SPEC-pmed-coupling-methods-2026-12-12.md) (statistical-methods delta for the two slices): it must be reviewed and approved before this dispatcher is approved. Method names `mediator_coupling` / `outcome_coupling` are proposed there.
1. ~~One word for the mechanism argument.~~ **Decided 2026-12-12:** `sensitivity_catalog(mechanism = ...)` replaces `relaxes =` (the catalog is unreleased, so no alias); the `relaxes` column keeps its name. Part of this change: edit `sensitivity_catalog()`, its tests, docs and the overview.
2. Production strip list (a deny list, fail-open) and a guard test that classifies every `R/` file: separate branch, needs the author's go-ahead (review finding 9).
3. Revisit when the first bounds analysis is added: its `method` name and its key.
