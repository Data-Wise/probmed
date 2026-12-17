# GRILL: parity gate plan

Date: 2026-12-16. Target: `tasks/plan-parity-gate.md`. Method: `/craft:grill`, one question at a time, six branches. Ledger written by hand, not through `grill_ledger.py`.

| # | Question | Decision | Consequence recorded |
|---|---|---|---|
| P1 | How is the MBCO reference made independent of probmed's solver? | Pin the Imagery MBCO limits from the independent `code/mbco_pmed.R` baseline (0.64089143, 0.71773741) with their provenance; keep the second solver only as a cross-check on the stand-in. Recommended option. | The oracle is not written by this project's solver. The pinned values come from another repo's record and must be recorded in the test, not re-derived. |
| P2 | What makes Layer B (the manuscript parity script) get run? | A release-checklist step in `CLAUDE.md` (Release gate section); any row marked drift is reported in the release PR. Recommended option. | Visible and cheap, but manual; a hurried release can skip it. |
| P3 | What does the outcome-shift pin assert? | Exact to 1e-12 at shifts 0, 1e6 and 1e9 (measured identical at n_sim = 2e6, seed 2024); record 1e12 as an ADR-005 open item. Recommended option. | Measured 2026-12-16: at 1e12 the plugin differs by 3.75e-6 (about 75 flipped comparisons), so the plan's original 1e-12 pin up to 1e12 was wrong and is corrected. |
| P4 | How are the heavy simulations scheduled? | Under `skip_on_cran()` (n_sim = 2e6, B = 20000). Recommended option. | CRAN check time is untouched; the no-skip release gate runs them because it sets `NOT_CRAN=true`. Plain local `devtools::test()` skips them unless `NOT_CRAN=true`. |
| P5 | What is the parametric-bootstrap interval checked against? | Closed form per draw, written in the test (draw from N(theta-hat, Sigma), percentiles of the closed form). Recommended option. | Independent of probmed's bootstrap code. A high-B rerun of probmed itself would have been circular. |
| P6 | Who chooses the planted defects? | A blind reviewer proposes 5 or more mutants of the P_med paths without seeing the test; the author runs each and reports survivors. Recommended option. | Finds gaps the author's own list hides; may add tests; costs one review pass. |

## Open questions

- Licence for copying `memory_exp` into an MIT package (decides whether Layer A can use real data). Unchanged.
- The binary plugin reference (exact integral of the two fitted logistic-normal risks) was not grilled.
- Whether the stand-in is realistic enough (counts, ties) to catch what the real data would. Not grilled.
- Wall-clock cost of the heavy tier. To be measured in T3.

## Handoff
Amend the plan (done on this branch), get the plan approved, then build T1 to T4 test-first. Nothing here authorizes a release, a CRAN submission or a manuscript change.
