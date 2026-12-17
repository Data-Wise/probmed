# Plan: parity gate for 0.6.1

Source: `docs/ideas/GRILL-probmed-paper-gap-2026-12-16.md` (G2, G3, G5, G6, on the grill branch until pushed), `docs/ideas/probmed-paper-gap.md`, `docs/decisions/ADR-005-numerical-conventions.md` (Proposed). Status: built on `claude/parity-gate` (PR #181); see "As built" at the end for where the build differs from the text below. Revised after `docs/ideas/GRILL-parity-gate-plan-2026-12-16.md` (decisions P1 to P6).

## Goal
A test that proves probmed's single-mediator Gaussian and binary P_med values are accurate against independent references (not only reproducible), plus an informational drift report against the manuscript's seeded values, and that never skips under `scripts/run-tests-no-skip.R`.

## Decision needed before building (new finding)
G3 chose "vendor the Imagery data as a fixture, gate in `tests/testthat/`". Checked 2026-12-16: `memory_exp` is 369 rows x 5 columns, about 7.5 KB as CSV, from RMediation, whose licence is GPL (>= 3) and probmed is MIT. Whether the data may be copied into an MIT package is unresolved. So the plan separates two layers:
- **Layer A (in `tests/testthat/`, never skips):** a generated stand-in (n = 369, a binary treatment, Gaussian mediator and outcome with parameters near the Imagery fit; the real ones are counts) built from fixed parameters, so exact truth is known. As built: Gaussian, not counts (see "As built"). This is the pass/fail gate.
- **Layer B (script, not a test):** `scripts/parity-manuscript.R` reruns the manuscript's Imagery calls on `RMediation::memory_exp` and prints a drift table against the baselines in the manuscript notes. Informational, needs RMediation installed, fails loudly if missing, never part of `devtools::test()`.
If you prefer the vendored real data after a licence check, Layer A can use it; the tolerances below do not change.

## Tolerances (derived, fixed before comparing; ADR-005 decision 4)
- Plugin vs closed form: the plugin is a Monte Carlo average, SE = sqrt(p(1-p)/n_sim). The gate uses n_sim = 2e6 (SE about 3.3e-4) and asserts |plugin - closed form| <= 4 SE (about 1.3e-3). The closed form uses the OLS sigma convention, stated in the test (OLS 0.679028 and ML 0.679668 differ on the manuscript data).
- MBCO interval (P1): on the Imagery data, pinned to the independent script's baseline limits 0.64089143 and 0.71773741 (provenance recorded in the test: the manuscript's `code/mbco_pmed.R`; measured probmed difference 5.2e-6 and 8.1e-6), tolerance 1e-4 (more than 10 times the measured error). A second solver in the test (different optimizer, same likelihood) is a cross-check on the stand-in only. As built, the Imagery pin checks that helper solver (run on the hard-coded Imagery sufficient statistics) against the baseline, not probmed, because the Imagery data are not vendored; probmed's MBCO is compared with the helper on the stand-in.
- Parametric bootstrap interval (P5): draw coefficients from N(theta-hat, Sigma) with `MASS::mvrnorm` in the test, apply the closed form per draw, and compare the percentiles to probmed's interval within 4 SE of the order statistics (computed in the test, not hard-coded). Not a rerun of probmed itself, which would be circular.
- Binary plugin: compare to the exact integral of the two fitted logistic-normal risks, tolerance 4 SE at n_sim = 2e6.
- Outcome-shift pin (G6, P3): the plugin is identical to 1e-12 under outcome shifts of 0 and 1e6 with the same seed (measured identical at n_sim = 2e6, seed 2024); at 1e9 it is within a derived bound, not exact (see "As built"). At 1e12 it differs by 3.75e-6 (about 75 flipped comparisons) and is NOT asserted; 1e14 and above are not asserted either (open items in ADR-005). An earlier draft of this plan said 1e12; that was wrong.

## Tasks (each: acceptance, verify, at most five files)

**T1. References (S).** Write the closed-form and independent-profile helpers in `tests/testthat/helper-parity.R`. Acceptance: closed form reproduces 0.67902805 on the Imagery fitted constants (hard-coded from `a_path`, `b_path`, `sigma` values in the notes); the independent profile reproduces the Imagery MBCO limits to 1e-4. Verify: `devtools::test(filter="parity")` on helper self-tests. Files: `helper-parity.R`.

**T2. Layer A data (S).** A seeded generator for the stand-in with known true P_med. Acceptance: true value known in closed form; documented parameters. Files: `helper-parity.R`.

**T3. Layer A gate (M).** `tests/testthat/test-parity-gate.R` with the four assertions above plus the shift pin. Acceptance: passes on `dev`; each assertion has a planted defect that fails it (see T4). Files: `test-parity-gate.R`.

**T4. Positive controls (S).** Mutate the code (not the test) and show each assertion fails (P6): first the author's four (ML sigma, a dropped draw, a perturbed MBCO cutoff, a wrongly centered shift), then 5 or more mutants proposed blind by a fresh-context reviewer who sees only the gate's claims; report every survivor and add a test for each real one. Record the commands and the failing counts in the PR body. No new files.

**T5. Layer B script and release step (S).** (P2) `scripts/parity-manuscript.R` printing value, baseline, difference and a status per row (reproducible / drift). Acceptance: on `origin/dev` `a7d754b` it reports no drift against the manuscript notes' baselines (already checked by hand on 2026-12-16); `CLAUDE.md` (Release gate section) gains the step "run `scripts/parity-manuscript.R` and report any drift row in the release PR". Files: `scripts/parity-manuscript.R`, `CLAUDE.md`.

**T6. No-skip rehearsal and release wiring (M).** Run `NOT_CRAN=true PROBMED_REQUIRE_SITE_TESTS=true Rscript scripts/run-tests-no-skip.R tests/testthat/test-parity-gate.R` on a throwaway release-version branch; confirm it passes with zero skips; add the file to the gate's list only if the gate enumerates files. Files: possibly `scripts/release-gate.R`.

## Order and risk
T1, T2, T3, T4 first (in one PR); T5 second; T6 before the release PR. Known risk (G5): the new test runs on the release path for the first time on `main`; T6 is the mitigation. Runtime (P4): the heavy assertions (n_sim = 2e6, B = 20000) sit under `skip_on_cran()`; the no-skip release gate sets `NOT_CRAN=true`, so it still runs them. Measure the time in T3 and, if needed, cut n_sim and widen the tolerance by the SE formula, not by hand.

## Out of scope
Interaction models, weights, the `at =` argument (documented instead), penalized binary intervals, centering the Gaussian core, CRAN and manuscript changes.

## Open questions
- Licence for copying `memory_exp` (decides whether Layer A can use real data).
- The wall-clock cost of the heavy tier (measured in T3).
- The binary plugin reference and the stand-in's realism (ties, counts) were not grilled.
- Whether the informational Layer B script should also run in CI when RMediation is available.

## As built (2026-12-17, after the adversarial review of PR #181)

- Layer A is a Gaussian stand-in, not counts, so the Imagery realism question above is still open.
- MBCO: the manuscript-baseline pin runs the independent helper solver on the Imagery sufficient statistics (it does not run probmed); probmed is compared with the helper on the stand-in and on a weak-b design. Tolerance 1e-4 is a ceiling kept for cross-platform headroom, not derived from the reference error (probmed minus helper: 3e-11 to 2.4e-10; reference LR residual at the limits under 2e-11).
- Shift pin: exact (1e-12) at shifts 0 and 1e6 only. At 1e9 the bound is the 1 - 1e-6 Poisson quantile of the number of pairs within 3 spacings of a tie, times 1 / n_sim (2e-6; measured 2.5e-7). Rounding is not monotone across the two potential outcomes, so ties and flips both occur (at 1e13 with 2e7 draws: 228 flips, 3116 ties).
- Known limits of the parametric-bootstrap comparison (measured; expected shift of each limit versus the 4 SE tolerance of 1.5e-3 to 1.6e-3): leaving out the per-draw Monte Carlo noise moves the limits by 1.0e-3 to 1.1e-3 (the interval is about 2e-3 narrower), and using the ML sigma moves them by 5.4e-4 and 7.5e-4. This test cannot detect either change; the sigma convention is pinned in the plugin test, and the Monte Carlo noise term has no other guard. Tightening the tolerance to about 2 SE would detect them but would risk a flaky test, so it was not done.
