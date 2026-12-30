# SPEC: probmed 0.12.0, limits for parallel MBCO that do not miss (#248)

Status: rev 3. **Approved by the author on 2026-12-30,** with the recommended decisions 1 to 3. The author accepted the repaired method on 2026-12-30. History: `tasks/NOTES-248-method-search-2026-12-27.md`. Codex reviewed rev 1 (NOT READY, 12 findings); see the review log.

## Problem

With several mediators, `method = "mbco"` finds its limits with a local solver from a few starts. It can miss the right one, so a limit can be too narrow although its status is `"ok"`. The natural indirect effect (NIE) therefore gets no interval, and every result carries a note.

In 78 simulated data sets (2 or 3 mediators, 30 to 300 rows, 95%), 0.11.1 compared with the prototype. A difference is that of the worse limit, as a share of the new interval's width, where both give one:

| | 0.11.1 | New |
|---|---:|---:|
| P_med interval missing | 2 | 1 |
| Indirect-effect interval missing | 10 | 0 |
| data sets whose P_med limits differ by more than 1e-4 of the width | 37 of 75 | |
| largest difference | 6% of the width | |
| seconds for both intervals, median (largest) | 8.4 (19.5) | 0.25 (6.6) |

## What a reported limit means

- **In exact arithmetic it is proved:** an accepted value attains the limit, and no accepted value lies beyond it by more than 1e-4 of the interval width.
- **On a computer it is tested, not proved.** A limit is reported only when the likelihood ratio at it, computed again from the original data, is within 1e-5 of the cutoff (relative), and the estimated error of the limit is at most 1e-4 of the width. The allowances for rounding are estimates.
- Otherwise both limits of that interval are `NA`, with a reason. One limit is never reported alone.
- **It says nothing about coverage.** The interval stays the same likelihood-ratio interval, with independent mediator residuals.

## Changes

1. **New search** in `R/mbco-parallel-limits.R`, ported from the prototype `method4e.R` with new names only. It replaces the outward scan and its solver, which are removed. Needs nloptr, as today. Uses no random numbers.
2. **Search limit: 3,000 steps per limit** (the prototype had 1,000). A step is one range examined, the first included; the split under way is finished. A count, not a time, so a faster computer gives no other result. See "Search limit".
3. **The NIE gets its interval back:** the limits of the indirect effect times the contrast, as with one mediator; for a negative contrast the two change places. Its reason, when missing, is that of the indirect effect, not of P_med. The coefficient product is then no longer printed a second time when the contrast is 1.
4. **The estimate does not change.** It uses the residual variances of `lm()`, the limits those of maximum likelihood, as today. So the estimate can lie outside its interval at very low levels: it does at 1% in one example. It did not in 3,300 data sets with levels .5 to .999. The help says so.
5. **Diagnostics.** `diagnostics$pmed` and `diagnostics$ie` hold what one mediator has for the indirect effect (`bounds`, `endpoint_status`, `status`, `verified`, `components`, `reason`), and new `code`, `cells` and `certified`.
   - `status` is `"ok"` or `"failed"`, `endpoint_status` `"root"` or `"failed"`; `verified` is `TRUE` exactly when the status is `"ok"`. `"truncated"`, `"profile_failure"` and `"root_check_failed"` no longer occur here.
   - `certified = TRUE` marks a result of the new method, also when it failed. `code` is a fixed word for the reason; `reason` is the text shown.
   - P_med and the indirect effect are independent: one can be missing alone. `converged` follows P_med.
   - A P_med limit can round to exactly 0 or 1 when the checks allow it. Limits beyond 0.0001 and 0.9999, where the old search stopped, are now found.
6. **Messages.** `print()` and `summary()` give the reason of a missing P_med interval and name a bootstrap as the alternative; so does the warning of `confint()` and `as.data.frame()`. The reasons, in plain words:
   - the search did not finish within its limit
   - the predictors are too nearly dependent for accurate limits
   - the result is too close to 0 or 1, or its interval too narrow, for the computer's precision
   - a variable, or the contrast, has values that are too large or too small (outside 1e-60 to 1e60)
   - the original data, or the fit of `lm()`, did not confirm the limits
   - no accepted value beyond the estimate was found, or an internal error (with its text)
7. **The #248 note goes away for new results.** Results without `certified` (saved by 0.11.1 or earlier) keep it, in `print()`, `confint()` and `as.data.frame()`, and their NIE stays without an interval. The rule applies to parallel MBCO only.
8. **A new warning about correlated residuals, all methods with several mediators.** Besides the P_med estimate, `pmed()` compares the standard error of the indirect effect with and without the observed correlations, and warns when it would be more than 5% larger. It says that the interval is probably too narrow and names `"nonparametric_bootstrap"` as better for the NIE. No number changes. The 5% is to be checked in the build: how often it warns when the residuals are independent.
9. **Texts.** NEWS: rerun parallel `"mbco"` results; limits change, the estimate does not. Help of `pmed()` and `PmedResult`, the articles on parallel mediation and on choosing an interval, `CLAUDE.md`, `.STATUS`. The derivation goes to `tasks/DERIVATION-parallel-mbco.md`.

One mediator, the other methods and all estimates keep their numbers; the other methods with several mediators can give the new warning.

## For the builder

- **Input:** all checks before the search stay (Gaussian only, products, transformed terms, refit agreement, contrast not 0). The search gets `prep$X`, `prep$M` in mediator order, `prep$Y`, `prep$Dm_list`, `prep$Dy` and `prep$delta`: numeric columns with the intercept first and, in `Dy`, the treatment second. This order is checked, and a violation is an error. Factor treatments behave as today.
- **Removed:** `.mbco_scan_offsets()`, `.mbco_invert_checked()`, `.mbco_parallel_optim_best()`, `.mbco_parallel_starts()` and the two constrained fits, with their help pages. The constrained fits move to a test helper. Kept: `.mbco_prep_parallel()`, `.mbco_parallel_ll()`, `.qr_sse()`, and everything one mediator uses.
- **Tests that use them:** `test-pmed-parallel.R` (about 20 places), `test-refit-rng.R` (the starts), `test-nie.R`, `test-result-methods.R`.
- **Texts beyond the list in 9:** `troubleshooting.qmd` (statuses per endpoint), help of `confint()` and `as.data.frame()`.
- `scripts/compare-builds.R` reports changed and lost fields always; the expected differences of parallel `"mbco"` are listed in the release plan, and any other is a fault.
- The derivation is corrected before it goes in: its section 3.4 describes a refinement that the code does not have, its checks use other numbers, and its statement on convergence is a heuristic.

## Search limit

- **The 985 intervals that 1,000 steps did not find:** 3,000 steps find 351 and 10,000 find 393. The rest are nearly all samples of 10 rows or fewer. With 3,000 steps a search that fails took 15 s (median) to 45 s, with 13 running at once.
- **Many mediators, two sets of simulated data.** Ours (26 data sets each, 6 to 10 mediators, 100 to 1,000 rows): 1,000 steps missed at most 3 of 26, and 10,000 missed none, in at most 4 s. Codex's (12 each) were harder; P_med intervals missing:

  | Mediators | 3,000 steps | 5,000 | 10,000 |
  |---:|---:|---:|---:|
  | 7 | 0 | 0 | 0 |
  | 8 | 1 | 0 | 0 |
  | 9 | 4 | 0 | 0 |
  | 10 | 10 | 6 | 0 |

  The indirect effect was always found.

## Statistical properties

**The mathematics of the limits.** With the variances profiled out, the likelihood ratio rises along every ray from the estimate, and for fixed paths it is convex in the log variances. So the accepted set is connected, the accepted values form one interval, and its two ends describe it completely. There are no gaps to miss.

**Coverage of the 95% intervals** (new method, 1,495 data sets per cell, simulation error about 0.6 points; NIE / P_med):

| Mediators, rows | Residuals independent, no effect | independent, effect | correlated .5, effect |
|---|---:|---:|---:|
| 2, 30 | 99.3 / 99.3 | 95.2 / 96.0 | 92.0 / 91.8 |
| 2, 100 | 99.9 / 99.9 | 96.2 / 95.9 | 90.0 / 89.3 |
| 4, 30 | 99.1 / 99.1 | 94.0 / 94.8 | 86.0 / 86.0 |
| 4, 100 | 99.5 / 99.5 | 95.0 / 95.0 | **80.5 / 73.3** |

- Right model: close to 95%, and conservative when all paths are 0, as with one mediator. More than 4 mediators were not simulated.
- **Correlated mediator residuals: too narrow, and more search does not help.** The model assumes independence.

**Every method has this problem, not only MBCO** (100 rows, 1,001 data sets per row; NIE / P_med):

| Mediators, correlation, true effect | Default bootstrap | Nonparametric bootstrap | MBCO | `pmed()` warned |
|---|---:|---:|---:|---:|
| 2, .3, none (a = 0) | 92 / 92 | 94 / 94 | 91 / 91 | 0% |
| 4, .5, none (a = 0) | 83 / 83 | 95 / 95 | 81 / 81 | 36% |
| 4, .5, yes | 83 / 76 | 94 / 90 | 81 / 74 | 98% |
| 4, 0, none (a = 0) | 96 / 96 | 96 / 96 | 96 / 96 | 0% |

(Corrected in the build. The table in rev 3 reused the same 77 data sets, because `pmed(seed = )` resets the random numbers; these are 1,001 different ones. The conclusions are the same.)

- With no true effect the default method finds one in 8% to 17% of these data sets instead of 5%, mostly without a warning. The present warning looks at the P_med estimate, which hardly moves in this case; the width of the interval does.
- Two causes: the `a` paths are treated as independent across mediators, and P_med leaves the correlation out of its variance. The nonparametric bootstrap avoids the first only.

## Evidence for the method

- Judge, on the version before the rule on sizes, which touches none of its data: 71,798 `ok` limits in 18,732 data sets (2 to 7 mediators), none found wrong, largest error 1.1e-6 of the width. Limits moved inward by 2e-4 were caught in 99.8%. For 134 limits it could not confirm that they are not too narrow.
- Longer search, up to 10,000 steps: the 932 data sets that needed more than 1,000 steps gave 2,434 `ok` limits, none found wrong, largest error 1.1e-6; 13 could not be confirmed as not too narrow.
- Neon found a gap in the arithmetic of the bound; Codex found 13 wrong limits in two versions, all with units near 1e-162 or 1e±308. All are repaired. Codex on the final version: PASS, 516 limits, largest error 4e-6.
- Missing intervals, ordinary data: about 0%. Hard data: 6% (indirect effect) and 8% (P_med) with 1,000 steps.

## Tests, written first

- **The new warning:** it fires for 4 mediators with correlation .5 and `a = 0`, where today's mostly does not, and in every method; rarely with independent residuals.
- **The bound never rules out a known accepted point:** random cells, and the constructed cells that broke the version before the repair.
- **The bound against high precision** (Rmpfr values stored as a fixture), with narrow ranges.
- **Each check called directly** with data that must trip it, and its `code`. Where a wrong limit is known without the check (Codex's 17 endpoints, near-copy chains, P_med near 1e-308), the full call must give no wrong limit.
- **Saved exact limits** for about 30 data sets: within 1e-4 of the width, the promise; and within 1e-6 as a regression check on Linux and Windows. The same limits moved inward by 2e-4 must fail (positive control).
- **The old constrained solver as a second opinion only:** it can miss, and its present tolerance of 0.05 would pass a limit that is 2e-4 off. Where it is used, the tolerance is one that the moved limits fail.
- Same limits, compared as numbers, in other units, with mediators and covariates in another order, with different covariates per equation, and with the contrast reversed. `set.seed()` and draws are mocked to show that the search uses no random numbers.
- NIE interval equals the contrast times the indirect-effect limits, for a negative contrast too. All four combinations of P_med and indirect effect found or missing, through `print()`, `summary()`, `confint()` for one and both effects, and `as.data.frame()`.
- Results saved by 0.7.1, 0.7.6, 0.8.0 and a new fixture of 0.11.1, each through the same functions, as before, with the same warnings.
- Tests of the removed search go; tests of behavior stay, and first check that the field they read exists.

## Not included

- **The repair for correlated residuals** (coefficients drawn with the covariance of the `a` paths across mediators, and P_med with the residual covariance). It changes default results and the estimate, so it needs a spec of its own. Recommended next. MBCO with a free residual covariance would be a new method.
- Compiled code, an argument for the search limit, a looser tolerance. Coverage simulations beyond those above, which are not rerun in tests.
- Parallel models with `X:M` (they stop today).

## Build and release

One builder, tests first; then Codex reviews the port against the prototype. Suite with CRAN S7, medfit 0.30.0 and 0.21.3; `rcmdcheck`; Linux and Windows. Pull request into `dev`. The release waits for the author's word, and #248 is closed with it.

## Decisions for the author

1. **Search limit of 3,000 steps** (recommended), or 1,000 (faster, more missing intervals), or 10,000 (P_med with 9 or 10 mediators too, but a tiny sample can take a minute or more to end without limits).
2. **Keep the estimate as it is** (recommended), or use maximum likelihood variances as with one mediator, which changes P_med estimates slightly.
3. **The new warning (change 8) in this release and the repair in the next spec** (recommended), or the repair first, before #248.

## Review log

**Codex (astra 6.3, medium) on rev 1: NOT READY,** 3 blockers, 8 major, 1 minor. All accepted: the guarantee said more than the code does; the derivation has a section the code lacks; the independent check could not have caught a small error; the interface, the diagnostics, the NIE rules, saved results, the removals and several tests were not specified. Checked here: at level 1% the estimate can lie outside its interval; with a contrast of 40 the example's P_med interval is withheld because it is too close to 1. Revs 2 and 3 have not been reviewed again.

Scripts and results: `_agents_workspace/mbco-parallel-248/m0/v4/` (not in git), with the measurements of this spec in `m1/`.

## Built, 2026-12-30

- **The port gives the prototype's limits bit for bit:** 4,466 searches, no difference.
- **The computed bound was compared with its exact value** (400 bits) in 120 ranges from real searches: never above it, and short by at most 3e-11 of the cutoff.
- **The new warning** needs both a standard error more than 5% larger and more added variance than chance gives (2.33 standard deviations), because chance correlations alone passed 5% in up to 20% of data sets with independent residuals. With both it warned in at most 1.7% of those, in 74% to 100% of data sets with correlation .3 to .5 and 100 or more rows, and in 20% to 93% with 30 rows (520 data sets each).
- It appears for `"parametric_bootstrap"` and `"mbco"`, not for all methods as change 8 says: the nonparametric bootstrap resamples the mediators together, and the plug-in has no interval.
- `code` has two more values than the messages of change 6 list: `no_residual` and `data`.
- **Review of the code by Codex (astra 6.3, medium): FAIL, 3 major and 7 minor, all fixed with tests.** No wrong limit. The three majors were in the new warning: it warned about a lavaan fit whose draws already hold the residual covariances, it depended on the kind of extract with `"mbco"`, and with many covariates it took chance correlations for real ones. Minor: units, missing entries, no contrast, no interval, a wrong column order that gave a failed interval instead of an error, two tests that could not fail, and wording that promised more than the numerics give.
- **Recheck by Codex: FAIL, 2 major and 4 minor, all in the new warning and its texts, all fixed with tests.** With a lavaan fit that estimates some of the residual covariances the check counted those too; with very different covariates per equation the correlation of the residuals understates that of the errors.
- **Second recheck by Codex: FAIL, 1 new major and 1 partly fixed,** again only in the warning: lavaan fits with a residual covariance fixed by hand, and the dependence between correlations beside an estimated one. Both fixed with tests; not reviewed a fourth time. Left as it is: the test that no random numbers are used reads the code of the search and its callers, and would not see a generator hidden in a new wrapper.
- Final warning rates: at most 1.5% with independent residuals; 73% to 100% with correlation .3 to .5 and 100 or more rows; 17% to 92% with 30 rows.
