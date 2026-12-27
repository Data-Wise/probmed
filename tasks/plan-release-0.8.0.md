# Implementation plan: probmed 0.8.0 and 0.9.0

Status: **approved by the author 2026-12-26** (rev 9), with the dropped parallel `mbco` NIE interval and the new warnings. Rev 9 works in the Codex review of rev 8 (0.8.0 "not ready", 0.9.0 "ready with named changes"), listed at the end. The author settled the three open questions of rev 6 on 2026-12-25. Changes from rev 5: the author's nine answers of the second grill
(`GRILL-0.7.6-0.8.0-2026-12-25.md`) and the 13 findings of the earlier plan review (Neon, "not ready"), listed at the end.
It replaces the 0.8.0 section of `tasks/plan-spec-builds-2026-12-22.md`.

Source specs: `tasks/SPEC-191-195-nie-and-methods-2026-12-22.md` (0.8.0) and
`tasks/SPEC-190-closed-form-evaluator-2026-12-22.md` (0.9.0). Both need a revision before code (P2, D0).

## Overview

- **0.7.6 is released** (2026-12-26): stops for the wrong P_med cases of #247 (part A) and for weights or offsets that medfit recorded (part C).
  Part B, new limits for parallel `mbco` (#248), was taken out after two rejected rounds. **Exact indirect-effect limits exist only for one mediator.**
- **0.8.0:** the natural indirect effect (NIE) on the response scale (#191); `as.data.frame()` and `confint()`
  (#195).
- **0.9.0:** the opt-in closed form (#190), with exact P_med for binary outcomes.

No default estimate or interval changes in 0.8.0 or 0.9.0. The printout does change in 0.8.0 (E2, E4).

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
- **By the review rule: no NIE interval for parallel `mbco`** in 0.8.0 or 0.9.0: its search can stop at a local best fit and still report "ok" (#248). The NIE estimate is given,
  the bounds are missing, and the result says why. The old P_med and indirect-effect limits stay as they are.
  Also new: `print()`, `confint()` and `as.data.frame()` say that these old limits can be too narrow (E4, F1).
- `print()` shows P_med first; the NIE and its unit lead the indirect-effect block below it; the product of coefficients appears only where it differs.

## Order

```text
P1 done - P1b comparison script - P2 revise and review NIE spec
   E1 - E2 - E3 - E4 - E5 - E6 - Checkpoint E (review closed) - S1 Hopper - release 0.8.0
   G1 any time after P1            F1 after Checkpoint E, before the release checks
   D0 - D1 - D2 - D3 - D4 - Checkpoint D - S2 Hopper - release 0.9.0
```

E4 and E5 both edit `test-nie.R`, so they run one after the other. F1 can be built while S1 runs.

## Every task

- The test is written first and fails for the stated reason.
- Each new branch is broken on purpose, and a test catches it (code changes; not text-only edits).
- The filtered tests pass, then the full suite with `NOT_CRAN=true`, one process per file.
- The NEWS entry lands with the change; `devtools::document()` if roxygen changed.
- One pull request into `dev` per letter group. Hosted `R CMD check` does not run there, so each group ends with a local
  `rcmdcheck --as-cran`.

## Phase 0: before code

- [x] **P1. Start from 0.7.6.** Released and merged back; `dev` is 0.7.6.9000 (PR #259, 2026-12-26).
  - Shipped: part A (`test-extract-stops.R`, with the `0 + arm` stop) and part C (`test-recorded-fit.R`). Deferred: part B, so E4 leaves out the parallel `mbco` NIE interval.
  - The minimum medfit version does not rise. Hosted checks install medfit 0.21.3, which has no fit record; the tests that need the record run locally on 0.27.0.
- [x] **P1b. One comparison script** for two installed builds (0.7.6 against 0.8.0, later 0.8.0 against 0.9.0), each in its own library and a fresh session
      with the same R and dependencies: old fields, names, missing positions, diagnostic keys, statuses, warnings, errors, the final random-number state and the next draws, over the
      four entry points. Only listed additions may differ; the stored call is compared separately, and stored models by content, not by `identical()`.
  - It also runs the 0.7.6 stops: every input that stopped still stops, and every input that ran still runs.
  - Accept: 0.7.6 against itself passes, and one planted difference is found.
  - Saves result files made by installed 0.7.1 and 0.7.6 builds for E2, with the script that made them.
  - Done 2026-12-26: `scripts/compare-builds.R` (332 calls, about 50 s), `test-compare-builds.R`, `fixtures/make-results.R`. 0.7.6 against itself: no difference, on medfit 0.21.3 and
    0.27.0. Two planted defects found: one extra random draw, and a bound changed by a factor of 1 + 1e-12. Against 0.7.5 it reports 14 calls, all of them stops that 0.7.6 added.
- [x] **P2. Revise SPEC-191-195, then review it.** One independent `probmed-math-review`. Its references to 0.7.1 and to plots go.
  - The revision settles: the printed layout (P_med first, then the NIE at the top of the indirect-effect block); the unit label ("risk difference" or "outcome scale");
    the rule for hiding the product of coefficients (Gaussian mediator and outcome, contrast 1, NIE present; a rule on the model, not a
    comparison of numbers); `h` stays visible for `X:M`; the MBCO status line; old saved objects; no `autoplot()`.
  - **Steep slopes:** the trapezoid rule uses `max(170, ceiling(17 * s))` panels and one more node. Above 300 use the
    expansion `pnorm(mu) - pi^2 / (6 s^2) * mu * dnorm(mu)`, `s = |b * sigma_M|`, `mu = eta / s`. Codex re-derived it:
    the error is at most 1.3e-10 per risk, and the grid's is below 2e-9 (corrected by the review of the spec).
  - **Where the NIE is attached:** once, where `.pmed_compute()` and the parallel dispatcher return their result, after every 0.7.6 stop. A model that stops today never gets an NIE.
  - **Draws:** the NIE of a draw uses that draw's own coefficients and residual SDs and the original rows. If the NIE of a draw fails but its P_med is valid, P_med stays, the NIE interval is
    withheld with a reason, and no draw is dropped silently. The spec says whether the NIE estimate stays.
  - **Scaling (Gaussian):** multiply the stored indirect effect by the contrast; for a negative contrast swap the bounds. A contrast of 0 gives +0, and missing values stay missing.
  - Which links are supported, each equation on its own (also logit with probit), and the error for the others.
  - Every part of today's printout that stays (statuses, notes, draw counts, the contrast) is listed. The spline proposal and the plot part of the old spec are deleted.
  - Done when: the four family pairs and the error bounds are re-derived and findings applied. Files: the spec. Size M.

## Phase 1: #191, NIE

- [x] **E1. The formulas alone,** four family pairs and the trapezoid rule.
  - Accept: each agrees with `stats::integrate()` or the exact value, within 1e-8 for the trapezoid rule, 2e-10 per risk for the expansion and close to machine
    precision (relative) for the exact cases, with |b * sigma_M| of 0, 0.01, 10, 30, 300, 1e4 and
    1e8, logit and probit, a nonzero direct effect with contrasts (0, 1), (1, 0) and one of size 2, and covariates in **both** models
    (the mean of products differs from the product of means by .00165 in the review's example); an unsupported link stops;
    just above 300 with `mu` of 0, 1 and -1, leaving out the correction or reversing its sign fails a test (at 1e4 it would pass), and so does a correction that is
    10% too small (at 1e-6 it would pass); the panel counts are 170, 171, 510 and 5100 at slopes 10, 10.01, 30 and 300; both signs of `b`; for steep slopes the oracle integrates over the
    logistic variable, because `integrate()` over the normal one returned 0.5 instead of 0.5003989;
    `a*b` and `2 * P_med - 1` fail for a binary mediator with a Gaussian outcome.
  - Verify: `devtools::test(filter = "nie")`.
  - Files: new `R/nie.R`, new `test-nie.R`. Size M. Depends on: P1b, P2.
- [x] **E2. Properties, validator, accessor and printing.**
  - Accept: the four properties come last; the files of P1b, read in a fresh session, still print, summarize and validate (new checks use `S7::prop_exists()`); lower NIE bound <= upper; `print()` shows P_med first and
    the NIE with its unit at the top of the block below, and shows the product of coefficients only where it differs (SPEC-191-195 is revised). Until E3 this uses constructed results.
  - Verify: `devtools::test(filter = "nie|print")`.
  - Files: `R/classes.R`, `R/methods-print.R`, `test-nie.R`, `test-pmed-print.R`, the P1b files. Size M.
    Depends on: E1.
- [x] **E3. Gaussian models, one mediator: plug-in and three bootstraps.**
  - Accept: `ie_*` is unchanged; `nie_*` equals `ie_*` times the contrast for the estimate, the draws and the bounds, also for `X:M` at both held
    levels; bounds are ordered and unnamed for a negative contrast; a contrast of 0 gives 0, not -0, and missing draws stay missing; a withheld interval stays missing. The bootstrap files need no
    change: the stored indirect effect is scaled at the common exit.
  - Verify: `devtools::test(filter = "nie|bootstrap|xm")`.
  - Files: `R/nie.R`, `R/compute-core.R`, `test-nie.R`. Size S.
    Depends on: E2.
- [x] **E4. MBCO and parallel mediators.**
  - Accept, one mediator: the MBCO NIE interval is the stored exact interval of the indirect effect, scaled; it follows the status of those limits, not of P_med, in both
    directions (one fails, the other does not).
  - Accept, parallel: the NIE is the total `ie * D`. The bootstraps get an interval. For `mbco` the bounds are **always missing**, also when the old status is "ok", and
    `print()` gives the reason in the words of the spec. If the product of coefficients is hidden there, its old interval is still shown.
  - Accept: `print()` for parallel `mbco` adds one line, that its limits can be too narrow in small samples with strongly correlated mediators.
  - Accept: a contrast of 0 gives 0 for the other methods, while MBCO keeps stopping there.
  - Verify: `devtools::test(filter = "nie|mbco|parallel")`.
  - Files: `R/nie.R`, `R/compute-core.R`, `R/compute-parallel.R`, `R/methods-print.R`, `test-nie.R`. Size M. The MBCO solvers are not edited.
    Depends on: E3.
- [x] **E5. Binary models:** the same quantity for every draw, over the original rows.
  - Accept: matches the oracle for each indexed draw, fixed and refitted inputs in separate commits; using the resampled rows fails a test, and so do shuffled draws; `2 * P_med - 1` agrees for a binary
    outcome within 4 Monte Carlo standard errors at `n_sim = 1e6`, for the plug-in only; 989 and 990 valid draws of 1000, no valid draw, and a draw where only the NIE fails follow the P2 rule; the point estimate follows each method's own rule (mean of the draws, or plug-in for the model
    bootstrap and incomplete runs).
  - Verify: `devtools::test(filter = "nie|glm|standardize")`.
  - Files: `R/compute-core.R`, `R/compute-bootstrap.R`, `R/compute-model-bootstrap.R`, `test-nie.R`. Size M.
    Depends on: E4.
- [x] **E6. Speed and documentation.**
  - Accept: 1000 draws at n = 5000 are timed, rows evaluated in blocks (one full table would need about 200 MB). **No interpolation** unless that takes more than 60 s; then a separate
    task with its own error test. NEWS names the four properties, the changed printout and old results, and says that for binary outcomes the printed NIE and
    `2 * P_med - 1` differ by simulation noise. The literal output in the introduction, the help pages, the README and the cookbook are swept; both site flavors are looked at.
  - Verify: the timing is recorded in this plan. **2026-12-26:** 4.5 s for 1000 draws at n = 5000 with a slope of 0.7, 7.5 s with a slope of 14 (one process, idle machine): no interpolation.
  - Files: `R/nie.R`, `test-nie.R`, `NEWS.md`, `vignettes/introduction.qmd`; help and README text. Size M. Depends on: E5.

### Checkpoint E
- [x] Every property that exists in 0.7.6 is unchanged (script of P1b). Full suite, `rcmdcheck --as-cran`, one math review, pull request (#261, merged as `fdeb1c0e`).
  - Done on `10597468`, 2026-12-26: 332 calls against 0.7.6 on medfit 0.21.3 and 0.27.0, only the listed additions differ; suite 819 tests, 0 failed (17 skipped on 0.21.3, 1 on 0.27.0);
    `rcmdcheck --as-cran` 0 errors, 0 warnings, 1 note (new submission, development version); both sites build (the release one from a copy with version 0.8.0) and pass `check-built-site.R`.
  - Review of 2026-12-26 (`probmed-reviewer`, on `ada1b0f3`): PASS, no blocker; the formulas agreed with a separate oracle to 2e-15 over 138 fits. Applied: tests for `ci_level`, probit models, a reversed
    unit contrast, the order of the reasons and `X:M` at the fit; hand-built results without a contrast print; the logit rule is about five times faster.
- [x] **The review of the interval code is closed.** S1 starts only after that, because 0.7.5 changed code that looked finished several times.

## S1. Coverage run on Hopper, once

- [x] Simulate coverage of the NIE intervals on the October (T22) binary designs 2 to 5 (`docs/reports/CALIBRATION-2026-10-14.md`),
      N = 50, 250 and 1000, all three bootstraps: 36 cells. Add 12 single-null cells: designs 3 and 4 with a = 0,
      N = 250 and 1000. 2,000 datasets per cell.
  - Add the October Gaussian design (design 1) at N = 50, 250 and 1000 for the three bootstraps and MBCO: 12 cells. In all 60 cells. The NIE is the indirect
    effect times the contrast there, so these cells also describe today's indirect-effect intervals.
  - **The October study is recovered, not rewritten.** It was removed from `dev` by ADR-003 but is in this repository's history: commit `2bb82f48`, folder `inst/sim/calibration/`.
    All of these are needed, and their sha256 sums match the manifest `calib_manifest_t22.dcf` (blob `437cfe53`):

    | File | Blob | Holds |
    |---|---|---|
    | `calib_design.R` | `4f88e90f` | designs, seeds, true P_med |
    | `calib_fixtures.dcf` | `051bd9a7` | outcome intercepts -3.607587, -0.53 and -0.569634 (designs 2, 3, 5); without it design 2 gives missing outcomes |
    | `calib_worker.R`, `calib_collate.R` | see commit | one run and the summary; October ran `model_bootstrap` only |

    Design 1 is `gen_boot(1, N)`, also for MBCO. `gen_mbco(1, N)` is the case with both paths 0 and is not used.
  - **New here:** the true NIE (October has only P_med). For the population: 0.2, 0.0104586, 0.0470488, 0.0487867 and 0.0117443 for designs 1 to 5 (computed twice, independently).
  - **The a = 0 cells are new designs,** with b = 0.4: true NIE 0 and P_med 0.5. Design 3 keeps a prevalence of 0.50, so its intercept becomes -0.43. Design 4 has a Gaussian outcome; it
    keeps the mediator intercept -0.25, so P(M = 1) falls from 0.549 to 0.488.
  - **Set up 2026-12-26** in `scripts/coverage-nie/` (`manifest.dcf` fixes the settings), nothing submitted. 60 model-bootstrap datasets reproduce October's saved P_med limits to 2e-16; Hopper (R 4.4.0, medfit 0.21.3) agrees with macOS to
    rounding, except the parametric bootstrap, whose normal draws depend on the platform. Measured cost: about 127 core-hours on the Mac, about 1.3 times that on Hopper.
  - **Submitted 2026-12-26** after the author's go-ahead. Pilot: job 4383783 (tasks 51, 221, 351, 461, 471, 571), clean, 4 to 46 minutes, at most 512 MB; its 400 model-bootstrap datasets equal October's P_med limits to 2e-16. The pilot
    is part of the run. The rest goes in two batches, because Hopper allows 512 queued jobs per user: 4383961 (400 tasks), then the last 194.
  - **Done 2026-12-26:** all 600 tasks completed (last batch: job 4384421), 196 core-hours, no unexpected error. Report: `docs/reports/COVERAGE-NIE-2026-12-26.md`. The interval code is unchanged from `fdeb1c0e` to `45f4a73f`.
  - Three pull-request steps: manifest, pilot, full run with report. Missing or repeated replication numbers and cluster failures are fixed before any summary.
  - **A manifest is fixed before the run:** truth from an oracle that does not use `R/nie.R`; for designs 2 to 5, coverage of both the value for the observed rows and the population
    value; `n_boot` 1000, `n_sim` 10000, level .95, contrast and links; package versions checked on Hopper; the exact a = 0 cells. The report says "single null", not "zero effect".
  - **Seeds:** the October data are made again with base seed 20261015 (not the file's default) and October's cell numbers; the a = 0 cells get new numbers after them. Each method starts from its own
    fixed stream, so results do not depend on the order or on a restart. Only missing runs are repeated.
  - **When an interval counts as complete,** by method. It must always be finite and ordered.

    | Method | Also needed |
    |---|---|
    | Parametric bootstrap | the call ran; it has **no** status field, so a filter on "ok" would drop every good run |
    | Nonparametric and model bootstrap | status "ok" (at least 99% valid draws) and no NIE failure |
    | MBCO, one mediator | status "ok" and verified for **that** effect; a finite "truncated" limit does not count, and `converged` describes P_med only |

  - An expected stop (separation, no valid draw) counts as a miss over all datasets; among complete intervals it is left out, and the completion rate is given. An unexpected error, a missing package
    or a bad input stops the summary. A cell without a complete interval reports 0 overall and no conditional value; no cell's result is assumed beforehand. With 2,000
    datasets the standard error is about 0.005: a true coverage of .940 is told apart from .95 about half the time, and the report says so.
  - **Cost:** October took 39 core-hours for its 15 cells. The 48 bootstrap cells need about 125 at that speed, before the NIE. The pilot covers the largest and the rarest cell and measures it.
  - P_med coverage (simulated) is saved too. For 0.9.0, designs 2, 3 and 5 also give the closed-form P_med coverage by transforming the NIE
    interval, `(1 + NIE) / 2`; it is labeled as implied. The unrounded NIE values, the
    missing draws and the reasons are saved for this. Design 4 has a Gaussian outcome, so it cannot be transformed.
  - Accept: a pilot through `sbatch`; the commit, seed and job number recorded; every cell reported with its exact 95% range, poor ones included.
  - Report: `docs/reports/COVERAGE-NIE-<date>.md`, a table in the interval article, one line in `?PmedResult`. The report says that no cell has both
    paths at 0 (#47 is held).
  - Repeat only if the interval code changes afterward, and only when the author asks.
  - Files: a script and SLURM file (kept out of the package build), the report, `vignettes/confidence-intervals.qmd`, `R/classes.R`. Its own pull
    request. Size M. Depends on: Checkpoint E.

## Phase 2: #195, result methods

- [x] **F1. `as.data.frame()` and `confint()`.** Built 2026-12-26.
  - Accept: one row each for P_med and the NIE; the default level returns the stored bounds; another level is recomputed only when the requested effect has draws and
    all are finite, and stops otherwise (MBCO, plug-in, any missing draw, no draws at all, old objects; `all(is.finite(numeric(0)))` is `TRUE` in R, so the number of draws is checked;
    the plug-in is refused before its missing level is compared); `level` and `parm` are checked first; a limit that was
    not verified gives a warning, and so does every limit of parallel `mbco` (#248), because these exports do not show the status. NEWS names the two methods. Tested from an installed package with `stats::confint()` and `base::as.data.frame()`.
  - Verify: `devtools::test(filter = "result-methods")`.
  - Files: new `R/methods-result.R`, new `test-result-methods.R`, `_pkgdown.yml`, `NEWS.md`. Size S. Depends on: Checkpoint E.

## Phase 3: manuscript parity, small addition

- [x] **G1. Add the supplement's 8 classroom estimates** to `scripts/parity-manuscript.R` as drift rows, and correct the note on
      0.67776800 and 0.62684835 (means of the bootstrap draws, not unexplained).
  - The 8 rows have distinct names, and the script checks that all 8 are there and which build it tests. The 8 reference values come from the supplement, with source, coding and seed, never from the build under test. The two bootstrap means are no longer compared with plug-in values.
  - Accept: 8 new rows, all SAME on macOS; a changed value shows as DRIFT; drift still never fails the script.
  - Verify: `Rscript scripts/parity-manuscript.R`; `devtools::test(filter = "parity-manuscript")`.
  - Files: `scripts/parity-manuscript.R`, `tests/testthat/test-parity-manuscript.R`, `CLAUDE.md`. Size S. Depends on: P1.

### Checkpoint release 0.8.0
- [x] The author has seen the S1 results (2026-12-26).
- [x] All release checks, both sites, parity with DRIFT rows, and one review of the whole diff against `main`.
  - Review of 2026-12-26 on `8580e73b`: four areas, each finding reproduced by a second reviewer, then a search for gaps. No blocker and no wrong number; six minor findings, all fixed in `7d329ce7`.
  - Checks of 2026-12-26 on `7d329ce7`, in a copy with version 0.8.0: suite 834 tests, 0 failed, on medfit 0.21.3.9000 (17 skipped) and the 0.28.0 candidate (1 skipped, for a development version);
    `rcmdcheck --as-cran` 0 errors, 0 warnings, 1 note (new submission, and a 404 for the coverage report until it is on `main`); release gate and no-skip run pass; both sites build and pass
    `check-built-site.R`; parity 0 accuracy FAIL, 0 DRIFT.
  - Codex review of 2026-12-26 on `2d835e07`: one finding, reproduced. Integer treatment levels more than 2^31 - 1 apart overflowed in `x_value - x_ref`, so Gaussian calls that ran in 0.7.6 stopped.
    Fixed with `.contrast()` in all 12 places, with a test. For levels closer together the interval code computes the same numbers, so the S1 report still applies.
- [x] The first NEWS section names the four NIE properties and the two methods, checked by hand (the gate does not see properties or methods).
- [x] S1's build equals the release build for the interval code; otherwise the report is marked as older.
- [x] Release pull request into `main` from `release/0.8.0`, asked for by the author on 2026-12-26.
- [x] The author decides on the merge, the tag, the GitHub release and the merge back into `dev` (2026-12-26: "Release when green").
  - Hosted checks: the first run on `9260ca2a` failed four R CMD check jobs on one test. Hosted checks install S7 1.0.1, where `get("print")` inside the namespace returns a placeholder; this Mac has 0.2.2. Fixed in the test
    (`31a46c7c`), then all eight green. **Before the next release pull request, run the suite with CRAN S7 and medfit in a scratch library.**
  - Parity on hosted runners: 0 accuracy FAIL; 2 DRIFT rows on Linux (bootstrap limits .6412 and .7150 against .6384 and .7155), because the normal draws depend on the platform.
  - Review of `9260ca2a` (integer levels): PASS, three minor points; four tests follow on `dev`.
  - Merged as `cef1b32f`, tag and GitHub release `v0.8.0`. Live site: 0.8.0, 195 of 195 sitemap addresses return 200. The tag installs into an empty library with CRAN dependencies
    (medfit 0.21.3, S7 1.0.1, nloptr 2.2.1; on this Mac nloptr compiles only with `FLIBS` set in a temporary Makevars, because R's compiler paths are out of date), and `mbco`, a binary outcome, `confint()`,
    `as.data.frame()` and `print()` run.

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
      **The parallel and MBCO row wins over the family rows.** Parallel `mbco` keeps its limits and its missing NIE interval. SPEC-190 still names 0.8.0 and 0.7.1, stops `"closed_form"` for every binary model
      and uses the 7% spread test; D0 rewrites these. The parallel method has no `n_sim` or `outcome_treatment`, so `evaluator` goes after `seed` there.
      A missing or invalid residual SD that the **formula** needs stops before `set.seed()`; today's nonparametric runs on extracts without an SD keep working; the nonparametric fallback estimate then has one
      stated rule. The help says which residual variance each method uses: ML for one-mediator MBCO, corrected for parallel.
- [ ] **D1. The formula,** called by nothing yet.
  - Accept: matches an oracle written in the test, additive and `X:M`, reversed and non-unit contrasts, negative slopes;
    without the factor 2 the test fails; unequal residual SDs against a simulation of 4e6; zero variance and missing SDs follow the spec.
  - Verify: `devtools::test(filter = "evaluator")`.
  - Files: `R/compute-core.R`, new `test-evaluator.R`. Size S. Depends on: D0, 0.8.0 released.
- [ ] **D2. The argument and the plug-in.** Until D3 and D4 the three one-mediator bootstraps stop under `"auto"` and `"closed_form"`.
  - Accept: an omitted argument gives results identical to 0.8.0 apart from the new diagnostics entries; every refusal in the spec is tested, on all four
    methods; an unseeded closed-form plug-in leaves the random-number stream alone.
  - Two commits: the argument with its dispatch, then the plug-in.
  - Verify: `devtools::test(filter = "evaluator|estimand|mbco|parallel")`; comparison with 0.8.0 (script of P1b).
  - Files: `R/methods-pmed.R`, `R/generics.R`, `R/compute-core.R`, `R/compute-parallel.R`, `R/compute-mbco.R`,
    `R/compute-parallel-mbco.R`, `test-evaluator.R`. Size M.
    Depends on: D1.
- [ ] **D3. Parametric and nonparametric bootstraps,** with the fallback point estimate.
  - Accept: same-seed parametric `ie_boot_estimates` match across evaluators; a run below 99% valid draws gets the
    closed-form point estimate without a second `set.seed()`; each draw equals the formula at its own coefficients and residual SDs (this replaces the 7% spread test); the
    point estimate and both bounds are checked too, because correct draws do not show a wrong point estimate.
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
      the same 2,000 datasets and starting streams for both evaluators, paired differences with their standard error, manifest first. Binary outcomes: the implied coverage from S1, labeled so, after a few saved S1
      runs are repeated with 0.9.0 and agree.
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

F1 answer 1, and the exact limits of 0.7.5 (one mediator only). F2 P2 and E1. F3 S1, and answer 2. F4 D0, D5 removed. F5 E3, E4. F6 P2, E2, E6. F7 F1. F8
D0, D4. F9 D2 to D4, S1. F10 E1 to E6, D1. F11 S1. F12 D0. F13 order, P1, E2, E4, D3. Not checked by that review: `R/compute-parallel.R`,
`R/methods-pmed.R`, tests and articles. Rev 7 and rev 8 were reviewed; see the next sections.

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

## Codex review of rev 8 (2026-12-26), and where it went

Verdict: 0.8.0 not ready (3 blockers); 0.9.0 ready with named changes. Codex confirmed the four NIE formulas, the panel rule, the expansion and the binary identity; the numbers below were
computed again here with separate code.

| Finding | Checked here | Result |
|---|---|---|
| B1 E4 relies on parallel limits that 0.7.6 does not have | Yes: released upper limit 0.359 with status "ok", while P_med = 0.863 has a likelihood ratio of 3.791 against 3.841 | P1, E4, F1; interval dropped (second rejection of this piece) |
| B2 the October files cannot make the data | Partly: the intercept file **is** in the same commit; it was left out of the folder that Codex got. The two mix-ups (`gen_mbco`, no true NIE) are real | S1 |
| B3 "complete" is not defined for each method | Yes: the parametric bootstrap has no status field | S1 |
| M1 seeds, cost, pairing | Yes: the file's default seed is not the one October used | S1, S2 |
| M2 a new shortcut could pass inputs that 0.7.6 stops | By design | P1b, P2 |
| M3 order, comparison script | Yes: P1b was missing from the diagram, E6 named methods of F1 | Order, P1b, E6 |
| M4 rules for each draw | Design rule | P2, E5 |
| M5 a tolerance of 1e-6 hides a correction that is 10% too small | Yes: 8.8e-7 | E1 |
| M6 scaling, signs, 0 | Yes | P2, E3, E4 |
| M7 precedence in D0, wrong point estimates | Yes, against SPEC-190 | D0, D2, D3 |
| M8 implied P_med coverage | Yes | S1, S2 |
| m1 saved objects, `confint()` traps | Yes: both traps | P1b, E2, F1 |
| m2 the 8 rows | Design rule | G1 |

Not taken up: formulas for SDs near 1e-200 and Box-Muller random numbers (no real use); the long list of 0.7.6 stops with line numbers (P1b tests them instead); simultaneous intervals for S1.
**No third review of the whole plan is planned:** the details left are formulas and rules, and P2 and D0 each have their own review before code.
