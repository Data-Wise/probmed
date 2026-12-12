# ADR-002: Add one thin front function, `sensitivity_run()`, that routes to the existing analyses

## Status
Proposed (2026-12-12). Blocked on the statistical-methods delta SPEC-pmed-coupling-methods-2026-12-12.md (Codex finding 3). `which` dropped; two cross-world keys chosen. See [REVIEW](../specs/REVIEW-sensitivity-front-door-2026-12-12.md).

## Date
2026-12-12

## Context
After ADR-001 a user can look up an analysis but must still call a different function with a different signature for each mechanism. The panel had refused a single dispatcher because it can hide which parameter is varied; the catalog now makes that visible. The author chose a thin front function with no renames. Manuscript checks (`pmed.qmd`, `jrssb.qmd`) show one mechanism can have several analyses (a Gaussian correlation scenario and, in JRSS-B, sharp bounds over total-variation radii).

## Decision
Add `sensitivity_run(fit, mechanism, ..., threshold = NULL)`; arguments after `mechanism` are named-only. `mechanism` is required, a set of catalog `relaxes` keys read as an exact, order-independent set (no `front_door` column), and the function calls the existing analysis chosen by `(mechanism set, class of fit)`. The cross-world mechanism has two keys, each backed by its own new analysis (`mediator_coupling`, `outcome_coupling`, specified separately); both keys together run the joint analysis, returning that function's own result with `@call` set to the user's call. It adds no computation and no result class. Ties (two analyses on one key) are an error that asks for `method`, added only when a second analysis exists.

## Alternatives Considered
- **Keep three functions plus the catalog**: no new export, but discovery stays two steps. Rejected by the author.
- **A few functions named by mechanism**: more work; old functions become wrappers or are deprecated. Rejected for V1.
- **A dispatcher with shared arguments** (`grid =`, batch `mechanism`): the front door would translate arguments, so it stops being thin. Rejected for V1.
- **Hidden alias for `cross_world` in code**: invisible to the catalog, can drift. Rejected.
- **Plain-numbers path** (`indirect`, `total`): needs `...` sniffing or more arguments. Rejected; users call `pmed_sensitivity()` directly.

## Consequences
Good:
- One entry point; each result class keeps one contract; the existing functions are untouched.
- A joint analysis (JRSS-B) can get its own key; a later `method` argument is additive if `...` precedes the optional arguments.

Conditions from the review (to be folded into spec revision 3):
- An internal route table keyed by (exact mechanism set, fit class) giving the catalog id and the target's argument name; tested so every runnable row (including delegated) has exactly one route per supported fit class and no (set, class) pair has two. The set is validated and order-independent; empty, duplicate, unknown and mixed sets are errors.
- Names in `...` are checked against the target's formals for the offset routes (today they ignore typos).
- The two new slice analyses get their own method values and catalog ids, added to the frozen-ids file; catalog filter semantics (a row whose `relaxes` contains the key) are documented apart from front-door execution (exact set). No `front_door` column.
- `@call` is described as "records the user's call", not "can be re-run".
- Errors use a classed condition; tests match the class.
- Arguments after `mechanism` are named-only (`...` placed right after `mechanism`).

Decided (2026-12-12): `which` is dropped for V1. A result's header and `sensitivity_info()` come from the catalog row, so a one-coupling run would be mislabeled, and the argument made the front door build inputs. One-coupling analyses use a documented `scenarios` recipe.

Open, needs the author:
- (Resolved 2026-12-12) One word for the mechanism argument: `sensitivity_catalog(mechanism =)` replaces `relaxes =` (unreleased, no alias).

Risks:
- The name is a one-way door (exports are hard to remove).
- The production strip list is a deny list (fail-open); the new file, the catalog file and `sensitivity-probability.R` must be listed on the production branch, with a guard test (separate branch, needs the author's go-ahead).

## Amendment 2026-12-12 (key names)
Mechanism keys are now the assumption in plain words: `mediator_outcome_confounding`, `mediator_cross_world_independence`, `outcome_cross_world_independence`, `additive_indirect_bias`, `positivity`, `model_form`, `misclassification`. Method strings (`residual_correlation`, `gaussian_cross_world`, `mediator_coupling`, `outcome_coupling`) keep naming the parametrization. See grill decision 10.
