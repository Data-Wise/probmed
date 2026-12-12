# Verdict: telling sensitivity analyses apart, now and later (panel 2026-12-12)
Seats: opus-correct, opus-min, opus-substrate (Claude Opus) and codex-contrarian (OpenAI gpt-6.2-sol). Three rounds, 13 facts checked (facts.md). Nothing was built.

## Answer in one paragraph
Describe every sensitivity analysis by what it VARIES (a mechanism), what it HOLDS, which ESTIMAND it targets, which PARAMETER and scale it uses, and what KIND of evidence it gives. Keep that
description in one small table, looked up from the result's class (and `@method`), never stored on the result and never keyed on a bare "A4". Add one discovery export and one accessor.
The four seats converged on this except where listed under "Open decisions".

## The design (what all seats ended at)
1. **Keys are mechanisms, not numbers.** e.g. `residual_correlation`, `cross_world_mediator`, `cross_world_outcome`, `unmodeled_offset`, `positivity`, `measurement`, `parametric`.
   A-numbers appear only as display aliases from a crosswalk (mechanism, paper = "pmed.qmd", label, anchor, revised date). Why: A-numbers collide between papers (F3). Today `pmed_sensitivity()`
   says "A4" (gauge numbering); in pmed.qmd A4 is positivity.
2. **One table row per analysis**, columns: id (`<fun>:<method>`), fun, method, package, status (available | none_yet | external), estimand, relaxes, held, parameter, domain, null_value + what it returns at the null,
   evidence_kind, outputs. `pmed_sensitivity()` is described as an additive numerator offset with the denominator fixed ("no explicit confounding model"), not as relaxing an assumption.
3. **Nothing stored on the result.** Key = class + existing `@method`. `incr_sensitivity()` gains a leading class `probmed_incr_sensitivity` (F11, F13). The accessor errors if the class was lost (merge/transform/as.data.frame).
4. **Exports:** `sensitivity_catalog(estimand, relaxes, ...)` and `sensitivity_info(x)`. Print headers come from the row: "Estimand | Relaxes | Held at evaluation".
5. **Computation fields are frozen per id**; a changed computation gets a new `method`/id; a frozen-id test file guards it. Old saved objects therefore keep their meaning (F12).
6. **Four estimands have `none_yet` rows** (ward_residual, sobol_pmed, wasserstein_pmed, rg_flow_contrast); medrobust gets an `external` row (NIE/NDE, measurement, bounds), no dependency.
7. **`evidence_kind` is a column** (scenario | bounds now; falsification/power reserved). probmed rows are all `scenario`; medrobust is `bounds` (F9, F10). Tipping values are comparable only inside one kind, estimand and scale.
8. **Tests:** coverage (every exported *sensitivity* function and estimand generic has a row); null-value test against each row's own estimand and only where `null_value` is set (F8); crosswalk test that matches pmed.qmd anchors and skips when absent;
   frozen-id test; per-call fixtures for the A2/A5 distinction.
9. **Refused (all seats):** `sensitivity(fit, type=)` dispatcher, abstract parent class, stored labels, runtime registry, renaming `pmed_sensitivity()`, tipping export / cross-scale ranking, joint A2+A5 engine, medrobust dependency, `@eval`-generated pages (F7 unverified).

## Who won what
- Carrier: class lookup beat attribute (F2/F11) and beat a stored id (all four conceded; F12 shows dispatch on a read-back object).
- Mislabel risk: the bare-A-number consensus was wrong (F3); every R1 proposal would have labeled the ratio bias "A4".
- Rename of `pmed_sensitivity()`: dropped by its proposer.
- Table location: SPLIT, see below.

## Bug found regardless of the design (F4)
`scripts/make-cran-core.sh` (on the `production` branch) and `test-core-only.R` do not list `R/sensitivity-probability.R` or `pmed_probability_sensitivity`. Regenerating `production` would ship the new function into the CRAN core.

## Open decisions (asked in the gate)
D1 Table location: one central file `R/sensitivity-catalog.R` (opus-min, opus-correct) vs rows per source file collected by `ls(ns)` (opus-substrate, codex).
D2 Whether to turn this into a spec now.
D3 The production strip bug.

## Ecosystem check: mediationverse parent (added 2026-12-12, F14)
- The parent has a member registry (`mv_registry()`) but no sensitivity vocabulary or discovery function, and it does not mention probmed's sensitivity analyses.
- It describes medrobust as "sensitivity analysis for unmeasured confounding" (package docs, startup message, ecosystem article). medrobust actually bounds effects under differential misclassification. Same class of error as the "A4" label.
- Consequence for the design: keep the catalog inside probmed (the `external` medrobust row already says `measurement`, `bounds`). A cross-package catalog hosted by mediationverse is possible later but needs both
  packages' rows and edits in other repos; it is deferred, and no seat proposed it.
- Needs the author's permission (other repos): correct the medrobust wording in mediationverse; add probmed to its sensitivity pointers.
