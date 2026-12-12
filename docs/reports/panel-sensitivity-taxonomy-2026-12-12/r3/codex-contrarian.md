## Final design

Keep the existing return types and signatures. Add one `analysis_id` string property to `PmedSensitivity` and `PmedProbabilitySensitivity`, and one `probmed_analysis_id` attribute to the plain `incr_sensitivity()` data frame. Set the ID at each public return path. `sensitivity_info(x)` checks the carrier and, for probability results, the method against the descriptor. Untagged legacy objects and frames whose tag was dropped receive an explicit provenance error. A retained tag describes the originating analysis.

Each source file owns its descriptor rows. Fields are `id`, `function`, `method`, `estimands`, `status`, `package`, `varied`, `relaxed`, `evaluated_under`, `held_fixed`, `parameters` (name, units, domain, null), `model_scope`, `evidence_kind`, and `outputs`. One paper crosswalk stores semantic key, paper, revision date, anchor, and display alias.

| Analysis | Descriptor |
|---|---|
| Ratio offset | Indirect/total, including the gauge share. `b` is in numerator units, null zero. Total stays fixed. No explicit confounding model. |
| Incremental offset | Derivative-scale share by `delta`. `b` is in derivative-numerator units, null zero. Total derivative stays fixed. |
| Residual correlation | Tie-adjusted `P_med`. Vary dimensionless `rho ∈ (−1,1)` as A2’s model-level parameter. Both A5 parts hold at evaluation. |
| Gaussian cross-world | Same `P_med` functional. Vary dimensionless `rho_m` and `rho_y ∈ [−1,1]` for A5(i) and A5(ii), with fitted marginals fixed. |

Both probability rows specify additive Gaussian, unweighted `lm` scope and zero-correlation references. The accessor reports available summaries from the result, including the optional `exp(indirect)` E-value approximation. Distinguish evaluated and attainable ranges. Compare crossings only when estimand, contrast, target, parameter units, domain, and fixed coordinates agree.

Export `sensitivity_catalog(assumption = NULL, estimand = NULL)` and `sensitivity_info(x)`. Catalog rows identify existing entry points and mark uncovered estimands `none_yet`.

```r
probmed::sensitivity_catalog(assumption = "residual_correlation", estimand = "pmed")
```

Change `R/sensitivity.R`, `R/incremental-sensitivity.R`, `R/sensitivity-probability.R`, and add `R/sensitivity-catalog.R` and `tests/testthat/test-sensitivity-catalog.R`. Update roxygen, regenerate `man/` and `NAMESPACE`, and link the catalog overview from `_pkgdown.yml` and `vignettes/sensitivity-analysis.qmd`. In production, update `scripts/make-cran-core.sh` and `test-core-only.R` to exclude the probability implementation and the new catalog surface. Verify the regenerated core. Test coverage of every sensitivity export and estimand generic, and compare each declared null to its own unperturbed estimand.

## C1–C5

- **C1.** Store the ID only. No parent or data-frame subclass. F2 gives tag retention for ordinary row indexing and loss under `subset()` and `transform()`. Check both outcomes and reject missing provenance.
- **C2.** Collect source-local descriptors explicitly. A missing descriptor must fail coverage even when another method under the same exported function remains registered.
- **C3.** Export catalog plus info. On fixtures, each returned ID must resolve to exactly one implemented catalog row. One query must identify the probability method without a result object.
- **C4.** Freeze scientific meaning per ID. Assign a new ID for changed meaning and retain earlier rows for lookup. A saved fixture must resolve to its original estimand, assumptions, and parameter domain after a revision.
- **C5.** Carry `evidence_kind` now. All four implemented rows are `scenario`. One external medrobust row records exposure or mediator misclassification, NIE/NDE on OR/RR/RD scales, region coordinates `sn0`, `sp0`, `psi_sn`, `psi_sp`, and capabilities `bounds`, `falsification`, and `power`. Check that a bounds query returns the external row alone without medrobust installed.

## Kill-shot ledger

- Hand-kept index can omit an export → one descriptor source and coverage against public entry points.
- Per-path metadata duplicates scientific wording → results store IDs.
- Hand-built objects can omit metadata → accessor rejects missing or incompatible IDs.
- “A4 mediator–outcome bias” can mean positivity → scoped aliases and explicit numerator-offset semantics.
- Promised production exclusion leaks probability sensitivity → explicit strip entries and regenerated-core assertions.
- Logical row indexing drops the tag → corrected F2 voids this claim.
- Other transforms can drop the tag or preserve stale metadata → fail on loss and document that retained tags describe origin only.

## Before building

Prototype the S7 property against an RDS fixture made with the current package. Reopen it and exercise the existing print and plot methods with the prototype loaded. Any regression in ordinary use overturns the declared-property choice.

## Refuse

A superclass, dispatcher, runtime registry, renamed entry points, universal tipping export, cross-scale ranking, joint A2/A5 engine, and medrobust adapter.