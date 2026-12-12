# Sensitivity analyses: findings and suggestions (ADHD-friendly)
*2026-12-12. Source: 4-seat panel, 3 rounds, 14 checked facts. Full records: `docs/reports/panel-sensitivity-taxonomy-2026-12-12/`.*

## TL;DR (30 seconds)
- **Do this:** describe every sensitivity analysis by 4 things: what it **varies**, what it **holds**, which **estimand**, what **kind of evidence**.
- **Where:** one table in one file (`R/sensitivity-catalog.R`). The result's class looks itself up. Nothing stored on the result.
- **Status:** spec merged (PR #81). **No code yet.** Waiting for your go.

## 3 things I found (all real, all checked)
| # | Finding | Why it matters |
|---|---|---|
| 1 | `pmed_sensitivity()` says its offset is **"A4"**. In the manuscript, A4 = **positivity**. The code's A4 is the gauge paper's number. | A user could report "robust to positivity". All 4 seats' first drafts repeated the error. |
| 2 | The **production** script does not strip `R/sensitivity-probability.R`. | Regenerating `production` would ship the new function into the CRAN core. Noted in `.STATUS`. **Not fixed.** |
| 3 | **mediationverse** calls medrobust "unmeasured confounding". medrobust really bounds effects under **misclassification**. | Same kind of mislabel as #1. Other repo; untouched. |

## The design in one picture
```
result object  --class + @method-->  catalog row  --> [varies | holds | estimand | parameter | evidence]
                                          |
                                          +--> crosswalk: mechanism -> "pmed.qmd A2" (display only)
```
- Keys are **names** (`residual_correlation`, `cross_world_outcome`), never bare numbers.
- Two exports: `sensitivity_catalog()` (find) and `sensitivity_info(x)` (describe one result).
- Rows for the 4 estimands with no sensitivity yet say **none yet**. medrobust = **external** row.

## What we refused (and why)
| Refused | Reason |
|---|---|
| Rename `pmed_sensitivity()` | Table fixes the confusion; a 4th name makes discovery worse |
| `sensitivity(fit, type=)` dispatcher | Hides which parameter you are varying |
| Abstract parent class | Class lookup does the job; parent can't reach the data.frame or medrobust |
| Cross-scale tipping ranking | Ratio-scale and probability-scale tipping points are not comparable |
| Storing label text on results | Saved old results would drift from the code |

## Suggestions (best first)
1. **Approve the spec, then build it test-first** (one PR; about the size of #79). Why first: fixes finding #1 for free.
2. **Fix the production strip gap** before the next `production` regeneration. Needs your go (different branch).
3. **Tell mediationverse the right medrobust wording** (and add probmed). Needs your go (other repo).
4. **Later:** sensitivity analyses for the 4 estimands that have none; maybe an ecosystem-wide catalog in mediationverse.

## Not done / not verified
- No code written. No tests run for this work (docs only).
- Old saved `PmedSensitivity` files + new methods: **untested** (same-code round trip only).
- Vignettes not searched for code expecting `incr_sensitivity()` to be a plain `data.frame`.
- Panel seat files are my condensed copies (Codex verbatim).
