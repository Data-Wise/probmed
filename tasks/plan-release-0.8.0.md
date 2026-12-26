# Implementation plan: probmed 0.8.0 and 0.9.0

Status: DRAFT rev 8, 2026-12-25, not approved. Rev 8 works in the Codex review of rev 7 ("not ready"), listed at the end. The author settled the three open questions of rev 6 on 2026-12-25. Changes from rev 5: the author's nine answers of the second grill
(`GRILL-0.7.6-0.8.0-2026-12-25.md`) and the 13 findings of the earlier plan review (Neon, "not ready"), listed at the end.
When approved it replaces the 0.8.0 section of `tasks/plan-spec-builds-2026-12-22.md`.

Source specs: `tasks/SPEC-191-195-nie-and-methods-2026-12-22.md` (0.8.0) and
`tasks/SPEC-190-closed-form-evaluator-2026-12-22.md` (0.9.0). Both need a revision before code (P2, D0).

## Overview

- **0.7.6 comes first** (own spec, `SPEC-0.7.6-2026-12-25.md`): stops for the wrong P_med cases of #247, parallel `mbco` limits
  (#248), and stops on weights or offsets that medfit recorded (PR #245).
- **0.8.0:** the natural indirect effect (NIE) on the response scale (#191); `as.data.frame()` and `confint()`
  (#195).
- **0.9.0:** the opt-in closed form (#190), with exact P_med for binary outcomes.

No default estimate or interval changes in 0.8.0 or 0.9.0. The printout does change in 0.8.0 (E2).

## Decisions

- The NIE ships first; it does not need the closed form.
- The default stays `evaluator = "simulate"`.
- Coverage is simulated **once per release on Hopper**, recorded and published. It is never part of the tests, the harness,
  the local checks or CI. Tests check formulas against exact answers, or against a seeded simulation of one point where no exact answer exists; never coverage.
- `autoplot()` for `PmedResult` and the dichotomized-outcome helper stay in #195, which stays open.
- **The sensitivity plot class is built in medfit** (Data-Wise/medfit#808): data only, `plot()` and `autoplot()`. 0.8.0 does not wait for it.
  0.8.0 adds no plotting dependency. probmed moves its sensitivity plots in the first release after medfit has the class. From then on probmed needs that medfit version, also on CRAN.
- **Review rule:** after two rejected rounds on the same piece, it is simplified to the previous behavior or moved out of the release, and
  the author is told what was dropped.
- `print()` shows P_med first; the NIE and its unit lead the indirect-effect block below it; the product of coefficients appears only where it differs.

## Order

```text
P1 0.7.6 released, dev bumped - P2 revise and review NIE spec
   E1 - E2 - E3 - E4 - E6 - Checkpoint E (review closed) - S1 Hopper - release 0.8.0
              E3 - E5 - E6                  |- F1, G1
   D0 - D1 - D2 - D3 - D4 - Checkpoint D - S2 Hopper - release 0.9.0
```

F1 and G1 can be built while S1 runs.

## Every task

- The test is written first and fails for the stated reason.
- Each new branch is broken on purpose, and a test catches it (code changes; not text-only edits).
- The filtered tests pass, then the full suite with `NOT_CRAN=true`, one process per file.
- The NEWS entry lands with the change; `devtools::document()` if roxygen changed.
- One pull request into `dev` per letter group. Hosted `R CMD check` does not run there, so each group ends with a local
  `rcmdcheck --as-cran`.

## Phase 0: before code

- [ ] **P1. Start from 0.7.6.** 0.7.6 is released, `main` is merged back and `dev` is 0.7.6.9000.
  - **Record what 0.7.6 really shipped:** parts A, B and C each "shipped" or "deferred", with the test that shows it. If part A lacks the `0 + arm` stop or part B is deferred, E4 leaves
    out the parallel MBCO NIE interval and says why.
  - Verify: `git merge-base --is-ancestor v0.7.6 origin/dev`; 0.7.6 is installed in its own library as the baseline, with its version checked.
- [ ] **P1b. One comparison script** for two installed builds (0.7.6 against 0.8.0, later 0.8.0 against 0.9.0): old fields, diagnostic keys, statuses, errors and the final
      random-number state, over the four entry points. Only listed additions may differ; the stored call is compared separately.
- [ ] **P2. Revise SPEC-191-195, then review it.** One independent `probmed-math-review`. Its references to 0.7.1 and to plots go.
  - The revision settles: the printed layout (P_med first, then the NIE at the top of the indirect-effect block); the unit label ("risk difference" or "outcome scale");
    the rule for hiding the product of coefficients (Gaussian mediator and outcome, contrast 1, NIE present; a rule on the model, not a
    comparison of numbers); `h` stays visible for `X:M`; the MBCO status line; old saved objects; no `autoplot()`.
  - **Steep slopes:** the trapezoid rule uses `max(170, ceiling(17 * s))` panels and one more node. Above 300 use the
    expansion `pnorm(mu) - pi^2 / (6 s^2) * mu * dnorm(mu)`, `s = |b * sigma_M|`, `mu = eta / s`. Codex re-derived it:
    the error is at most 1.3e-10 per risk, and the grid's is below 1.3e-7.
  - Which links are supported, and the error for the others. What happens when the NIE of one draw fails but its P_med is valid: the NIE is withheld with a reason, P_med stays.
  - Done when: the four family pairs and the error bounds are re-derived and findings applied. Files: the spec. Size M.

## Phase 1: #191, NIE

- [ ] **E1. The formulas alone,** four family pairs and the trapezoid rule.
  - Accept: each agrees with `stats::integrate()` or the exact value within 1e-6, with |b * sigma_M| of 0, 0.01, 10, 30, 300, 1e4 and
    1e8, logit and probit, a nonzero direct effect with contrasts (0, 1), (1, 0) and one of size 2, and covariates in **both** models
    (the mean of products differs from the product of means by .00165 in the review's example); an unsupported link stops;
    just above 300 with `mu` of 0, 1 and -1, leaving out the correction or reversing its sign fails a test (at 1e4 it would pass); for steep slopes the oracle integrates over the
    logistic variable, because `integrate()` over the normal one returned 0.5 instead of 0.5003989;
    `a*b` and `2 * P_med - 1` fail for a binary mediator with a Gaussian outcome.
  - Verify: `devtools::test(filter = "nie")`.
  - Files: new `R/nie.R`, new `test-nie.R`. Size M. Depends on: P1, P2.
- [ ] **E2. Properties, validator, accessor and printing.**
  - Accept: the four properties come last; results saved by real 0.7.1 and 0.7.6 builds, read in a fresh session, still print, summarize and validate (new checks use `S7::prop_exists()`); lower NIE bound <= upper; `print()` shows P_med first and
    the NIE with its unit at the top of the block below, and shows the product of coefficients only where it differs (SPEC-191-195 is revised).
  - Verify: `devtools::test(filter = "nie|print")`.
  - Files: `R/classes.R`, `R/methods-print.R`, `test-nie.R`, `test-pmed-print.R`, one fixture. Size M.
    Depends on: E1.
- [ ] **E3. Gaussian models, one mediator: plug-in and three bootstraps.**
  - Accept: `ie_*` is unchanged; `nie_*` equals `ie_*` times the contrast for the estimate, the draws and the bounds, also for `X:M` at both held
    levels; bounds are ordered and unnamed for a negative contrast; a contrast of 0 gives 0, not -0, and missing draws stay missing; a withheld interval stays missing.
  - Verify: `devtools::test(filter = "nie|bootstrap|xm")`.
  - Files: `R/compute-core.R`, `R/compute-bootstrap.R`, `R/compute-model-bootstrap.R`, `test-nie.R`. Size M.
    Depends on: E2.
- [ ] **E4. MBCO and parallel mediators.**
  - Accept: the MBCO NIE interval follows the status of the indirect-effect limits, not of P_med, in both directions (one fails, the other
    does not); it uses the exact limits of 0.7.5 and 0.7.6; the parallel NIE is the total
    `ie * D`; a contrast of 0 gives 0 for the other methods, while MBCO keeps
    stopping there.
  - Verify: `devtools::test(filter = "nie|mbco|parallel")`.
  - Files: `R/compute-mbco.R`, `R/compute-parallel.R`, `R/compute-parallel-mbco.R`, `test-nie.R`. Size M.
    Depends on: E3.
- [ ] **E5. Binary models:** the same quantity for every draw, over the original rows.
  - Accept: matches the oracle for each indexed draw, fixed and refitted inputs in separate commits; using the resampled rows fails a test; `2 * P_med - 1` agrees for a binary
    outcome within 4 Monte Carlo standard errors at `n_sim = 1e6`; the point estimate follows each method's own rule (mean of the draws, or plug-in for the model
    bootstrap and incomplete runs).
  - Verify: `devtools::test(filter = "nie|glm|standardize")`.
  - Files: `R/compute-core.R`, `R/compute-bootstrap.R`, `R/compute-model-bootstrap.R`, `test-nie.R`. Size M.
    Depends on: E3.
- [ ] **E6. Speed and documentation.**
  - Accept: 1000 draws at n = 5000 are timed, rows evaluated in blocks (one full table would need about 200 MB). **No interpolation** unless that takes more than 60 s; then a separate
    task with its own error test. NEWS names the four properties, the two methods, the changed printout and old results, and says that for binary outcomes the printed NIE and
    `2 * P_med - 1` differ by simulation noise. The literal output in the introduction, the help pages, the README and the cookbook are swept; both site flavors are looked at.
  - Verify: the timing is recorded in this plan.
  - Files: `R/nie.R`, `test-nie.R`, `NEWS.md`, `vignettes/introduction.qmd`; help and README text. Size M. Depends on: E4, E5.

### Checkpoint E
- [ ] Every property that exists in 0.7.6 is unchanged (script of P1b). Full suite, `rcmdcheck --as-cran`, one math review, pull request.
- [ ] **The review of the interval code is closed.** S1 starts only after that, because 0.7.5 changed code that looked finished several times.

## S1. Coverage run on Hopper, once

- [ ] Simulate coverage of the NIE intervals on the October (T22) binary designs 2 to 5 (`docs/reports/CALIBRATION-2026-10-14.md`),
      N = 50, 250 and 1000, all three bootstraps: 36 cells. Add 12 zero-effect cells: designs 3 and 4 with a = 0,
      N = 250 and 1000. 2,000 datasets per cell. 
  - Add the October Gaussian design (design 1) at N = 50, 250 and 1000 for the three bootstraps and MBCO: 12 cells. In all 60 cells. The NIE is the indirect
    effect times the contrast there, so these cells also describe today's indirect-effect intervals.
  - **The October generator is recovered, not rewritten.** It was removed from `dev` by ADR-003 but is in this repository's history: commit `2bb82f48`, `inst/sim/calibration/`
    (`calib_manifest_t22.dcf` blob `437cfe53`, `calib_design.R` blob `4f88e90f`; the manifest lists sha256 sums). The a = 0 cells are new designs: what stays fixed (outcome prevalence) is
    written down.
  - Three pull-request steps: manifest, pilot, full run with report. Missing or repeated replication numbers and cluster failures are fixed before any summary.
  - **A manifest is fixed before the run:** truth from an oracle that does not use `R/nie.R`; for the design with a covariate, coverage of both
    the value for the observed rows and the population value; `n_boot`, `n_sim`, level, contrast and links; separate seeds for data and method; package versions checked on
    Hopper; the exact zero cells. They have a = 0 and b not 0, and the report says "single null", not "zero effect".
  - A run that stops (separation, no valid draw) counts as a miss over all datasets; among complete intervals it is left out, and the completion rate is given. An interval counts as complete
    only if it is finite, ordered and has a good status **for that effect**. A cell with no complete interval reports 0 overall and no conditional value (October design 2, N = 50). With 2,000
    datasets the standard error is about 0.005: a true coverage of .940 is told apart from .95 about half the time, and the report says so.
  - P_med coverage (simulated) is saved too. For 0.9.0, designs 2, 3 and 5 also give the closed-form P_med coverage by transforming the NIE
    interval, `(1 + NIE) / 2`; it is labeled as implied. Design 4 has a Gaussian outcome, so it cannot be transformed.
  - Accept: a pilot through `sbatch`; the commit, seed and job number recorded; every cell reported with its exact 95% range, poor ones included.
  - Report: `docs/reports/COVERAGE-NIE-<date>.md`, a table in the interval article, one line in `?PmedResult`. The report says that no cell has both
    paths at 0 (#47 is held).
  - Repeat only if the interval code changes afterward, and only when the author asks.
  - Files: a script and SLURM file (kept out of the package build), the report, `vignettes/confidence-intervals.qmd`, `R/classes.R`. Its own pull
    request. Size M. Depends on: Checkpoint E.

## Phase 2: #195, result methods

- [ ] **F1. `as.data.frame()` and `confint()`.**
  - Accept: one row each for P_med and the NIE; the default level returns the stored bounds; another level is recomputed only when the requested effect has draws and
    all are finite, and stops otherwise (MBCO, plug-in, any missing draw, old objects); `level` and `parm` are checked first; a limit that was
    not verified gives a warning. Tested from an installed package with `stats::confint()` and `base::as.data.frame()`.
  - Verify: `devtools::test(filter = "result-methods")`.
  - Files: new `R/methods-result.R`, new `test-result-methods.R`, `_pkgdown.yml`, `NEWS.md`. Size S. Depends on: Checkpoint E.

## Phase 3: manuscript parity, small addition

- [ ] **G1. Add the supplement's 8 classroom estimates** to `scripts/parity-manuscript.R` as drift rows, and correct the note on
      0.67776800 and 0.62684835 (means of the bootstrap draws, not unexplained).
  - The 8 reference values come from the supplement, with source, coding and seed, never from the build under test. The two bootstrap means are no longer compared with plug-in values.
  - Accept: 8 new rows, all SAME on macOS; a changed value shows as DRIFT; drift still never fails the script.
  - Verify: `Rscript scripts/parity-manuscript.R`; `devtools::test(filter = "parity-manuscript")`.
  - Files: `scripts/parity-manuscript.R`, `tests/testthat/test-parity-manuscript.R`, `CLAUDE.md`. Size S. Depends on: P1.

### Checkpoint release 0.8.0
- [ ] The author has seen the S1 results.
- [ ] All release checks, both sites, parity with DRIFT rows, and one review of the whole diff against `main`.
- [ ] The first NEWS section names the four NIE properties and the two methods, checked by hand (the gate does not see properties or methods).
- [ ] S1's build equals the release build for the interval code; otherwise the report is marked as older.
- [ ] The author decides on the release pull request, the merge and the tag.

## 0.9.0: #190, closed form (after 0.8.0)

- [ ] **D0. Revise SPEC-190 and review it, before any code.** It takes in the exact P_med for binary outcomes, `(1 + NIE) / 2` (formerly D5), so
      the dispatch is built once. **The table is the contract:**

  | Model | omitted or `"simulate"` | `"auto"` | `"closed_form"` |
  |---|---|---|---|
  | Gaussian M and Y, also `X:M` | simulate | formula | formula |
  | Binary Y, either M | simulate | `(1 + NIE) / 2` | `(1 + NIE) / 2` |
  | Binary M, Gaussian Y | simulate | simulate | stop before the seed |
  | MBCO and parallel | today's formula (explicit `"simulate"` stops) | today's formula | today's formula |

      The tests of D2 to D4 cover every cell of it: each indexed draw equals the independent value, and the pair simulation is replaced by an error on the formula paths, so a silent fallback fails.
      A missing or invalid residual SD that the **formula** needs stops before `set.seed()`; today's nonparametric runs on extracts without an SD keep working; the nonparametric fallback estimate then has one
      stated rule. The help says which residual variance each method uses: ML for one-mediator MBCO, corrected for parallel.
- [ ] **D1. The formula,** called by nothing yet.
  - Accept: matches an oracle written in the test, additive and `X:M`, reversed and non-unit contrasts, negative slopes;
    without the factor 2 the test fails; unequal residual SDs against a simulation of 4e6; zero variance and missing SDs follow the spec.
  - Verify: `devtools::test(filter = "evaluator")`.
  - Files: `R/compute-core.R`, new `test-evaluator.R`. Size S. Depends on: D0, 0.8.0 released.
- [ ] **D2. The argument and the plug-in.** Until D3 and D4 the three bootstraps stop under `"auto"` and `"closed_form"`.
  - Accept: an omitted argument gives results identical to 0.8.0 apart from the new diagnostics entries; every refusal in the spec is tested, on all four
    methods; an unseeded closed-form plug-in leaves the random-number stream alone.
  - Two commits: the argument with its dispatch, then the plug-in.
  - Verify: `devtools::test(filter = "evaluator|estimand|mbco|parallel")`; comparison with 0.8.0 (script of P1b).
  - Files: `R/methods-pmed.R`, `R/generics.R`, `R/compute-core.R`, `R/compute-parallel.R`, `R/compute-mbco.R`,
    `R/compute-parallel-mbco.R`, `test-evaluator.R`. Size M.
    Depends on: D1.
- [ ] **D3. Parametric and nonparametric bootstraps,** with the fallback point estimate.
  - Accept: same-seed parametric `ie_boot_estimates` match across evaluators; a run below 99% valid draws gets the
    closed-form point estimate without a second `set.seed()`; each draw equals the formula at its own coefficients and residual SDs (this replaces the 7% spread test).
  - Verify: `devtools::test(filter = "evaluator|bootstrap|sem-extracts")`, with a lavaan and an `lm` extract.
  - Files: `R/compute-bootstrap.R`, `R/compute-core.R`, `test-evaluator.R`. Size S. Depends on: D2.
- [ ] **D4. Model bootstrap, `summary()` and documentation.**
  - Accept: the closed-form path uses no common-random-number anchor; its stops leave `.Random.seed` unchanged, tested with a seed; the help
    page and the interval article say which residual variance is used.
  - Verify: `devtools::test(filter = "evaluator|model-bootstrap|print")`.
  - Files: `R/compute-model-bootstrap.R`, `R/compute-core.R`, `R/methods-pmed.R`, `R/methods-print.R`, `vignettes/confidence-intervals.qmd`, `NEWS.md`,
    `test-evaluator.R`. Size M. Depends on: D3.

### Checkpoint D
- [ ] Review of the computation closed before S2 (as before S1).
- [ ] Seeded default results are identical to 0.8.0 apart from the listed diagnostics, for every method, on `lm`, `glm`, `X:M`, lavaan and parallel models.
- [ ] **S2. Coverage run on Hopper, once:** all three bootstraps, closed form against simulation, October design 1 with N = 250 and 1000 (12 cells),
      the same 2,000 datasets for both evaluators, paired differences reported, manifest first. Binary outcomes: the implied coverage from S1, labeled so.
      Recorded and reported like S1.
- [ ] Parity script: 0 accuracy FAIL; every DRIFT row reported. Pull request into `dev`.
- [ ] Documentation as in E6: `evaluator`, its default and refusals, `n_sim`, seeds, which residual variance each method uses. Then the release checklist of 0.8.0 again.

## Risks

| Risk | Impact | Guard |
|---|---|---|
| A default result changes | High | Seeded comparison with the previous release at every checkpoint, SEM extracts included |
| The NIE integration is wrong for steep slopes | High | P2 review; `integrate()` oracle in E1, before anything calls it |
| Some NIE intervals cover poorly | High | S1 runs before release; the results are published and shown to the author first |
| Interval code changes after S1, so the report is stale | Medium | The report names its commit; S1 runs only after Checkpoint E |
| NIE per draw is slow for large n | Medium | Timed in E6; rows evaluated in blocks |

## Not in this plan

#47 (held by the author), #193 (spec only), lavaan `sampling.weights` in #219, the check for correlated mediator residuals with factor covariates
(withdrawn from 0.7.5; medfit's recorded levels and contrasts may make it possible). CRAN, win-builder and the manuscript are not authorized.

## Answers to the open questions (author, 2026-12-25)

1. S1 also covers the Gaussian design: 12 more cells.
2. No cells with both paths 0, because #47 is held; the report says so.
3. P_med stays first in the printout; the NIE leads the indirect-effect block. This replaces "print the NIE first" of the first grill.

## Findings of the earlier review, and where they went

F1 answer 1, and the exact limits of 0.7.5 and 0.7.6. F2 P2 and E1. F3 S1, and answer 2. F4 D0, D5 removed. F5 E3, E4. F6 P2, E2, E6. F7 F1. F8
D0, D4. F9 D2 to D4, S1. F10 E1 to E6, D1. F11 S1. F12 D0. F13 order, P1, E2, E4, D3. Not checked by that review: `R/compute-parallel.R`,
`R/methods-pmed.R`, tests and articles. Rev 7 was reviewed; see the next section.

## Codex review of rev 7, and where it went

Verdict: not ready; 3 blockers, 10 major, 2 minor. The release split, the binary identity, the steep-slope formula and the 60 cells were confirmed.

| Finding | Result |
|---|---|
| B1 P1 can pass although a 0.7.6 safeguard was dropped | P1 records each part; E4 depends on it |
| B2 S1 lacks the October inputs | Found in this repository's history; pinned in S1 |
| B3 D2 to D4 can pass without the requested formula | Contract table in D0, tested draw by draw |
| M1 steep slopes: the test misses the correction term | E1: tests just above 300 and another oracle |
| M2 binary coverage reuse mixes simulated and exact P_med | S1 and S2: implied coverage, labeled; design 4 excluded |
| M3 right formula, wrong row or draw | E1, E3, E5 |
| M4 completion and precision | S1 reporting rules |
| M5 a general SD stop breaks working calls | D0: only for the formula |
| M6 three baselines, two meanings of "identical" | P1b |
| M7 old objects and installed methods | E2, F1 |
| M8 loose tolerances | D3: exact per draw, no 7% test |
| M9 dependencies, release steps of 0.9.0 | Decisions; Checkpoint D |
| M10 stale help and NEWS | E6, Checkpoint D |
| m1 parity rows need an outside source | G1 |
| m2 tasks too large, interpolation speculative | E5, E6, D2, S1 split or cut |

Not taken up: listing every file and line reference of the review here, and one fixed pass rule for S1 (the author decided that coverage is reported, not gated).
Rev 8 itself has not been reviewed.
