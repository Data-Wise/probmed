# Proposal: one front door for sensitivity analyses (`sensitivity_run()`)

Status: **proposed** (2026-12-12; revised: `which` dropped; two cross-world keys backed by two new one-coupling analyses; joint analysis via a vector of both keys; Codex review accepted, see [REVIEW-codex-front-door-2026-12-12.md](../reports/REVIEW-codex-front-door-2026-12-12.md)). The two new analyses are specified separately in [SPEC-pmed-coupling-methods-2026-12-12.md](SPEC-pmed-coupling-methods-2026-12-12.md) and need review first. Author's choices are marked. Detail: [SPEC-sensitivity-front-door-2026-12-12.md](SPEC-sensitivity-front-door-2026-12-12.md) (revision 2); decisions: [GRILL-sensitivity-front-door-2026-12-12.md](GRILL-sensitivity-front-door-2026-12-12.md); builds on the merged catalog (PR #82) and its panel ([panel records](../reports/panel-sensitivity-taxonomy-2026-12-12/VERDICT.md)). Reviews: [REVIEW-sensitivity-front-door-2026-12-12.md](REVIEW-sensitivity-front-door-2026-12-12.md) (verdict: proceed with changes); ADRs: [ADR-001](../decisions/ADR-001-sensitivity-catalog.md) (accepted), [ADR-002](../decisions/ADR-002-sensitivity-front-door.md) (proposed).

## Problem
probmed has three sensitivity analysis functions with different signatures and result classes (`pmed_sensitivity()`, `pmed_probability_sensitivity()`, `incr_sensitivity()`). A user must know which one matches the mechanism they want to vary. The catalog (#82) lists and describes them but does not run them.

## Proposal
Add one exported function:

```r
sensitivity_run(fit, mechanism, ..., threshold = NULL)
```

- `mechanism` is required (no default): a set of catalog mechanism keys (`mediator_outcome_confounding`, `mediator_cross_world_independence`, `outcome_cross_world_independence`, `additive_indirect_bias`; both cross-world keys together run the joint analysis), read as an exact, order-independent set. A missing or unknown key stops with a table of the mechanisms valid for this `fit`.
- The function picks the existing analysis from `(mechanism, class of fit)` and returns **that function's own result** (same class and slots); `sensitivity_info()` works on it. `@call` records the user's `sensitivity_run(...)` call.
- `threshold` passes through unchanged (its meaning follows the analysis; the header says which). Arguments after `mechanism` are named-only. One-coupling analyses are real analyses with their own method and catalog id (not a front-door argument); a `which` argument was considered and dropped after review.
- Ties (two rows on one key) are an error asking for `method`; that argument arrives only when a second analysis exists.
- No renames, no change to the three existing functions, no new result class, no new computation, no plain-numbers path.

## Why this shape
- One entry point lowers the cost of finding the right analysis; the catalog already shows what each run varies, which was the panel's objection to a dispatcher.
- Returning the underlying result keeps one contract per result class (no wrapper class to maintain).
- Front-door keys are the catalog's own `relaxes` keys (one vocabulary, no extra column); a set of keys can name a joint analysis later (JRSS-B's bounds analysis relaxes A1(ii), joint A2 and A5 together).

## Alternatives considered
| Alternative | Why not (now) |
|---|---|
| Keep today's three functions + catalog | Discovery stays two steps (look up, then call); the author asked for fewer functions |
| A few functions named by mechanism | More work; the old functions become wrappers or are deprecated |
| One dispatcher with many shared arguments (`grid =`, batch `mechanism`) | Translates arguments inside the front door, so it is no longer thin; invites cross-scale comparison the panel refused |
| Rename `pmed_sensitivity()` | Adds a fourth name; the catalog already removes the ambiguity |

## Risks and open points
- Exports are hard to remove: the name `sensitivity_run()` is a one-way door (candidates `check_sensitivity()`, `how_sensitive()`, `what_if()`, `stress_test()` considered).
- `which` was dropped after review (it would mislabel one-coupling runs and made the front door build inputs).
- A second analysis on one mechanism (JRSS-B bounds) will force a `method` argument.
- Production strip script and `test-core-only.R` need the new file and export (separate branch; already a recorded gap).
- Companion manuscript-name fixes are filed separately (issue #84).

## Review requested
Architecture (boundaries, coupling to the catalog, reversibility) and interface design (contract, errors, naming, Hyrum's-law exposure); decisions recorded as ADRs.
