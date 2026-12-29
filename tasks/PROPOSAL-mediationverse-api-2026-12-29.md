# Proposal: one API standard for the mediationverse

Status: **the author approved the ten rules on 2026-12-29, for new functions and arguments.** Changes to existing code are cut to two (see "Changes per package"), and each still needs the author's yes for that repository. medfit's session answered every point on 2026-12-29 and its changes are included; these are its views, not decisions. Codex and Neon then reviewed the text and failed it; the corrections are included and listed at the end. No code, and nothing changed in any other repository.

## Summary

The packages mostly agree already, because medfit sets the pattern. The proposal is to write that pattern down, use it for everything new, and fix one real defect.

- **Fix now:** after `library(RMediation)`, `tidy()` fails on medfit objects, because RMediation exports its own `tidy()`.
- **Cheap additions:** `tidy()`, `glance()` and `nie()` for probmed results.
- **For new functions and arguments:** one name for each idea.
- **Existing arguments:** few renames, and none in RMediation's older functions, because even an added argument can break calls.
- **Not proposed:** renaming classes, medrobust's `exposure`, or moving code between packages.

## What was checked

The `dev` branches on 2026-12-29: medfit 0.29.0.9000, probmed 0.10.1.9000, RMediation 1.13.0, medrobust 0.5.0.9000, medsim 0.7.0, missingmed 0.13.0.9000, mediationverse 0.5.2.9000. Signatures, classes and methods were read from the source of all seven. medfit, probmed, RMediation, medrobust and missingmed were also installed together; the first three were run on one small data set.
On CRAN: medfit (0.21.3) and RMediation (1.11.3). Not on CRAN: the other packages checked, probmed, medrobust, medsim and missingmed.

The written standard is out of date. `mediation-planning/specs/API-CONTRACTS.md` (December 2025) names `probmed::compute_pmed()`, which does not exist, and the property `n`, which is `n_obs`. It leaves out missingmed and medsim.

## Where they differ

| Idea | medfit | probmed | RMediation | medrobust | missingmed | medsim |
|---|---|---|---|---|---|---|
| treatment | `treatment` | `treatment` | labels in objects | `exposure` | `treatment` | set by the scenario |
| covariates | `covariates` or formula | formula | | `confounders` | formula | `covars` |
| level, estimating | `ci_level` | `ci_level` | `level`, `alpha` | `confidence_level`, `level` | `conf_level`, `level` | `ci_level`, `level`, `alpha` |
| level, `confint()` | `level` | `level` | `level` | none | none | |
| draws | `n_boot` | `n_boot`, `n_sim` | `n.mc`, `R` | `n_boot`; `bootstrap_reps` and `ci_n_boot`, two different counts | `n.mc` | `n_boot`, `B` |
| default seed | `NULL` | `NULL` | no `seed` argument in the functions that draw | `NULL`; 12345 in `power_analysis()`; none in `bound_ne()` | `NULL`, which then means the imputation's seed or a fixed one; none in `infer()` | 12345 in `medsim_config()`, 1 in two methods |
| bootstrap names | `parametric` | `parametric_bootstrap`, `model_bootstrap` | `parametric`, `semi` in `mbco()` | | | |
| contrast | per unit | `x_ref`, `x_value` | per unit | | per unit; `treatment_level` is the level held in an `X:M` model | |
| cores | `ncores` | | | `n_cores` | | `n_cores` |
| results as a table | `tidy()`, `glance()`, not exported | `as.data.frame()` | list; `as.data.frame()` for one class | `as.data.frame()` | `tidy()` | |
| deprecation | lifecycle | none yet | none found | none found | lifecycle | plain `warning()` for one argument |

## The standard

The rules hold for new functions and arguments. Existing ones change only where the table of changes says so.

| # | Rule | medfit |
|---|---|---|
| 1 | Arguments: `treatment`, `mediator`, `outcome`, `data`; `covariates` where a function takes them by name. **Exception:** medrobust keeps `exposure` and `confounders`, the words of its field. | agrees, added the part on `covariates` |
| 2 | Interval level: `ci_level` in functions that estimate, `level` in `confint()` and `ci()`. In `tidy()`: `conf_int = FALSE`, `conf_level = 0.95`; broom's `conf.int` and `conf.level` are accepted or named in a message, never ignored. No new `alpha` for an interval; a test's significance level may stay `alpha`. | agrees, added the switch |
| 3 | Draws: `n_boot` for a bootstrap, `n_mc` for Monte Carlo. Two counts that mean different things keep two names. Every function that draws has `seed = NULL`, and the help says what `NULL` does. Parallel workers: `n_cores`. | agrees; `n_cores` was added later |
| 4 | Bootstrap names: `"parametric"`, `"nonparametric"`. probmed's long names stay valid for good, and `"plugin"` (no interval), `"model_bootstrap"` and `"mbco"` have no short form. | agrees |
| 5 | A package that needs a treatment contrast calls it `x_ref`, `x_value`. medfit's effects stay per unit; a contrast there is a separate design question. An `nie()` method for a result with a contrast says in its output that the effect is for that contrast. | changed: not in `nie()` and its relatives |
| 6 | A **classed** result with an estimate and an interval has `confint()` and `tidy()`; functions that return a plain list stay as they are. Bounds of a partially identified effect are not an estimate with a standard error and get their own columns: `bound_low`, `bound_high`, and `conf_low`, `conf_high` when asked for. `tidy()` gives `term`, `estimate`, `std_error` (`NA` where the result has only an interval, as in probmed), and `conf_low`, `conf_high` when intervals are asked for. `as.data.frame()` is not part of the standard; existing ones stay. | agrees, added the condition |
| 7 | `tidy()` and `glance()` come from the generics package (broom's `tidy()` is the same function). No package defines its own; a package that has methods re-exports the generic, so that `library(medfit); tidy(fit)` works. `nie()`, `nde()`, `te()`, `pm()`, `paths()` are medfit's; other packages add methods. | agrees: "most important of all" |
| 8 | **New** condition classes: `<package>_error_<what>`, `<package>_warning_<what>`, `<package>_message_<what>`. Existing classes are never removed, because users catch them; a new name may be added beside them. | agrees for new names only |
| 9 | Deprecation with lifecycle. The old name works, with a warning, for two minor releases and two months, whichever is longer, and for at least one CRAN release if it is on CRAN. Exceptions: a fix of a wrong result ships at once with a NEWS note; an API marked experimental may change without the period. | agrees, added the two months and the exceptions |
| 10 | The standard is tested, against released and `dev` versions: `mediationverse_sitrep(contracts = TRUE)` covers each package, and each package keeps its own contract test. A check for a package is switched on only when that package has made its change. | agrees; the last part was added later |

**What the contract must not promise** (from medfit)
- That seeded draws are the same on every computer, or stay the same between versions. medfit may change how it draws once more.
- That covariances between mediator equations are 0. They may be filled in later.
- That an object has every property. Readers must accept missing and unknown properties, also in objects saved by older versions.

**Names and columns** in snake_case, as medfit chose in 0.9.0. This differs from broom (`std.error`, `conf.low`) on purpose.
**Random numbers:** with `seed` given, medfit and probmed both change the caller's random-number state. medfit found no sign that this was deliberate, and agrees to document it and keep it; a change would alter users' later draws.
**Classes.** New result classes are S7. Existing classes stay as they are, also S3 classes in medsim and mediationverse and medrobust's lower-case names: renaming breaks saved objects and gains little.

## Who owns what

| Part | Owner |
|---|---|
| Extraction, fitting, the shared classes, `nie()` and its relatives | medfit |
| P_med, its refit and separation checks, the draw from the design | probmed; the draw may move once the author decides on medfit's spec |
| Product distribution, MBCO tests, Monte Carlo limits | RMediation |
| Pooling over imputations | missingmed |
| Bounds under misclassification | medrobust |
| Simulation | medsim |
| The contract test | mediationverse |

## Changes per package

**Decided with the approval, 2026-12-29:** of the table below only these two go ahead, each after the author's yes for its repository:

1. RMediation re-exports `tidy()` from generics. Checked again with medfit 0.30.0: `tidy()` still fails on medfit objects once RMediation is loaded. It goes into the next CRAN release that is planned anyway.
2. medfit exports `tidy()` and `glance()`.

The rest waits: new default seeds in medrobust and medsim (results that repeat today would stop repeating; the help text is to say what the default does), medfit's `tidy()` ignoring `conf_int = FALSE` (next release that may break code), and `tidy()` or `confint()` for other packages (when that package is worked on).

Adding an argument is not always harmless. R matches abbreviated names, so `medci(n = 1e4)`, which means `n.mc` today, would stop if `n_mc` were added beside it. A new argument in front of others shifts calls by position. And `level` is `1 - alpha`, so a value cannot simply be copied. Therefore: a new name goes **after `...`** or, without `...`, last; both spellings in one call stop; and abbreviated and positional calls are tested before and after.

| Package | Change | Breaks code? |
|---|---|---|
| RMediation | re-export `tidy()` from generics (rule 7) | Not found. Tried in a scratch copy: `tidy()` then works on medfit objects, and on `logLik` as today. It adds generics to the imports, and its `logLik` method becomes visible to every package that uses `tidy()` |
| | `seed` after `...` in `ci_mediation_data()` and `ci_serial_mediation_data()` | No |
| | `medci()`, `pMC()`, `qMC()`, `ci()` and the distribution functions keep `n.mc` and `alpha` | No change |
| medfit | re-export `tidy()` and `glance()`; `tidy()` of a bootstrap result ignores `conf_int = FALSE` today | The export: no. The second: the columns would change, so it needs a deprecation |
| probmed | `tidy()`, `glance()` for `PmedResult`; `nie()` for it, also for results saved before 0.8.0 | No |
| | short bootstrap names in the help; the long ones stay | No |
| | new condition classes get the kind; existing ones stay | No |
| medrobust | `seed = NULL` in `power_analysis()` | Results without a seed would no longer repeat; NEWS note |
| | `tidy()` with the columns for bounds | No |
| missingmed | `confint()` for its pooled results; the help states what `seed = NULL` does | No |
| medsim | `seed = NULL` instead of 1 in two methods | As for medrobust; other projects install its `dev`, so it reaches them on push |
| mediationverse | contract checks, package by package | No |

## Order

1. **RMediation's `tidy()`**, with tests for both orders of loading. It is the one defect found that stops working code today.
2. **probmed 0.11.0:** only rule 8 for its new stops. Piece C is not delayed.
3. **The written standard** replaces `API-CONTRACTS.md`.
4. **medfit's and probmed's `tidy()`, `glance()` and `nie()`** in their next minor releases.
5. **The other changes**, each in its package's next minor release, with its contract check switched on at the same time.

## Decisions for the author

1. Approve the ten rules, for new functions and arguments? **Yes, 2026-12-29.**
2. Who edits the other repositories: a session per package, after your yes for each.

`exposure` in medrobust stays. An earlier version recommended renaming it; both reviewers disagreed, because `misclassified_variable = "exposure"` would then stand beside `treatment` in one call, and epidemiologists expect the word.

## Review log

- **medfit, 2026-12-29:** agreed with the direction, changed rules 1, 2, 5, 6, 8, 9 and 10, and named what the contract must not promise.
- **Codex (astra 6.3, medium) and Neon (xhigh, source text only), 2026-12-29: FAIL.** Confirmed in the code and corrected: added arguments break abbreviated calls; `level` is not `alpha`; medrobust's two counts of draws are different; plain lists and bounds do not fit rule 6; `tidy()` is not exported by medfit and ignores its switch for bootstrap results; several cells on seeds, contrasts and bootstrap names; the contract test would have failed before the packages changed.
- Not adopted (Neon): one order of arguments, one name for `engine_args` and `fit_args`, and one MBCO entry point. They would change many existing calls for little gain.
- **Fable, 2026-12-29:** rules 4 and 6 did not fit probmed's method names and its results without a standard error; corrected. missingmed re-exports `tidy()` from broom, which is the same function with a heavier dependency; moving it to generics is optional.
