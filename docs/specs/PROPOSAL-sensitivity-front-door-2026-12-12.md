# Proposal: one front door for sensitivity analyses (`sensitivity_run()`)

Status: **proposed; on hold for the author's study (2026-12-12).** Nothing from this proposal is built. The catalog it extends is built and merged (PR #82). This file is the consolidated reading copy; details live in the linked documents.
Revision 3 of this proposal (updates the 2026-12-12 morning version): two cross-world keys with their own analyses, key names rewritten as plain assumption words, reviews and ADRs folded in, open items listed.

## 1. In one paragraph
probmed has three sensitivity functions with different signatures. The catalog (built) describes them; this proposal adds one function, `sensitivity_run(fit, mechanism, ..., threshold = NULL)`, that picks the matching existing analysis from the mechanism you name and returns that function's own result. It computes nothing itself. To make the cross-world keys exact, it also adds two small one-coupling analyses inside `pmed_probability_sensitivity()`, specified separately and **needing a statistical review before anything is built**.

## 2. Problem
A user must know which of `pmed_sensitivity()`, `pmed_probability_sensitivity()` and `incr_sensitivity()` fits the assumption they want to probe. Mechanism keys were parameter words (`residual_correlation`) that did not say which assumption is tested, and assumption numbers differ between the two papers (A4 is positivity in `pmed.qmd` and "no exposure-induced M-Y confounding" in the gauge papers).

## 3. The design
**Function:** `sensitivity_run(fit, mechanism, ..., threshold = NULL)`; arguments after `mechanism` are named-only. Name chosen by the author. `fit` required (`PmedResult`, `MediationData`, `GaugePmedResult`, `IncrPmedResult`); no plain `indirect`/`total` numbers.
**`mechanism`:** required, no default, an **exact, order-independent set** of catalog keys. Missing, empty, `NA`, duplicated, unknown or mixed sets are classed errors that print the valid sets for your `fit`.
**Naming rule (decision 10):** the key names the assumption in plain words; the method string names the parametrization.

| `mechanism` | Tests (alias, paper-scoped) | Runs | Status |
|---|---|---|---|
| `"mediator_outcome_confounding"` | no unmeasured confounding of mediator and outcome (A1(ii) and A2 joint form) | `pmed_probability_sensitivity(method = "residual_correlation")` | built |
| `"mediator_cross_world_independence"` | the two what-if mediators independent (A5(i)) | `method = "mediator_coupling"` (outcome coupling held at 0) | **new, specified** |
| `"outcome_cross_world_independence"` | the two what-if outcomes independent (A5(ii)) | `method = "outcome_coupling"` (mediator coupling held at 0) | **new, specified** |
| both cross-world keys together | both couplings (A5) | `method = "gaussian_cross_world"` (joint) | built |
| `"additive_indirect_bias"` (no assumption alias) | a plain additive shift, no confounding model | `pmed_sensitivity()` (gauge) or `incr_sensitivity()` (incremental) | built |
| `positivity`, `model_form`, `misclassification` | positivity (A4); Gaussian/additive form; exposure or mediator misclassified | none yet; medrobust for misclassification | not runnable |

**Result:** exactly the chosen function's own object (same class and slots), so `sensitivity_info()` works. `@call` records the user's call as typed (not guaranteed re-runnable through `lapply`/`do.call`). `threshold` passes through unchanged; its meaning follows the analysis (P_med level 0.5; ratio level, none; incremental 0) and the header names the scale. Typos in `...` error on the offset routes. Ties (two analyses on one set and class) error and ask for `method`, added only when a second analysis exists.
**Catalog side:** `sensitivity_catalog(relaxes =)` becomes `sensitivity_catalog(mechanism =)` (unreleased, no alias); filter semantics are "row contains the key", front-door semantics are "exact set"; two new rows for the slices; keys renamed once (ADR-001 amendment); no `front_door` column.

## 4. Choices made (grill ledger, 10 decisions, plus later calls)
| # | Question | Decision | Status |
|---|---|---|---|
| 1 | Where do front-door keys live? | A `front_door` column | superseded by 9 |
| 2 | Two analyses on one key? | Error asking for `method`, never guess | in force |
| 3 | `which =` argument for one-coupling runs? | Added | superseded by 8 |
| 4 | Plain numbers (`indirect`, `total`)? | No | in force |
| 5 | Function name | `sensitivity_run()` (not `check_sensitivity()`, `how_sensitive()`, `what_if()`, `stress_test()`) | in force |
| 6 | What does `@call` hold? | The user's call | in force (wording softened) |
| 7 | `threshold` with different meanings | Pass through; header names the scale | in force |
| 8 | Keep `which`? | **Dropped** (it would mislabel a one-coupling run and made the front door build inputs) | in force |
| 9 | One or two cross-world keys? | **Two**, each with its own analysis; joint via a vector of both | in force |
| 10 | Key names | Plain assumption words; method keeps the parametrization | in force |
| - | Catalog argument word | `mechanism` | in force |
| - | Argument set | B: `fit`, `mechanism`, `threshold`, `...` (rejected: minimal A, `grid` C, batch D) | in force |

## 5. Alternatives rejected
Keep three functions plus the catalog; a few functions named by mechanism; a dispatcher with `grid =` and a batch `mechanism`; rename `pmed_sensitivity()`; a hidden alias for one `cross_world` key; one `cross_world(s)` key (Fable preferred `cross_world_couplings`); a `which` argument; two arguments (`assumption`, `parametrization`).

## 6. Reviews
| Review | Verdict | Outcome |
|---|---|---|
| Panel (3 Opus + 1 Codex, 3 rounds, 14 facts) for the catalog | converged | ADR-001, built (#82) |
| Architect agent on this proposal | proceed with changes | route table, typo check, named-only arguments, classed errors, drop `which`: folded in |
| Interface-design checklist (Hyrum's law, additive change, boundary validation) | proceed with changes | argument word `mechanism`, classed errors, append columns |
| Codex adversarial (`gpt-6.2-sol`) | needs-attention | exact-set routing; slices need their own contracts, method ids and tests; a statistical-methods delta reviewed first |
| Fable on names | recommended `cross_world_couplings`; key pattern "name the thing that departs" | pattern adopted; the author kept two keys |
Codex could not verify the live diff or the manuscripts (its shell host was unavailable).

## 7. ADRs
- [ADR-001](../decisions/ADR-001-sensitivity-catalog.md): catalog by mechanism, looked up from the result's class; **accepted** (built #82); amended with the key renames.
- [ADR-002](../decisions/ADR-002-sensitivity-front-door.md): the front door; **proposed**, blocked on the coupling-methods spec; amended with the key names.
No ADR convention existed; these set `docs/decisions/`.

## 8. Open items
| # | Item | Needs | Where |
|---|---|---|---|
| 1 | Statistical review of the two slice analyses: method names `mediator_coupling` / `outcome_coupling`, `rho` on [-1, 1] default `seq(-1, 1, by = 0.01)`, ranges, closed-form roots, header and help warning that a slice with no crossing says nothing about the joint analysis | author (and a stats review) | [SPEC-pmed-coupling-methods](SPEC-pmed-coupling-methods-2026-12-12.md) |
| 2 | Production strip list: `scripts/make-cran-core.sh` and `test-core-only.R` (a fail-open deny list) omit `sensitivity-probability.R`, the catalog and the new file; add them and a guard test that classifies every `R/` file | author's go-ahead (different branch) | `.STATUS`, REVIEW finding 9 |
| 3 | Manuscript name fixes: crosswalk alias A1(ii) and A2 joint form (one row per paper per label; `pmed.qmd` has no part labels for A1/A4), reword the confounding description, say which "tipping" is meant, `range_attainable` wording ("within the Gaussian dependence family") | author | issue #84 |
| 4 | Whether `pmed.qmd` should get (i)/(ii) labels for A1 and A4 | author | issue #84 comment |
| 5 | Exact name of the classed error condition (`probmed_sensitivity_error` proposed) | author, minor | spec |
| 6 | Future: a second analysis on a mechanism (the JRSS-B bounds analysis) adds a `method` argument and evidence kind `bounds` | later | spec, ADR-002 |

## 9. Build outline (when approved; test-first)
1. Tests then code for the two slice methods (closed form vs bivariate-normal draws; Codex's example: either slice tops out at 0.841, both couplings at 0.75 gives 0.921, a 0.9 threshold only the joint reaches).
2. Catalog: two new rows, key renames, `relaxes` argument to `mechanism`, frozen ids updated.
3. `sensitivity_run()` with the route table; tests for parity, exact sets (both orders, malformed), typos, ties guard, named-only arguments, `threshold`, `@call`.
4. Docs, NAMESPACE (one export), NEWS; mutation checks; full suite and `rcmdcheck`.
Estimated shape: one PR the size of #79/#82 plus the statistical spec review. Production-branch change separate.

## 10. Risks
- The function name and keys are exports; renaming later needs a deprecation cycle.
- The two slice analyses add statistical surface (new ranges and roots) that needs the review in open item 1.
- A slice result can be misread as robustness to the joint analysis; mitigated by header, `held_values` and the help warning.
- The deny-list production script is fail-open until open item 2 is done.

## 11. Document map
Specs: [front door rev 4](SPEC-sensitivity-front-door-2026-12-12.md), [coupling methods](SPEC-pmed-coupling-methods-2026-12-12.md), [catalog (built)](SPEC-sensitivity-catalog-2026-12-12.md). Records: [grill ledger](GRILL-sensitivity-front-door-2026-12-12.md), [architect and interface review](REVIEW-sensitivity-front-door-2026-12-12.md), [Codex review](../reports/REVIEW-codex-front-door-2026-12-12.md), [manuscript name check](../reports/REPORT-manuscript-name-check-2026-12-12.md), [ADHD functions and taxonomy report](../reports/REPORT-sensitivity-functions-taxonomy-adhd-2026-12-12.md), [panel verdict](../reports/panel-sensitivity-taxonomy-2026-12-12/VERDICT.md). ADRs above.
