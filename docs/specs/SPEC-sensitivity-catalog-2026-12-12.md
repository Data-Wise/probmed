# Spec: sensitivity catalog — V1 (revision 1, awaiting approval)

Source: adversarial panel, `docs/reports/panel-sensitivity-taxonomy-2026-12-12/` (VERDICT.md, facts.md F1-F13). Status: **spec only; no code written.**
Decisions already made by the author (2026-12-12): table lives in ONE central file; write the spec first; production script gap is recorded in `.STATUS`.

## Objective
Let a user and a maintainer tell sensitivity analyses apart: which mechanism a result varies, what it holds, which estimand, which parameter and scale, and what kind of evidence it gives.
Make a new type cheap to add. Fix a labeling error found while auditing: `pmed_sensitivity()` calls its offset "A4", which is positivity in pmed.qmd (F3).

## Scope (V1)
Metadata and discovery only. No new sensitivity computation, no renames, no change to any exported signature or result slot.

## Design
1. **Central table** `.sens_catalog` in new `R/sensitivity-catalog.R` (literal data frame). Columns: `id` (`<fun>:<method>`), `fun`, `method`, `package`, `status` (`available|delegated|none_yet|external`),
   `estimand`, `relaxes`, `held` (`;`-separated mechanism keys), `parameter`, `domain`, `null_value`, `null_returns`, `outputs` (`tipping;trace;range;evalue`), `evidence_kind` (`scenario|bounds`; `falsification`, `power` reserved), `offset_model` (logical).
2. **Mechanism vocabulary** `.sens_vocab` (mechanism, definition) and **crosswalk** `.sens_crosswalk` (mechanism, paper = "pmed.qmd", label, anchor, revised). Keys: `residual_correlation`, `cross_world_mediator`, `cross_world_outcome`,
   `unmodeled_offset`, `positivity`, `measurement`, `parametric`. A-numbers are display aliases only.
3. **Rows (V1):**
   | id | estimand | relaxes | held | parameter | null returns |
   |---|---|---|---|---|---|
   | `pmed_sensitivity` | indirect/total ratio | `unmodeled_offset` (`offset_model = TRUE`: "no explicit confounding model") | - | `b` (numerator units) | ratio |
   | `pmed_probability_sensitivity:residual_correlation` | P_med (Def. 1) | `residual_correlation` | `cross_world_mediator;cross_world_outcome` | `rho` in (-1,1) | plug-in P_med |
   | `pmed_probability_sensitivity:gaussian_cross_world` | P_med | `cross_world_mediator;cross_world_outcome` | `residual_correlation` | `rho_m`, `rho_y` in [-1,1] | plug-in P_med |
   | `incr_sensitivity` | incremental ratio share | delegated to the `pmed_sensitivity` row | | | |
   | `ward_residual`, `sobol_pmed`, `wasserstein_pmed`, `rg_flow_contrast` | | `none_yet` | | | |
   | `medrobust::bound_ne` | NIE/NDE (OR/RR/RD) | `measurement` | | `sn0, sp0, psi_sn, psi_sp` | `external`, `bounds` |
4. **Key from the result, nothing stored.** Class + existing `@method` (`PmedSensitivity` has no method: key `(class, NA)`). `incr_sensitivity()` returns class `c("probmed_incr_sensitivity", "data.frame")` (F11, F13).
5. **Exports (two):** `sensitivity_catalog(relaxes = NULL, estimand = NULL, ...)` returns the table filtered; `sensitivity_info(x)` returns the one-row description joined to the crosswalk, and **errors** (never guesses)
   when the class was lost (merge, transform, as.data.frame).
6. **Print headers** of `PmedSensitivity` and `PmedProbabilitySensitivity` start with "Estimand | Relaxes | Held at evaluation" from the row. Remove the free-text `diagnostics$assumption` from printing.
7. **Frozen computation fields.** `estimand, relaxes, held, parameter, domain, null_value` of an existing id never change; a changed computation gets a new `method`/id. Wording and the crosswalk may be corrected.
8. **Docs:** static overview Rd `?probmed-sensitivity` (no `@eval`, F7 unverified), `@family`, fix the "A4" wording in `R/sensitivity.R` (lines ~95, 213) to "additive numerator offset"; link from `_pkgdown.yml` and the sensitivity article; NEWS entry.

## Files
New: `R/sensitivity-catalog.R`, `tests/testthat/test-sensitivity-catalog.R`, `tests/testthat/_sens_ids.txt`, `man/probmed-sensitivity.Rd`.
Edited: `R/sensitivity.R`, `R/sensitivity-probability.R`, `R/incremental-sensitivity.R`, `NAMESPACE`, `man/`, `_pkgdown.yml`, `NEWS.md`.
NOT in this PR: `scripts/make-cran-core.sh` and `test-core-only.R` live on the `production` branch (see below).

## Tests
- Coverage: every exported `*sensitivity*` function and every estimand generic has a row (`none_yet` allowed).
- Class lookup: each result class resolves to exactly one `available` row; `sensitivity_info()` errors on `merge`/`transform`/`as.data.frame` output and works after `[`, `subset`, `rbind`, `dplyr::filter`, saveRDS/readRDS.
- Null-value: only for rows with a non-NA `null_value`, compared with that row's own estimand (F8).
- Frozen ids: every id in `_sens_ids.txt` is still in the catalog; frozen columns unchanged.
- Crosswalk: matches each `anchor` and heading in `pmed.qmd`; skips when the file is absent.
- Fixtures: method 1 reports relaxes `residual_correlation` and held both cross-world parts; method 2 the reverse.
- Existing `test-incremental-sensitivity.R` still passes (`expect_s3_class(sens, "data.frame")`).

## Boundaries
Always: semantic keys, class lookup, errors over guesses, US English. Ask first: any new export, any rename, any change to `production`. Never: stored label text, a `sensitivity(type=)` dispatcher, an abstract parent class,
a tipping export or cross-scale ranking, a medrobust dependency, `@eval` pages.

## Success criteria
1. `sensitivity_catalog(relaxes = "cross_world_outcome")` returns exactly the `gaussian_cross_world` row (and no other `available` row).
2. `sensitivity_info(pmed_sensitivity(...))` never mentions A4 or positivity.
3. Adding a type = one catalog row, one class/function, one fixture; no existing signature changes.
4. NAMESPACE gains exactly two names; full suite and `rcmdcheck` pass with no new NOTE.

## Production gap (recorded, not in this PR; F4)
`scripts/make-cran-core.sh` and `test-core-only.R` on `production` do not list `R/sensitivity-probability.R` or `pmed_probability_sensitivity`; regenerating `production` would ship them. After this spec is built, the same lists
also need `R/sensitivity-catalog.R`, `sensitivity_catalog`, `sensitivity_info`. Tracked in `.STATUS`; fix needs the author's go-ahead (different branch).

## Out of scope (deferred)
Rename of `pmed_sensitivity()`; `tipping_*` exports; falsification/power kinds; sensitivity analyses for the four `none_yet` estimands; a medrobust adapter; joint A2 + A5 analysis.

## Ecosystem note (F14)
mediationverse labels medrobust "unmeasured confounding"; medrobust is misclassification bounds. probmed's `external` row uses `measurement`. Fixing the parent's wording is another repo: needs the author's go-ahead, not part of this spec.

## Open questions
1. Does a 0.4.2 `PmedSensitivity` RDS read back and dispatch with the new methods? (F12 covers the same-code round trip only.)
2. Does any caller expect `identical(class(incr_sensitivity(...)), "data.frame")`? (None in tests, F13; vignettes not searched.)
