# SPEC: one `tidy()` for RMediation, medfit and broom

Status: rev 4, corrected after the second review. **Approved by the author on 2026-12-29.** Part A is built in a session of its own in the RMediation repository (brief: `BRIEF-rmediation-1.13.1-2026-12-29.md`), not started yet; part B is passed to medfit's session only after the author is asked. Decisions: `GRILL-tidy-generics-2026-12-29.md`. Rule 7 of `PROPOSAL-mediationverse-api-2026-12-29.md`. **No code in either repository before approval.**

Part A goes to RMediation now, part B to medfit with its next release. **A comes first, also on CRAN (decision 6): no medfit with part B is submitted to CRAN before RMediation 1.13.1 or later is there.** The reason: once medfit exports the shared `tidy()`, attaching it after an RMediation without part A makes `tidy(logLik(fit))` fail, as attaching broom does today.

## Problem

**A. RMediation defines its own `tidy()`.** It hides the one that broom and medfit use, and the other way round. On CRAN since 1.5.0. With RMediation 1.11.3 (CRAN) and 1.13.0:

| Attached with `library()`, in this order | `tidy()` of an `lm()` | of a medfit fit | of a `logLik()` |
|---|---|---|---|
| RMediation | fails | fails | works |
| broom, RMediation | **fails** | fails | works |
| RMediation, broom | works | works | **fails** |

`tidy()` of an `lm()` needs broom in any case, because broom holds that method. So after part A the first row still fails for `lm()`, and works for medfit fits.

**B. medfit has methods but does not export the function,** so `library(medfit); tidy(fit)` fails with "could not find function". And its method for a `BootstrapResult` ignores every argument. With

```r
b <- medfit::BootstrapResult(estimate = 50, ci_lower = 2.5, ci_upper = 97.5, ci_level = 0.95,
                             boot_estimates = as.numeric(0:100), n_boot = 101L, method = "parametric", call = NULL)
```

| Call | Gives | Right |
|---|---|---|
| `tidy(b, conf_int = TRUE, conf_level = 0.90)` | 2.5, 97.5, no message | 5, 95, as `confint(b, level = 0.90)` |
| `tidy(b, conf_int = FALSE)` | with limits | without |
| `tidy(b, conf_levl = 0.90)`, a typo | 2.5, 97.5, no message | a warning that names the argument |

For a fit, `tidy(fit, conf_level = 0.90)` without `conf_int = TRUE` gives no limits, and the same typo with `conf_int = TRUE` gives 95% limits without a message.

## Part A: RMediation 1.13.1

- `DESCRIPTION`: `Imports: generics`; it needs only `methods`. `Suggests: broom`, for the tests. This takes back a choice in RMediation's own dependency reduction (its NEWS, "Own tidy generic"); NEWS says why.
- `R/RMediation.R`: the own generic goes. A documented `NULL` with `@name tidy`, `@importFrom generics tidy`, `@export tidy` keeps the help page `tidy`, with an example that runs. Not `tidy <- generics::tidy`: the import is the usual way, and `R CMD check` and pkgdown know it.
- `tidy.logLik()` does not change. Its registration moves to the shared generic, so `broom::tidy(logLik(fit))` also works once RMediation is loaded, and gives a data frame.
- NEWS, first line: `tidy()` works again on `lm()` fits and medfit results after `library(RMediation)`; this affected all versions from 1.5.0, including 1.11.3 on CRAN.
- Nothing else changes: no number, no other export.

**Tests, written first.** An attached package can only be tested in a fresh R process:
1. Eleven orders, each in its own `Rscript`: RMediation alone; broom and RMediation in both orders; medfit and RMediation in both orders; all three in all six orders. Each runs `tidy()` of an `lm()` (only with broom), a medfit fit (only with medfit) and a `logLik()`. An order is skipped only when its optional package is missing.
   Which RMediation the process loads: under `R CMD check`, the one being checked, from its library. Under `devtools::test()`, a copy installed from the source tree into a temporary library; if that installation fails, the test fails. The process first checks that it loaded RMediation from that place.
2. `identical(RMediation::tidy, generics::tidy)`.
3. The existing test of `tidy(logLik())` stays as it is; new: `generics::tidy(logLik(fit))` gives the same data frame. It fails today.
4. The test of an unknown class in `test-tidy-generic.R` expects the words "no applicable method". Once broom is loaded, also unattached, broom's default method stops with other words. So this test moves into fresh processes: without broom it expects those words, with broom an error that names the class. No test loads broom into the main test process.

**Checked in a scratch copy of `dev` d2350d1, macOS, R 4.6.2:** all eleven orders work (Codex); the suite gives 3,932 passed, 0 failed, 1 skipped, the same as without the change (broom not loaded), with medfit 0.30.0, and 3,888 passed, 0 failed, 2 skipped with medfit 0.21.3 from CRAN; `R CMD check` without tests and articles: Status OK. Not checked: R 4.1, the site build.

**Build.** A session in the RMediation repository, by that repository's rules and scripts, up to the GitHub release 1.13.1 when all checks are green and an adversarial review of the code is clean. No CRAN submission.

## Part B: medfit, with its next release

1. `tidy` and `glance` are exported again from generics, through roxygen, with help aliases. The text of `methods-tidy.R` that sends readers to generics changes. No conflict with broom: it is the same function.
2. `tidy()` of a `BootstrapResult`:

| The user writes | Limits |
|---|---|
| nothing | exactly as today, from `.bootstrap_fiml_interval()`: the stored limits, no warning, also for `"plugin"`, withheld FIML and results without a stored level |
| `conf_int = FALSE`, with or without `conf_level` | no `conf_low` and `conf_high`; no interval is computed, so no warning |
| `conf_level`, with or without `conf_int = TRUE` | those of the result's own `confint(level = )`, with its warnings: `NA` with a warning for `"plugin"`, `NA` without one for withheld FIML, also when limits are stored |
| `conf_int = TRUE` alone | as with nothing |

   A stored level of `NA` is never passed on: `confint()` stops there. `std_error` never changes.
3. `tidy()` of the other nine classes (the eight `*MediationData` classes and `SEMFit`): a written `conf_level` turns the limits on, unless `conf_int = FALSE` is also written (decision 8). With nothing written, no limits, as today. The limits are those that `conf_int = TRUE` with that level gives today, and refusals such as the one for FIML stay. This differs from broom, where `conf.level` alone does nothing; help and NEWS say so.
   **"Written"** is decided in each class's own function with `missing()`, after the old names were renamed and before a default is passed on. So positions, `conf.level`, and shortened names such as `conf_lev`, which R completes today, all count.
4. **Values, for all ten classes.** `conf_level = NULL` counts as not written, so a wrapper can say "no wish". Any other written level must be one number from 0 to 1, as `confint()` of a bootstrap result and `tidy()` of a `SEMFit` demand today; otherwise `tidy()` stops, also with `conf_int = FALSE`. `conf_int` must be `TRUE` or `FALSE`. Today, on a fit with `conf_int = TRUE`, `-0.5` gives lower and upper limits swapped, `95` gives `NaN`, and `NA` gives `NA`.
5. **Unknown arguments, for all ten classes (decision 7).** Known are `type`, `conf_int`, `conf_level` and the two old names. `BootstrapResult` gets the same three arguments in its signature; it accepts `type` and ignores it, because the shared help page lists it. Everything left in `...`, named or not, gives one warning that names it (class `medfit_warning_*`, by rule 8), without evaluating it. The result comes back as before. `glance()` does not change.
   An old and a new name of the same argument in one call, such as `conf.level` with `conf_level`, stop with a clear message (class `medfit_error_*`), before the deprecation warning. Today a fit stops with R's "matched by multiple actual arguments", and a bootstrap result ignores both.
6. Help: the default differs between bootstrap results and fits, and why. NEWS: rerun tables made with `tidy()` and another level than the stored one.

**Tests, written first:** each row of the table with `b`, with a nonparametric result, a stored level other than 0.95, a missing stored level (stored limits 10 and 90 must stay), `"plugin"` and withheld FIML; for one object of each of the ten classes, the level alone, with `TRUE`, with `FALSE`, as `NULL`, by position, shortened (`conf_lev`) and equal to the default (`.95`), against today's limits; the values of item 4; one unknown named and one unknown unnamed argument, which warn once and are not evaluated; the old names give only the deprecation warning, the new ones none; old with new gives the new error by its class; `tidy(b, type = "all")` gives no warning. Export of `tidy` and `glance`: `getNamespaceExports("medfit")`, identity with generics, and fresh processes with medfit alone and with broom in both orders. Inside the package's own test environment the functions are found today already, so tests there prove nothing. `Suggests: broom`.

**Exception to rule 9.** A wrong result without a message is fixed at once by that rule. The author decided that this one waits for the next release. Until then `confint(level = )` is right.

**Build.** By medfit's session, which picks the release. Nothing starts there before the author's word in that repository.

## Not included

`tidy()` for `PmedResult` or RMediation's own classes; medfit's method being registered for every S7 object (others get "not implemented for this S7 object type"); `confint()` of a fit, which also swaps the limits for `level = -0.5` (for medfit's session to decide); CRAN.

## Risks

- **One more dependency** in RMediation. `generics` is maintained by the r-lib team and changes rarely.
- **`logLik` belongs to base R.** RMediation's method for it becomes visible to every package that uses `tidy()`. If broom adds one, the package loaded last wins. broom 1.0.13 has none.
- **A package that registered a method for RMediation's own generic** would no longer be found. None on CRAN: only medfit names RMediation there, in `Suggests`. Methods that a user defines in a script still work.
- **RMediation's CRAN hold can delay a medfit CRAN release** (decision 6, accepted). RMediation can go first: its suite passes with medfit 0.21.3 from CRAN. A full check with that version is needed before a submission.
- **New output in medfit:** calls with a level but without `conf_int = TRUE` gain two columns, and calls with an unknown argument gain a warning (decisions 7 and 8, accepted). Packages that make tables pass arguments of their own: modelsummary 2.6.0 sends `vcov` and `coef_rename` to every `tidy()`. It hides warnings, so its users see nothing new. gtsummary passes `exponentiate`; what its users would see is not checked, because broom.helpers is not installed here.

## Review log

- **Rev 1, Codex (astra 6.3, medium, ran R) and Neon (xhigh, source text only), 2026-12-29: FAIL.** Confirmed and corrected: reuse of `confint()` everywhere would have changed today's output for results without a stored level and added a warning for `"plugin"`; withheld FIML gives no message; an existing RMediation test depends on broom not being loaded; tests of an attached package need an installed copy; tests inside medfit would have passed without the export; the parts are not independent; mixed spellings crash; no reproducible example; broom missing in `Suggests`.
- Not confirmed: problems with the help page in part A (`R CMD check` is clean).
- **Rev 3, the same reviewers, 2026-12-29.** Part A: Codex PASS (all eleven orders run), Neon FAIL, on two tests only. Part B: both FAIL. Confirmed and corrected: when a level counts as written; `NULL` and invalid levels; which arguments each class knows; `type` on a bootstrap result; the old names warn already; what table packages pass; the tests of part A inside `R CMD check` and the one for an unknown class. The claim about CRAN's medfit was unchecked; the suite now ran with it.
- Not confirmed: that `SEMFit` has no interval arguments (it has both). Not taken: allowing only levels strictly between 0 and 1, because `confint()` accepts both ends today.
- Rev 4 was not reviewed again.
