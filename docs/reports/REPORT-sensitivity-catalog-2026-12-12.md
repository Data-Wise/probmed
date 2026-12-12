# Sensitivity catalog: ADHD-friendly report

*Source: `docs/specs/SPEC-sensitivity-catalog-2026-12-12.md`, with the panel verdict `docs/reports/panel-sensitivity-taxonomy-2026-12-12/VERDICT.md`. Compressed form.*

**Status:** spec says "revision 1, awaiting approval, no code written". **Stale:** it was built and merged as PR #82 (that fact is from the PR, not the spec). The spec header also cites facts F1-F13; the facts file now has 14.

## tl;dr

| Metric | Value |
|---|---|
| Analyses available now | 3 (+1 delegated: `incr_sensitivity`) |
| Catalog rows in V1 | 8 (3 available, 1 delegated, 3 none yet, 1 external) |
| New exports | 2 (`sensitivity_catalog`, `sensitivity_info`) |
| Things refused ("Never") | 5 |
| Success criteria | 4 |
| Panel | 4 seats, 3 rounds, 14 checked facts |

## Tier 1: what it is
- **Goal:** tell sensitivity analyses apart by mechanism varied, estimand, parameter and scale, and evidence kind.
- **Scope:** metadata and discovery only. No new computation, no renames, no signature or slot changes.
- **Also fixes:** `pmed_sensitivity()` calls its offset "A4", which is positivity in pmed.qmd.

## Tier 2: the design in 6 lines
1. One central table (`R/sensitivity-catalog.R`); columns: id, fun, method, package, status, estimand, relaxes, held, parameter, domain, null value, outputs, evidence kind.
2. Mechanism vocabulary and a paper-scoped crosswalk (A-numbers are display aliases only).
3. The key comes from the result's class and `@method`; nothing is stored.
4. Two exports: `sensitivity_catalog()` finds, `sensitivity_info(x)` describes (errors if the class was lost).
5. Print headers show `Estimand | Relaxes | Held at evaluation`.
6. Computation fields of an id are frozen; a changed computation gets a new id.

## Tier 3: decisions (Concept / Issue / Solution / Impact)

### D1 Mechanism keys, not assumption numbers
| | |
|---|---|
| **Concept** | Lookup keys are names such as `residual_correlation`; A-numbers appear only as aliases from a crosswalk. |
| **Issue** | Numbers collide across papers: the gauge paper's A4 is "no exposure-induced M-Y confounding", pmed.qmd's A4 is positivity (F3). |
| **Solution** | Crosswalk table: mechanism, paper = "pmed.qmd", label, anchor, revised date. |
| **Impact** | `pmed_sensitivity()` print and help drop the "A4" label; a crosswalk test checks anchors in pmed.qmd (skips if the file is absent). |

### D2 Nothing stored; look up from the class
| | |
|---|---|
| **Concept** | Key = class plus the existing `@method`. |
| **Issue** | A stored id or label can drift; an attribute is lost by `subset()` and `transform()` (F2). |
| **Solution** | `incr_sensitivity()` returns `c("probmed_incr_sensitivity", "data.frame")`. |
| **Impact** | `incr_sensitivity()` stays a data frame (the one existing test expects that, F13); `merge()`, `transform()` and `as.data.frame()` drop the class, so `sensitivity_info()` errors. |

### D3 One central table (author's choice)
| | |
|---|---|
| **Concept** | All rows live in `R/sensitivity-catalog.R`. |
| **Issue** | The panel split 2-2: central file versus rows per source file. |
| **Solution** | The author chose central (2026-12-12). |
| **Impact** | `scripts/make-cran-core.sh` and `test-core-only.R` on `production` must list the new file and the two exports. |

### D4 Frozen computation fields
| | |
|---|---|
| **Concept** | `estimand`, `relaxes`, `held`, `parameter`, `domain`, `null_value` of an id never change. |
| **Issue** | A table edit would silently re-describe an old saved result. |
| **Solution** | A changed computation gets a new `method`/id; `tests/testthat/_sens_ids.txt` guards the frozen columns. |
| **Impact** | Anyone editing a catalog row; wording and the crosswalk may still be corrected. |

## Boundaries
- **Always:** semantic keys, class lookup, errors over guesses, US English.
- **Ask first:** a new export, a rename, any change to `production`.
- **Never:** stored label text; a `sensitivity(type=)` dispatcher; an abstract parent class; a tipping export or cross-scale ranking; a medrobust dependency; `@eval` pages.

## Open items (numbered)
1. Production gap: `make-cran-core.sh` and `test-core-only.R` do not list `R/sensitivity-probability.R` or `pmed_probability_sensitivity` (regeneration would ship them). Recorded in `.STATUS`; needs the author's go-ahead.
2. Open question: does a 0.4.2 `PmedSensitivity` RDS read back and dispatch with the new methods? (Only a same-code round trip was verified.)
3. Open question: does any caller expect `identical(class(incr_sensitivity(...)), "data.frame")`? (None in tests; vignettes not searched.)
4. Ecosystem note: mediationverse labels medrobust "unmeasured confounding"; medrobust is misclassification bounds. Other repo; needs the author's go-ahead.
5. Deferred: rename of `pmed_sensitivity()`; `tipping_*` exports; falsification/power kinds; analyses for the none-yet estimands; a medrobust adapter; joint A2 + A5 analysis.
