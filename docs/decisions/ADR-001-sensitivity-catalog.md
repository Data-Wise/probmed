# ADR-001: Describe sensitivity analyses with a mechanism-keyed catalog looked up from the result's class

## Status
Accepted (built in PR #82, 2026-12-12). No ADR convention existed in this repo; this file sets `docs/decisions/` and the `ADR-NNN-title.md` pattern.

## Date
2026-12-12

## Context
probmed has three sensitivity analyses (`pmed_sensitivity()`, `pmed_probability_sensitivity()`, `incr_sensitivity()`) that vary different things on different estimands. Nothing said which assumption a result varied, and the code labeled the offset "A4", which is positivity in `pmed.qmd` (assumption numbers are paper-scoped and collide). An adversarial panel (3 Claude Opus seats, 1 Codex seat, 3 rounds, 14 checked facts) designed the fix; records in `docs/reports/panel-sensitivity-taxonomy-2026-12-12/`.

## Decision
- One central table `.sens_catalog()` in `R/sensitivity-catalog.R`: id, fun, method, package, status, estimand, applies_to, relaxes, held, parameter, domain, null value and what it returns, outputs, evidence kind, offset-model flag.
- Keys are mechanism names (`residual_correlation`, `cross_world_mediator`, `cross_world_outcome`, `unmodeled_offset`, ...); A-numbers appear only as display aliases from a paper-scoped crosswalk.
- A result's row is looked up from its class and `@method`; nothing is stored on the result. `incr_sensitivity()` gains the class `probmed_incr_sensitivity`.
- Two exports: `sensitivity_catalog()` and `sensitivity_info()`. Computation fields of an id are frozen (guarded by `tests/testthat/_sens_ids.txt`); a changed computation gets a new id.

## Alternatives Considered
- **Abstract S7 parent class with stored labels** (rejected): cannot reach the data-frame result or medrobust; stored labels drift.
- **Attribute on the result** (rejected): lost by `subset()` and `transform()` (verified).
- **Rows per source file collected by name** (rejected by the author): no new file, but a misspelled row name is caught only by a test.
- **Hand-kept help table only** (rejected): a new analysis can ship with no row.
- **`sensitivity(fit, type =)` dispatcher** (rejected by the panel): can hide which parameter is varied. Revisited and accepted as a thin wrapper in ADR-002.
- **Rename `pmed_sensitivity()`** (rejected): adds a fourth name.

## Consequences
- A user can ask which analysis varies a mechanism, and every result states what it relaxes and holds.
- Adding an analysis is one row, one function, one fixture; no signature changes.
- The mislabel found in `pmed_sensitivity()` is fixed; two more manuscript mismatches are tracked in issue #84.
- The production branch strip list does not yet include the catalog file (it would fail there: it references classes absent from core); recorded in `.STATUS`.
- A class lost by `merge()`, `transform()` or `as.data.frame()` makes `sensitivity_info()` error rather than guess.

## Amendment 2026-12-12 (key names)
The catalog is unreleased, so its mechanism keys are renamed once, without an alias: `residual_correlation` -> `mediator_outcome_confounding`, `cross_world_mediator` -> `mediator_cross_world_independence`, `cross_world_outcome` -> `outcome_cross_world_independence`, `unmodeled_offset` -> `additive_indirect_bias`, `parametric` -> `model_form`, `measurement` -> `misclassification`. Method strings are unchanged. Reason: a key that names a parameter does not say which assumption is tested (grill decision 10, ADR-002 amendment). The frozen-ids file and tests change in the build.
