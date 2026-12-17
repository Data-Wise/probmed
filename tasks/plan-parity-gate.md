# Plan: parity gate for 0.6.1

Source: `docs/ideas/GRILL-probmed-paper-gap-2026-12-16.md` (G2, G3, G5, G6, on the grill branch until pushed), `docs/ideas/probmed-paper-gap.md`, `docs/decisions/ADR-005-numerical-conventions.md` (Proposed). Status: PLAN ONLY, awaiting approval; no code written.

## Goal
A test that proves probmed's single-mediator Gaussian and binary P_med values are accurate against independent references (not only reproducible), plus an informational drift report against the manuscript's seeded values, and that never skips under `scripts/run-tests-no-skip.R`.

## Decision needed before building (new finding)
G3 chose "vendor the Imagery data as a fixture, gate in `tests/testthat/`". Checked 2026-12-16: `memory_exp` is 369 rows x 5 columns, about 7.5 KB as CSV, from RMediation, whose licence is GPL (>= 3) and probmed is MIT. Whether the data may be copied into an MIT package is unresolved. So the plan separates two layers:
- **Layer A (in `tests/testthat/`, never skips):** a generated stand-in with the same structure (n = 369, a binary treatment, a count mediator, a count outcome) built from fixed parameters, so exact truth is known. This is the pass/fail gate.
- **Layer B (script, not a test):** `scripts/parity-manuscript.R` reruns the manuscript's Imagery calls on `RMediation::memory_exp` and prints a drift table against the baselines in the manuscript notes. Informational, needs RMediation installed, fails loudly if missing, never part of `devtools::test()`.
If you prefer the vendored real data after a licence check, Layer A can use it; the tolerances below do not change.

## Tolerances (derived, fixed before comparing; ADR-005 decision 4)
- Plugin vs closed form: the plugin is a Monte Carlo average, SE = sqrt(p(1-p)/n_sim). The gate uses n_sim = 2e6 (SE about 3.3e-4) and asserts |plugin - closed form| <= 4 SE (about 1.3e-3). The closed form uses the OLS sigma convention, stated in the test (OLS 0.679028 and ML 0.679668 differ on the manuscript data).
- MBCO interval vs an independent profile: measured difference between probmed and the independent script on Imagery was 5.2e-6 and 8.1e-6, so the gate asserts <= 1e-4 (more than 10 times the measured error), against a second solver written in the test (different optimizer, same likelihood).
- Parametric bootstrap interval: compare to a high-B independent run of the same design (B = 20000, a different seed); tolerance 4 x the percentile SE from the bootstrap draws (computed in the test, not hard-coded).
- Binary plugin: compare to the exact integral of the two fitted logistic-normal risks, tolerance 4 SE at n_sim = 2e6.
- Outcome-shift pin (G6): the plugin is unchanged to 1e-12 absolute under outcome shifts of 0, 1e6 and 1e12 with the same seed. Behavior at 1e14 and above is NOT asserted (open item in ADR-005).

## Tasks (each: acceptance, verify, at most five files)

**T1. References (S).** Write the closed-form and independent-profile helpers in `tests/testthat/helper-parity.R`. Acceptance: closed form reproduces 0.67902805 on the Imagery fitted constants (hard-coded from `a_path`, `b_path`, `sigma` values in the notes); the independent profile reproduces the Imagery MBCO limits to 1e-4. Verify: `devtools::test(filter="parity")` on helper self-tests. Files: `helper-parity.R`.

**T2. Layer A data (S).** A seeded generator for the stand-in with known true P_med. Acceptance: true value known in closed form; documented parameters. Files: `helper-parity.R`.

**T3. Layer A gate (M).** `tests/testthat/test-parity-gate.R` with the four assertions above plus the shift pin. Acceptance: passes on `dev`; each assertion has a planted defect that fails it (see T4). Files: `test-parity-gate.R`.

**T4. Positive controls (S).** Mutate the code (not the test) and show each assertion fails: change the plugin to use the ML sigma, drop a draw, perturb the MBCO cutoff, center the shift wrongly. Record the commands and the failing counts in the PR body. No new files.

**T5. Layer B script (S).** `scripts/parity-manuscript.R` printing value, baseline, difference and a status per row (reproducible / drift). Acceptance: on `origin/dev` `a7d754b` it reports no drift against the manuscript notes' baselines (already checked by hand on 2026-12-16). Files: `scripts/parity-manuscript.R`.

**T6. No-skip rehearsal and release wiring (M).** Run `NOT_CRAN=true PROBMED_REQUIRE_SITE_TESTS=true Rscript scripts/run-tests-no-skip.R tests/testthat/test-parity-gate.R` on a throwaway release-version branch; confirm it passes with zero skips; add the file to the gate's list only if the gate enumerates files. Files: possibly `scripts/release-gate.R`.

## Order and risk
T1, T2, T3, T4 first (in one PR); T5 second; T6 before the release PR. Known risk (G5): the new test runs on the release path for the first time on `main`; T6 is the mitigation. Runtime: n_sim = 2e6 and B = 20000 may take tens of seconds; measure in T3 and cut n_sim if it exceeds the test-time budget, widening the tolerance by the SE formula, not by hand.

## Out of scope
Interaction models, weights, the `at =` argument (documented instead), penalized binary intervals, centering the Gaussian core, CRAN and manuscript changes.

## Open questions
- Licence for copying `memory_exp` (decides whether Layer A can use real data).
- The test-time budget for the default `devtools::test()` run.
- Whether the informational Layer B script should also run in CI when RMediation is available.
