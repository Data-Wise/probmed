# GRILL: probmed and the Psychological Methods manuscript gaps

Date: 2026-12-16. Target: `docs/ideas/probmed-paper-gap.md` (the version in PR #176). Method: `/craft:grill`, one question at a time, six branches. Ledger written by hand, not through `grill_ledger.py`.

## Decision ledger

| # | Question | Decision | Consequence recorded |
|---|---|---|---|
| G1 | What is the interaction slice validated against, given it cannot reproduce the JOBS II rows (weights, covariates, cohort-block bootstrap)? | Unweighted `X:M` slice (plugin and bootstrap), validated against Monte Carlo truth plus the supplement's formulas. Recommended option. | The package can state it implements the paper's interaction estimand. The JOBS II table stays supplement-only until weights are decided. |
| G2 | What does the parity gate assert? | Both, labeled: a closed-form pass/fail (derived tolerance from the Monte Carlo SE, planted defect) and an informational seeded-baseline drift report. Not the recommended option (closed form alone). | Most information; two artifacts to maintain and a risk they are confused. Seeded values prove reproducibility only (ADR-005 decision 4). |
| G3 | Where does the gate live, given the no-skip release gate and that `RMediation` is not in `Suggests`? | A vendored fixture, gate in `tests/testthat/`. Recommended option. | Never skips. The fixture duplicates RMediation's `memory_exp` and must be checked against it once; use a simulated stand-in with exact truth if licence or size is a problem. |
| G4 | How is the binary profile-versus-marginal difference handled? | Document now, defer an `at =` argument. Recommended option. | Gaussian additive and Gaussian interaction P_med do not depend on covariates, so the gap is real only for binary outcomes. Users wanting a single profile still cannot get one. |
| G5 | Where does the gate sit relative to 0.6.1? | Fold the gate into 0.6.1 scope. Not the recommended option (ship 0.6.1 first). | One release, but a larger release PR and the first run of the new test under the no-skip gate happens on the release path. Known risk. |
| G6 | What does the 0.6.1 gate do about the outcome-shift drift (0.68015 at 1e14, 0.58555 at 1e16)? | Pin the plugin unchanged up to a 1e12 shift; record 1e14 and above as an open item in ADR-005. Recommended option. | A regression at realistic scales is caught. The large-shift breakdown stays known and unfixed; centering the core is a separate reviewed change. |

## Open questions

- The audit of the manuscript's simulation failure reports was requested during this grill and was still running when this ledger was written. Its findings may change G2 and G5 and are not recorded here.
- G3: is `memory_exp` redistributable as a fixture, and how large is it?
- G5: does the no-skip release gate accept a new fixture-based test on its first run on `main`? Rehearse on a release-version branch before the release PR.
- Whether weights belong in a later slice (G1), and what medfit supports. Not checked.
- Which probmed version the manuscript pins once 0.6.1 ships.

## Handoff

Not executed. Next step, if wanted: `/craft:plan` for the gate (G2, G3, G6), then a spec for the interaction slice (G1). Nothing here authorizes a release, a CRAN submission or a manuscript change.
