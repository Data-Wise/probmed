# Release plan: probmed v0.9.0 (GitHub release only), rev 2, 2026-12-26

Exact P_med, by default (#190). Decisions: `tasks/GRILL-release-0.9.0-2026-12-26.md`. Spec: `tasks/SPEC-190-exact-pmed-2026-12-26.md`; where this plan and the spec differ, the spec counts. This file replaces the
section "0.9.0" of `tasks/plan-release-0.8.0.md`.

**Not authorized:** the Hopper run, the merge into `main`, the tag and CRAN without the author's word; any change in the manuscript or medfit repositories.

## Why

S1 (`docs/reports/COVERAGE-NIE-2026-12-26.md`): at N = 1000 the P_med intervals of the parametric (default) and nonparametric bootstraps cover .969 to .999, and with an effect they are 1.2 to 1.6 times as wide as the
model bootstrap's. Each draw simulates P_med from `n_sim` pairs, and that noise does not shrink with N.

## The contract

`evaluator = c("exact", "simulate")` on the four `pmed()` methods. Omitted means `"exact"`.

| Model | `"exact"` | How |
|---|---|---|
| Gaussian M and Y, also `X:M` | Phi(a theta D / sqrt(2 (theta^2 sM^2 + sY^2))), theta = b + d h | formula |
| Binary M, Gaussian Y | 1/2 + (Phi(b / (sqrt(2) sY)) - 1/2) mean(q1 - q0) | formula |
| Binary Y, either M | (1 + NIE) / 2, the NIE of `R/nie.R` | formula; numerical integration for Gaussian M with a logit outcome (error below 2e-9) |
| MBCO, parallel | today's formula | explicit `"simulate"` stops |

- D = `x_value - x_ref`; h is the level set by `outcome_treatment`; q1 and q0 are the row's P(M = 1) at the two treatment levels. Means are over the original covariate rows, also in the bootstraps.
- "Exact" means that no outcome is simulated. The help page says where a value is integrated numerically.
- `"simulate"` gives the results of 0.8.0: estimates, draws, limits and the random-number state.
- `n_sim` supplied without `evaluator`: exact runs, with one message that `n_sim` is unused and that `evaluator = "simulate"` gives the old results.
- Match exactly: partial strings, vectors, `NA` and `NULL` stop. `diagnostics$evaluator` records the value used; `diagnostics$n_sim` is `NA` under exact. A result without that entry prints as simulated by an older version, never as the current default.

**When a value is missing or not finite** (D0 checks this table against the code):

| Situation | Behavior |
|---|---|
| A Gaussian residual SD is missing; plug-in, parametric or model bootstrap | stop before the seed is set |
| It is missing in the extract; nonparametric bootstrap | runs, with the SDs of the refits |
| The same, and fewer than 99% valid draws | stop, as today: the fallback estimate needs the SD |
| Fewer than 99% valid draws, SDs known | fitted estimate, no interval |
| P_med of a parametric draw is not finite | stop, as today |
| P_med of a refit is not finite | invalid draw, with its reason |
| Gaussian Y: only the NIE is not finite | P_med stays; the NIE interval is withheld |
| Binary Y | P_med and the NIE share their valid draws |
| No valid draw | nonparametric stops; the model bootstrap keeps the fitted estimate, both as today |
| Zero denominator | 0.5 if the numerator is 0, otherwise 0 or 1 by its sign |

## Tasks

- [x] **D0. Rewrite SPEC-190 and have it reviewed.** Written, reviewed and approved on 2026-12-26 (rev 2). The contract above, the formula for a binary mediator with a Gaussian outcome (independent derivation required), the table of missing values, NEWS wording
      for changed numbers, and the S2 manifest. Remove from the spec: `"auto"`, `"closed_form"`, the refusals for binary models, the 7% spread test, 0.7.1 and 0.8.0 as targets. **Stop for the author's approval.**
- [x] **D0a. Arithmetic, before any formula.** Integers overflow beyond 2^31 - 1 in `a * x_value`, `c_prime * x_value`, `inter * h` (`.b_eff()`), and in `100L * n_sim` and `5L * n_sim`, where `n_sim = 30000000L` stops the
      model bootstrap with "invalid arguments". `b^2 * sM^2` overflows for huge finite values. Convert before multiplying; scale before squaring.
  - Accept: integer and double inputs agree; `"simulate"` results of 0.8.0 are unchanged for calls that ran.
- [x] **D1. The formulas,** called by nothing yet, against oracles that share no code with the package.
  - Oracles: normal-difference integration (Gaussian); the four mediator states (binary M); row-level risks from raw coefficients (binary Y); integration on both sides of s = 300.
  - Each wrong version must fail a test: no factor 2; `2a` with `b / 2` (same product, .5551 instead of .5522); ML for corrected SDs at low degrees of freedom; averages multiplied instead of row products (.600 instead of .555); the wrong held level for `X:M`.
- [x] **D2. The argument, the plug-in, the message, `summary()` and the help page.** All four S7 methods, also with CRAN S7. Fixtures saved by 0.7.6 and 0.8.0 still print, summarize and give intervals.
  - **Stop when a family's inverse link differs from the standard one of its name.** `R/nie.R` goes by the name, the fit and the simulation by the function. Measured with a normal inverse link under the name `logit`:
    simulated P_med .6832, (1 + NIE) / 2 .6312. 0.8.0 already reports the wrong NIE for such an edited family object.
- [x] **D3. Parametric and nonparametric bootstraps.** Each draw equals the formula at its own coefficients **and its own residual SDs**, rebuilt in the test from the resample. 98, 99 and 100 valid draws of 100, and none.
- [x] **D4. Model bootstrap.** No simulated point estimate, no shared uniforms, no re-centering, no clipping that hides an invalid value. Results and random-number state do not depend on `n_sim`. The synthetic
      `X:M` column is rebuilt from the synthetic mediator.
- [x] **D5. Checks of the whole.**
  - `scripts/compare-builds.R`: `"simulate"` against 0.8.0, no difference; omitted against `"exact"`, no difference.
  - One risk calculation per draw, shared by P_med and the NIE. Time and memory for all three bootstraps at 500, 5,000 and 50,000 rows against 0.8.0.
  - **Parity:** `"simulate"` reproduces the paper; separate rows show the exact values; new accuracy rows check the sensitivity numbers of the Imagery figure (.4034, .7788, crossing .4220). A simulated target never gets an exact tolerance, or the reverse.
  - Documentation: NEWS leads with the changed numbers and how to get the old ones; help pages, articles, README.
- [x] **Checkpoint D.** Review of the computation closed before S2; suite with CRAN S7 and medfit; `rcmdcheck --as-cran`; pull request into `dev`.
  - Results on 5d68b7a (2026-12-26): suite 870 tests, 0 failed, 0 errors, 17 skipped with the local S7 0.2.2 and with CRAN S7 1.0.1 and medfit 0.21.3; 1 skipped with the medfit 0.28.0 candidate. `rcmdcheck --as-cran`: 0 errors, 0 warnings,
    0 notes. `compare-builds.R --simulate` against 0.8.0: 332 calls, no difference apart from the two diagnostics; without the flag it fails. `parity-manuscript.R`: 0 accuracy FAIL, 0 DRIFT. Both site flavors build and pass with the version set to 0.9.0 in a copy.
  - Every wrong version of spec section 8 that is a code change fails `test-evaluator.R` (20 mutations). Two independent reviews: no blocker and no wrong value; the computation passed with three minor findings, the tests and texts needed six
    larger and ten smaller corrections, all made. One finding is left by rule: a refit that moves P_med by less than .01 gives no warning (.003 for a lavaan model with `X ~~ Y`).
  - Beyond the spec: a Gaussian lavaan model without a direct effect now gives a nonparametric interval (0.8.0: "no valid draws"), and the plug-in stops when the product of the paths is not finite.
  - Time per 1,000 draws, 0.8.0 then exact, one run: 500 rows, parametric 0.8 to 1.3 s, then 0.1 to 0.5 s, and refitting bootstraps 1.1 to 3.4 s, then 0.4 to 2.3 s; 5,000 rows, refitting 2.9 to 17 s, then 2.2 to 18 s;
    50,000 rows, 9 to 195 s, then 9 to 188 s.
- [x] **S2. Coverage, once, on Hopper** (after a pilot and the author's go-ahead). Exact only, 42 cells of 2,000 datasets, three bootstraps:
      designs 1 and 4 at N = 50, 250 and 1000 (18); design 4 with a = 0 at N = 250 and 1000 (6), as in S1; and new, design 1 with a = 0 and designs 1 and 4 with b = 0, at N = 250 and 1000 (18).
  - The 24 cells that S1 has use its datasets and seeds. The parametric draws are then the same coefficient draws. The two refitting bootstraps are paired **by dataset only**: simulation uses random numbers between refits, so later resamples differ. The report says so.
  - A small set of saved refits is evaluated both ways, to show that the noise is the cause.
  - Binary outcomes: S1's NIE coverage applies to (NIE limits + 1) / 2 and is labeled "implied"; representative runs, incomplete ones included, are repeated with 0.9.0.
  - Report as S1: all cells, missing intervals, paired differences with their standard errors, widths. No pass or fail. **The author sees it before the release and can still change the default.**
  - Run 2026-12-26: jobs 4388022 (pilot) and 4388041, 442 tasks, all completed, 42 core-hours, no unexpected error; the parametric limits equal S1's in all 16,120 datasets compared.
    Report: `docs/reports/COVERAGE-EXACT-2026-12-26.md`. sha256 of the sorted list "sha256sum task*.rds" of the 442 files: a4e75fdfaae97fc6f220d1ba969ea81431e97e43de6164bf4eecaaf2a1bcedf6.
  - The report waits for the author, who sees it before the release and can still change the default.
- [x] **Release,** by the checklist of 0.8.0, plus the suite with CRAN S7 and medfit before the pull request into `main`.
  - The author saw the S2 results, keeps exact as the default and asked for the release pull request (2026-12-26). `R/`, `NAMESPACE` and `man/` are identical to the build that S2 used (15e1bd69).
  - Review of the whole change on 257f49d4: three areas, each finding reproduced by a second reviewer. No wrong number. Fixed: the home page and its guards still had the simulated interval of the example; with several mediators `evaluator` took the place of an eighth
    positional value that 0.8.0 ignored; two leftover sentences about simulation and seeds in the articles. The fix changes one argument's position in the parallel method and nothing that S2 used.
  - Checks of 2026-12-26 on ef34f7e (later commits touch only this file): suite 871 tests, 0 failed, with S7 0.2.2 and with CRAN S7 1.0.1 and medfit 0.21.3 (17 skipped each) and with the medfit 0.28.0 candidate (1 skipped); `rcmdcheck --as-cran` 0 errors,
    0 warnings, 1 note (new submission, and a 404 for the coverage report until it is on `main`); release gate passes; no-skip run 92 tests, none skipped; both sites build and pass; parity 0 accuracy FAIL, 0 DRIFT; `compare-builds.R --simulate` 332 calls,
    no difference apart from the two diagnostics.
  - The author asked for the merge once the hosted checks are green, then the tag, the GitHub release, the merge back into `dev`, a message to the medfit session and closing #190 (2026-12-26).
  - Released 2026-12-27: PR #272 merged into `main` as dc89be6 with all eight hosted checks green on b7325b9 (hosted parity: 0 accuracy FAIL; 2 expected DRIFT rows on Linux, none on Windows). Tag `v0.9.0`, GitHub release, #190 closed, medfit session told.
    Clean install of the tag with CRAN's medfit 0.21.3 and S7 1.0.1 works, and its plug-in equals the formula. Live site checked: version, all sitemap addresses, the home page example and the link to the coverage report.
  - R-devel reports one note, also true of 0.8.0: `extract_mediation.Rd` documents arguments without a usage section. Left for the next release.

## After 0.9.0

- Sensitivity plots move to medfit's `SensitivityPlotData` (without the plot for `PmedResult`, #195). The author chose medfit's GitHub release, with medfit >= 0.28.0 required only for the plots. Plan: `tasks/plan-release-0.10.0.md`.
- #193 (ordinal, count): some models may have no exact path, so its spec needs its own rule for `evaluator`.
- #248, #247, #219 and #47 stay open.

## Codex review of the draft (2026-12-26), and where it went

Verdict: not ready (3 blockers, 8 major, 4 minor). Codex read the draft written before the author's answers. It derived all formulas again and agreed with them.

| Finding | Checked here | Result |
|---|---|---|
| B1 the table contradicts the new formula | Yes | Settled by decision 2; new contract |
| B2 S2 leaves out binary M with Gaussian Y | Yes: .998 and .999, 1.55 times as wide | Settled by decision 3; design 4 is in S2 |
| B3 no rule for invalid draws and missing SDs | Yes, in the code | Table above |
| M1 keep simulation as the default for one more release | Its consequences are right; the advice is **not taken** | Decision 1 stands. `"simulate"`, the message, NEWS, and S2 before release are the safeguards |
| M2 equal seeds do not pair the refitting bootstraps | Yes: later resamples change with `n_sim` | S2 |
| M3 tests that a wrong version could pass | Yes: .5522 and .5551 | D1, D3, D4 |
| M4 "exact" includes numerical integration | Yes | Contract; help page |
| M5 more integer overflow | Yes, in four places | D0a |
| M6 the anchor is only part of the change | Yes | D4 |
| M7 more null cells, b = 0 | Design choice | Decision 8; 18 more cells in S2 |
| M8 run time, saved results, S7 | Yes | D2, D5, Checkpoint D |
| Formula audit: an edited family object gives two answers | Yes: .6832 and .6312 | D2, a stop |
| m1 to m4 order, documentation, old targets, baseline | Yes | D0, D2, D5 |

## Open questions

None. 0.8.0 was released on 2026-12-26 (`cef1b32f`); it is the baseline for `"simulate"`.
