# SPEC: exact P_med by default (#190)

Status: **approved by the author 2026-12-26 (rev 2).** The Hopper run (section 9) and the release need the author's separate word. Release 0.9.0, task D0 of `tasks/plan-release-0.9.0.md`. Replaces
`tasks/SPEC-190-closed-form-evaluator-2026-12-22.md`. Author decisions: `tasks/GRILL-release-0.9.0-2026-12-26.md`.

## 1. Problem

`pmed()` simulates `n_sim` outcome pairs for the point estimate and for every bootstrap draw. With 10,000 pairs the simulation SD is about 0.005, and it does not shrink with N. In S1 the P_med intervals of the parametric (default) and nonparametric bootstraps cover .969 to
.999 at N = 1000, and with an effect they are up to 1.6 times as wide as the model bootstrap's. Every one-mediator model that `pmed()` accepts has a value of P_med that needs no simulated outcomes.

## 2. Interface

`evaluator = c("exact", "simulate")` on the four `pmed()` methods. Omitted means `"exact"`.

- Position: after `outcome_treatment`; before `...`. In the parallel method after `...`, so that an extra positional value is ignored there as in 0.8.0 (corrected before the release).
- It must be one of the two strings, complete. Partial strings, `NULL`, `NA`, vectors and other types stop, before any random number. The full default vector counts only when the argument is omitted.
- **One mediator, plug-in and the three bootstraps:** both values run.
- **`"mbco"`, and every method with several mediators:** P_med is computed by a formula today and stays as it is. Omitted and `"exact"` run; a supplied `"simulate"` stops and says that this method never simulates P_med.
- **`n_sim` supplied, `evaluator` omitted,** one mediator, plug-in or bootstrap: exact runs, with one `message()` per call:
  "`n_sim` is not used: P_med is now computed without simulation. Use evaluator = \"simulate\" for the results of probmed 0.8.0 and earlier."
  No message when `evaluator` is supplied, for `"mbco"`, or for several mediators (they ignore `n_sim` today).
- `n_sim` is validated under both values, as today.
- `diagnostics$evaluator` is `"exact"` or `"simulate"` for every method. `diagnostics$n_sim` is the integer used under `"simulate"` and `NA_integer_` under `"exact"`, for the plug-in and the three bootstraps.

"Exact" means that no outcome pairs are simulated to evaluate P_med. The bootstraps still draw coefficients, rows or data. The help page says so, and says that a Gaussian mediator with a logit outcome is integrated numerically (error below 2e-9 in
P_med and 4e-9 in the NIE).

## 3. Formulas

D = `x_value - x_ref`; h is the treatment level of the outcome model (`x_value`, or `x_ref` with `outcome_treatment = "x_ref"`); sM and sY are residual SDs; Phi is the normal distribution function. Both outcomes of a pair share the
covariate row and have independent mediator and outcome errors, as in `.pmed_core_simple()`.

| Mediator | Outcome | P_med |
|---|---|---|
| Gaussian | Gaussian, also with `X:M` | Phi( a theta D / sqrt(2 (theta^2 sM^2 + sY^2)) ), theta = b + d h |
| binary | Gaussian | 1/2 + ( Phi( b / (sqrt(2) sY) ) - 1/2 ) mean_r(q1r - q0r) |
| Gaussian or binary | binary | (1 + NIE) / 2, NIE = `.nie_binary()`, the mean over rows of the risk difference |

q1r and q0r are row r's P(M = 1) at `x_value` and `x_ref`.

**Why the second row holds.** Given a mediator difference k in {-1, 0, 1}, Y1 - Y0 is N(b k, 2 sY^2). With A = Phi(b / (sqrt(2) sY)), the four mediator states give q1(1 - q0) A + q0(1 - q1)(1 - A) + [q1 q0 + (1 - q1)(1 - q0)] / 2,
which equals 1/2 + (A - 1/2)(q1 - q0).

**Rules**

1. Rows are the original analysis rows, also in the bootstraps, as `.std_for()` and `.std_linear_predictors()` do today. The mean is over products within a row, never a product of means.
2. A zero denominator gives 0.5 when the numerator is 0, otherwise 0 or 1 by its sign. In the second formula sY = 0 gives A = 0, 0.5 or 1 by the sign of b.
3. Return 0.5 when a, theta or D is 0. Otherwise divide by max(|theta| sM, sY) before squaring, take the numerator as a (theta / scale), and multiply by D last, so that the squares do not overflow. The unscaled form gives 0.5 for a = 1,
   theta = 1e160, where the value is .760. If a product itself overflows, the value is not finite and section 4 applies.
4. For a binary outcome P_med and the NIE come from **one** evaluation per draw.
5. A value outside [0, 1] by at most 1e-8 is set to the bound. A larger departure is not finite in the sense of section 4.
6. P_med - 1/2 and the NIE always have the same sign, or are both 0. So a P_med interval and an NIE interval from the same draws agree on whether "no mediation" is excluded, up to the interpolation of quantiles.

**Residual SDs:** those stored in the extract, or those of the refit, exactly as simulation uses them. `lm()` and `glm()` give the df-corrected SD, lavaan the ML one. MBCO uses ML variances, so its estimate can differ slightly from the
plug-in on the same `lm()` extract. Nothing is converted; the help page says which one is used.

## 4. Each method under `"exact"`

| Method | Point estimate | Draws | Random numbers |
|---|---|---|---|
| plug-in | formula at the fit | none | a supplied seed is set, nothing is drawn; without a seed the stream does not move |
| parametric | mean of the draws, as today | formula at each coefficient draw; SDs of the extract | the coefficient draws only, so they equal those of `"simulate"` with the same seed |
| nonparametric | mean of the draws, or the plug-in below 99% valid, as today | formula at each refit, with **that refit's** SDs | the row resamples only; the fallback plug-in does not set the seed again (under `"simulate"` it does, as in 0.8.0) |
| model bootstrap | plug-in at the fit | formula at each refit, with that refit's SDs | the simulated data only |

The model bootstrap has no shared uniforms, no anchor, no re-centering and no clipping under `"exact"`, and its results do not depend on `n_sim`.

**Missing or invalid values**

| Situation | Behavior |
|---|---|
| Gaussian residual SD missing in the extract; plug-in, parametric, model bootstrap | stops before the seed, as today |
| the same; nonparametric | runs with the refits' SDs; below 99% valid draws it stops, because the fallback estimate needs the SD. As today |
| P_med or a coefficient product of a parametric draw not finite | the call stops, as today |
| P_med at the fit not finite: plug-in, estimate of the model bootstrap, nonparametric fallback | the call stops with a clear message before the result is built. Today the plug-in can return a simulated value |
| P_med of a refit not finite | the draw is invalid, reason `"nonfinite"` |
| Gaussian outcome, finite P_med, NIE not finite | the draw is valid for P_med; the NIE interval is withheld, as today |
| binary outcome, NIE not finite | P_med of that draw is not finite either: the two rules above apply. Today the simulated P_med could survive |
| no valid draw | nonparametric stops; the model bootstrap returns the fitted estimate without an interval. As today |

## 5. What users will see change

NEWS leads with this, under "Changed results". It concerns one mediator with the plug-in or a bootstrap; `"mbco"` and models with several mediators keep their numbers.

- **P_med intervals of the parametric (default) and nonparametric bootstraps get narrower in large samples, and conclusions can change.** At N = 1000 many intervals that included 0.5 now exclude it, most often with a binary mediator. They then agree
  with the NIE interval that 0.8.0 already reported. (Prototype, binary mediator and outcome: [.4964, .5155] becomes [.5003, .5124]; the NIE interval is [.0006, .0249] in both.)
- **With no effect, more intervals exclude 0.5 by chance, as they should.** In S1's no-effect cells with a binary mediator and N = 1000, simulated intervals of these two bootstraps excluded 0.5 in about 0.1% of the datasets instead of 5%. The exact rate is reported from S2.
- **P_med estimates move slightly:** the plug-in usually by less than 0.01, bootstrap estimates by much less.
- Parametric bootstrap: with the same seed the draws, estimates and intervals of the indirect effect and the NIE are **identical** to 0.8.0.
- Nonparametric and model bootstraps: with the same seed the indirect-effect and NIE results **also change**, within bootstrap error, because simulation used random numbers between the refits. The model bootstrap's P_med interval changes within bootstrap error too.
- Code that runs after `pmed()` without its own seed can give other random numbers.
- `evaluator = "simulate"` returns the results of 0.8.0 for these methods, apart from section 6.

`print()` and `summary()` add one line after `Inference:`: "P_med: exact" or "P_med: simulated, n_sim = 10000" (for the model bootstrap "n_sim = 10000, 100 times as many for the estimate"). A result without `diagnostics$evaluator` (0.8.0 and earlier) prints as before,
without the line. `confint()` and `as.data.frame()` do not change.

## 6. Arithmetic fixes that come first (task D0a)

- Integers are made double before they are multiplied or added: `a * x_value`, `a * x_ref`, `c_prime * x_value`, `inter * h`, and `a * b` in `.pmed_plugin()` and `.nie_fit()`.
- Under `"simulate"` a pair count (`100 * n_sim` for the model bootstrap's estimate, `5 * n_sim` for its uniforms) above 2^31 - 1 stops before the seed and names the largest `n_sim` that works. Today `n_sim = 30000000L` stops with
  "invalid arguments"; making the product double would try to simulate 3e9 pairs.
- **A family whose inverse link is not the standard one of its name stops** in `.check_supported_extract()`, before the seed, for every method. Binomial families only: a Gaussian side, or a `NULL` family, never uses the inverse link. The check
  compares `family$linkinv` with `stats::make.link(family$link)$linkinv` on a grid from
  -30 to 30, tolerance 1e-8, and passes only when `isTRUE()` holds. `R/nie.R` goes by the name, the fit by the function. Measured with a normal inverse link under the name `logit`: simulated P_med .6832, (1 + NIE) / 2 .6312. 0.8.0 reports that wrong NIE.

These are the only differences between `evaluator = "simulate"` and 0.8.0 for one mediator with the plug-in or a bootstrap, apart from the new diagnostics.

## 7. Structure

- `R/evaluator.R` (new): `.pmed_exact()`, with the arguments of `.pmed_core_simple()` without `n_sim` and `u`, returning `c(pmed = , nie = )` (`nie` is `NA` for a Gaussian model, whose NIE `.attach_nie()` scales from the product); `.check_evaluator()`; the message.
- `.pmed_compute()` receives the checked evaluator and passes it to the four functions. `.pmed_core_simple()` keeps its behavior.
- `.pmed_plugin()` takes the evaluator, because the nonparametric fallback and the model bootstrap call it.
- No new dependency. No change to `PmedResult`'s properties.

## 8. Tests

Written first, in `tests/testthat/test-evaluator.R`. Oracles share no code with the package.

**Formulas**
- Gaussian: numerical integration of the normal difference; additive and `X:M`, both `outcome_treatment` values, D of 1, 2 and -1, negative slopes, unequal SDs (0.6 and 1.7). Known answer: a = .5, b = .4, d = .3, levels -2 and 1 give slopes .7 and -.2 and NIEs 1.05 and -.30.
- Binary mediator, Gaussian outcome: the four states, with a covariate; q1 = .8, q0 = .2, b = 1, sY = 1 gives .6561499633.
- Binary outcome: row-level risks from the raw coefficients with `integrate()`, logit and probit, on both sides of s = 300.
- Rows: mediator differences (.8, .2) with risk differences (.1, .7) give .555, not .600.
- Against simulation with 4e6 pairs, within 4 standard errors, for the four family pairs.
- Rules 2, 3 and 6; zero slopes; a = 0; `x_value == x_ref` gives 0.5.

**Each of these wrong versions must fail a test:** no factor 2, and no sqrt(2) in the binary-mediator formula; the resampled rows instead of the original rows; `2a` with `b / 2`; the extract's SDs instead of the refit's; ML instead of corrected SDs at 5 residual degrees of freedom; a product of row means; the other held level; the fitted
SDs in the model bootstrap; P_med from `.pmed_core_simple()` on an exact path (mocked to an error); a second NIE evaluation per draw (counted).

**Bootstraps**
- Every exact draw equals the oracle at the coefficients and SDs that the test rebuilds from the same resample or simulated data; estimate and both limits too. For the four family pairs and `X:M`, with a covariate.
- Parametric: `ie_boot_estimates` and `nie_boot_estimates` are identical under both evaluators. After a seeded exact call the random-number state is the one after `set.seed(seed)` and the single `MASS::mvrnorm()` call.
- Nonparametric, incomplete and exact: the state is the one after the last resample.
- Exact results and the random-number state do not depend on `n_sim`, for every method.
- 100 draws with 100, 99, 98 and 0 valid.
- The table of section 4, row by row.

**Interface**
- All four methods: omitted equals `"exact"`; bad values stop and leave `.Random.seed` alone; the message appears once and only where section 2 says.
- **`"simulate"` really simulates:** for each one-mediator method of `pmed()` and each of the four calculations it records `evaluator` and `n_sim`, and its P_med equals a direct `.pmed_core_simple()` recomputation with the same stream.
- `"mbco"` and parallel results are unchanged; `"simulate"` stops there.
- Results saved by 0.7.6 and 0.8.0 still print, summarize and give intervals.
- Look functions up with `mode = "function"` (S7 1.0).

**Section 6**
- Integer and double inputs agree for every method and `X:M`. The pair-count stop comes before the seed. A changed inverse link stops before the seed for every method; standard links, `NULL` and Gaussian families pass.

**Existing tests**
- Every test that uses `n_sim`, `.pmed_core_simple` or `.crn_uniforms` is reviewed (more than 20 files). Where simulation is the subject it sets `evaluator = "simulate"`. Tests that inject a failure run under both evaluators and mock `.pmed_exact()` for the
  exact one. The pull request lists each test whose expected result changed, and why.

**Whole package**
- `scripts/compare-builds.R` against 0.8.0 with `evaluator = "simulate"`: no difference except `diagnostics$evaluator` and `diagnostics$n_sim`. The argument is added in the new build only, and only to one-mediator plug-in and bootstrap calls; `"mbco"`, parallel and sensitivity calls run without it and must also be
  identical apart from `diagnostics$evaluator`.
- Suite with the local S7 and with CRAN S7 and medfit.
- Time and memory against 0.8.0 for the three bootstraps, four family pairs, 500, 5,000 and 50,000 rows. Reported, not a gate. In the prototype most calls are faster.
- `scripts/parity-manuscript.R`: `"simulate"` rows reproduce the paper (as today); exact rows are checked against the formula with an exact tolerance and shown beside the paper's values; new accuracy rows for the sensitivity numbers of the
  Imagery figure: .403398280995 at rho = .6, .778802548507 at rho = -.6, crossing at .42.

## 9. Coverage study S2

One run on Hopper, after Checkpoint D, a pilot and the author's go-ahead. Never part of tests or CI. Reported in full, with no pass or fail; the author sees it before the release and can still change the default.

| Data | N | Bootstraps | Cells | Stream block |
|---|---|---|---|---|
| Designs 1 and 4 (Gaussian outcome), a = .5, b = .4 | 50, 250, 1000 | 3 | 18 | as in S1 |
| Design 4, a = 0, b = .4 | 250, 1000 | 3 | 6 | 38 and 40, as in S1 |
| Design 1, a = 0, b = .4 | 250, 1000 | 3 | 6 | 41, 42 (new) |
| Designs 1 and 4, a = .5, b = 0 | 250, 1000 | 3 | 12 | 43 to 46 (new) |

- 42 cells of 2,000 datasets; `n_boot` 1000, level .95, contrast 0 to 1, logit links, `evaluator = "exact"`. Truth from the generating parameters without probmed: P_med is .5 and the NIE 0 when a or b is 0.
- **Generator.** S1's code cannot make the 18 new cells: with a = 0 it knows only designs 3 and 4, so design 1 would silently get a binary mediator and outcome, and b is fixed at 0.4. S2 gets its own folder, `scripts/coverage-exact/`; S1's files stay as they are.
  M and Y are chosen by the design's families, b is a setting that the truth functions use too, and MBCO is left out. Before the pilot one dataset of 1e6 rows per new cell must show the right variable types and the right fitted a and b, and the 24 old cells must
  reproduce S1's data exactly.
- The first 24 cells use S1's datasets and starting streams. **Pairing:** the parametric bootstrap has the same coefficient draws as in S1; the refitting bootstraps share the dataset but not the resamples. The report says so.
  S1's per-dataset files are on Hopper only: confirm them and record a checksum first. In the pilot the parametric indirect-effect and NIE limits must equal S1's for the same datasets; otherwise the study stops.
- **Cause:** for 20 datasets of each of designs 1 and 4 at N = 1000, the same saved refits are evaluated both ways (stream block 47).
- **Binary outcomes** are not run. S1's NIE coverage holds for (NIE limits + 1) / 2 and is labeled "implied". Before that is written, 20 datasets of S1 for each of designs 2, 3 and 5, at N = 250 and 1000, incomplete ones included, are rerun with 0.9.0.
  Parametric: the P_med limits must equal (S1's stored NIE limits + 1) / 2 to 1e-12. Refitting bootstraps: their resamples differ from S1's, so the two intervals are compared within 0.9.0 (equal, and missing together); "implied" then rests on the same
  distribution of draws and the same validity rules, and the report says that.
- Reported for every cell: coverage among complete intervals and over all datasets with exact 95% ranges; misses below and above; missing intervals; mean and median width; for the 24 paired cells the paired difference from S1 with its standard error, and
  datasets where only one of the two gives an interval; run time. The build, versions, job numbers and stream blocks are recorded.
- Not covered: both paths 0 (#47), and b = 0 with a binary outcome.

## 10. Documentation

NEWS as in section 5; `evaluator`, `n_sim` and `seed` in the help pages of `pmed()`; `PmedResult` diagnostics; "Choosing a confidence interval" (the warning about `n_sim` noise becomes history, with the S2 results), the cookbook, troubleshooting and
introduction articles; `CLAUDE.md`. The manuscript is not edited.

## 11. Out of scope

Coverage tests in the package; exact values for models that `pmed()` does not accept (#193 needs its own rule); changes to MBCO or parallel limits (#248); converting residual SDs; plots (#195).

## 12. Success criteria

1. Every exact value matches its oracle to 1e-8, and each wrong version in section 8 fails.
2. For one mediator with the plug-in or a bootstrap, `evaluator = "simulate"` is identical to 0.8.0 apart from section 6 and the diagnostics. `"mbco"` and several mediators are identical without the argument.
3. No exact path simulates outcome pairs to evaluate P_med.
4. The author has seen S2 before the release.

## Review log

- Rev 1, 2026-12-26: written after the Codex review of the plan.
- Rev 2, 2026-12-26: three independent reviews (mathematics, code, tests and study), each finding then reproduced by another reviewer. All three: ready with changes; no blocker. The binary-mediator formula was derived again without the spec and agrees
  with simulation of 4e6 pairs (largest |z| 1.36 in 8 runs). 23 findings confirmed, several of them twice; all applied. The larger ones: a random-number test that could not pass; S1's generator would have made the wrong model for new cells; `"simulate"` was promised for
  methods that refuse it; no plan for the existing tests; section 5 understated how often conclusions change; a P_med at the fit that is not finite had no rule.
