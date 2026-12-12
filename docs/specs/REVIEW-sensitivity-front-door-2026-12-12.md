# Review: sensitivity front door proposal (2026-12-12)

Reviewed: [PROPOSAL-sensitivity-front-door-2026-12-12.md](PROPOSAL-sensitivity-front-door-2026-12-12.md) (spec revision 2).
Reviewers: (1) independent architect agent (read-only, `feature-dev:code-architect`); (2) interface-design review by the moderator using the agent-skills `api-and-interface-design` checklist (Hyrum's law, additive change, consistent errors, boundary validation); (3) ADR practice from `documentation-and-adrs` (ADRs: `docs/decisions/ADR-001`, `ADR-002`).
Nothing in the proposal or spec was changed by this review. Decisions needed from the author are marked **AUTHOR**.

**Verdict: proceed with changes.** The thin-wrapper decision stands. One conflict needs an author decision (`which`); the rest are fixes to the spec before building.

## Findings
| # | Finding | Severity | Verified | Recommended change |
|---|---|---|---|---|
| 1 | Routing needs an argument map: the first argument is `fit` (`pmed_probability_sensitivity`) but `object` (`pmed_sensitivity`, `incr_sensitivity`) | should-fix | yes (signatures) | Add one internal `.sens_route()` table: front_door, fit class, catalog id, argument name. Test that it covers every runnable catalog row exactly once |
| 2 | `applies_to` holds estimand generics ("pmed", "ward_residual"), not fit classes; `MediationData` has no generic, so the tie test on `(front_door, applies_to)` cannot see two rows for one class | should-fix | yes (catalog code) | Key the tie test on the route table's fit class, not `applies_to` |
| 3 | `...` is forwarded unchanged, but `pmed_sensitivity()` and `incr_sensitivity()` ignore unknown arguments, so a typo (`thresold = 0`) or a wrong-route argument (`rho = ...`) runs silently | should-fix | yes (run: typo accepted) | For the offset routes, error when a name in `...` is not a formal of the target |
| 4 | **AUTHOR.** `which` conflicts with two spec rules. Result header and `sensitivity_info()` come from the catalog row, so a `which = "mediator"` result still says it relaxes both couplings; `range_attainable` is computed over the full square. The spec requires the header to name varied and held couplings but allows no new slots. `which` is also the only argument that makes the front door build inputs (computation inside), against the boundary "never computation". | blocker for `which` | reasoning verified; a one-value `rho_m` grid in the curve code is unchecked | Either drop `which` for V1 and document a `scenarios` recipe (architect's recommendation), or keep it and store the choice in `@diagnostics` and show it in the header, with a test that `.pps_m2_curve` works on a one-value grid |
| 5 | Two vocabularies: `sensitivity_catalog(relaxes = "cross_world")` returns 0 rows while `sensitivity_run(fit, "cross_world")` works. The frozen-ids test guards six columns, not `front_door`, so the key string (now user API) is unguarded | should-fix | yes (run: 0 rows) | Add `front_door` to `_sens_ids.txt` and the frozen columns; document the key-to-`relaxes` mapping in `?sensitivity_run`; keep `cross_world` out of `.sens_vocab()` |
| 6 | `which = "both"` as a signature default cannot tell "not supplied" from "supplied", so the planned error for `which` on other mechanisms cannot fire | should-fix (if `which` stays) | yes (R semantics) | Default `which = NULL` |
| 7 | "`@call` ... so it can be re-run" is not true when called via `lapply` or `do.call` (the call then holds `X[[i]]` or the object). Overwriting `@call` has precedent (`R/methods-pmed.R:174`) | should-fix (wording) | yes | Say "records the user's call", not "can be re-run" |
| 8 | A later `method` argument could break positional calls | note | n/a | Put `...` right after `mechanism` so every later argument is named-only: `sensitivity_run(fit, mechanism, ..., threshold = NULL, which = NULL)`. Then adding `method` is additive |
| 9 | CRAN core: `scripts/make-cran-core.sh` is a deny list (fail-open). It lists `R/sensitivity.R` and `R/incremental-sensitivity.R` but not `R/sensitivity-probability.R`, `R/sensitivity-catalog.R` or the new file. The catalog references classes that do not exist in core, so it would fail at call time there | should-fix (separate branch) | yes (read from origin/production) | Add the files and the exports to the strip list and `test-core-only.R`; add a guard test that classifies every `R/` file as core or stripped. Needs the author's go-ahead (different branch) |
| 10 | The route test only enumerates `available` ids; `incr_sensitivity` is `delegated` | should-fix (test) | yes | Route test covers `available` and `delegated` |
| 11 | Unchecked claim: wrong fit class for `unmodeled_offset` errors | note | yes (run: `pmed_sensitivity(PmedResult)` stops with "Cannot extract indirect/total components") | Keep a test for it |

### Interface-design review (moderator)
| # | Finding | Severity | Recommended change |
|---|---|---|---|
| I1 | One idea, two words: `sensitivity_catalog(relaxes =)` but `sensitivity_run(mechanism =)`. The catalog is unreleased, so renaming is cheap now and costly later | should-fix | Decide one word before release (suggest `mechanism` in both, keeping `relaxes` as the column name) **AUTHOR** |
| I2 | Hyrum's law: error text, the mechanism menu, header lines and `@call` are observable and will be depended on | note | Use a classed condition (for example `probmed_sensitivity_error`) for the front door's errors; tests match the class, help documents the menu as informational |
| I3 | Adding `front_door` to the returned catalog changes a public data frame | note | Append it as the last column; never reorder |
| I4 | `which` collides in name with `base::which` and is meaningful for one mechanism only | note | If kept, rename to `couplings` (a mechanism-specific argument, documented as such) |
| I5 | First-argument names differ across the three existing functions (`fit`/`object`) | note, pre-existing | The front door uses `fit`; do not rename the existing functions (one-version rule) |
| I6 | Additive change, input/output separation, one version | pass | New function, no wrapper class, existing results returned as is |

## Needed from the author before building
- **AUTHOR #4:** drop `which` for V1 (recommended), or keep it with `@diagnostics` storage and the header.
- **AUTHOR I1:** one word for the mechanism argument in catalog and front door.
- Go-ahead for the production-branch change (finding 9), separately.

## Disposition
Findings 1-3, 5-8, 10 and I2-I3 become changes to spec revision 3 once the author decides #4 and I1. Findings 9 and I5 are recorded, not part of this change. Finding 11 and the interface passes need no change.

## Later review: Codex (2026-12-12)
See [REVIEW-codex-front-door-2026-12-12.md](../reports/REVIEW-codex-front-door-2026-12-12.md): verdict needs-attention, three findings accepted (slice contracts, exact-set routing, distinct method ids). Folded into spec revision 4 and the new coupling-methods spec. Finding 5 above (two vocabularies) and the `front_door` column are superseded: front-door keys are the catalog's own keys.

## Outcome (2026-12-12)
AUTHOR #4 decided: **`which` dropped for V1.** Findings 1-3, 5, 7, 8, 10, 11 and I2-I3 are folded into spec revision 3 (findings 4 and 6 and I4 are moot with `which` gone). I1 decided: the catalog argument becomes `mechanism` (no alias; unreleased). Still open: finding 9 (production strip list, separate branch, needs the author's go-ahead).
