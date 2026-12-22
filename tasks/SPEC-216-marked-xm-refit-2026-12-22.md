# SPEC: check marked `X:M` extracts before computing (#216)

Status: rev 3, built 2026-12-22 on `feature/216-marked-xm-refit` (probmed-reviewer reviews 1 and 2 applied; see Review record). Plan task T1 in `tasks/plan-open-issues-2026-12-22.md`.

## Problem

`.pmed_compute()` (`R/compute-core.R:30-33`) runs the refit agreement check only when the extract has
no `probmed_xm` marker. The marker is set by `.xm_as_mediation()`, which checks its own input strictly
unless the caller passes `verified = TRUE` (`R/xm-interaction.R:246-262`). A marked extract that reaches
`pmed()` through the `MediationData` method is therefore never checked. The issue's reproduction edits
`r@source_extract@estimates["y_M"]` of a formula result; `pmed(ex, method = "plugin")` returns 0.5593
(untouched result 0.5558) and the nonparametric bootstrap returns 0.5521, with no `refit_verified`
entry. Removing the marker makes the same call stop.

Ways in: an edited `@source_extract`; a marker and `probmed_design` copied onto another extract; a
marker copied onto a bare extract of a weighted fit.

## Current paths (dev `cd3cfcc`)

| Path | Converter check | `.pmed_compute()` check | Saved design |
|---|---|---|---|
| formula, additive | none (no converter) | lenient, on the saved design | yes |
| formula, `X:M` | skipped (`verified = TRUE`) | skipped (marker) | yes |
| `InteractionMediationData` method | strict, bare rebuild | skipped (marker) | no |
| `MediationData` method, unmarked | none | lenient | if copied |
| `MediationData` method, marked | none | **skipped** (the gap) | if copied |

## Design

1. **One shared strict check.** Move the converter's check and its two stop messages into a new
   internal helper in `R/xm-interaction.R`:

   ```r
   .xm_refit_stop <- function(extract) {
     chk <- .refit_agreement(extract, strict = TRUE)
     if (isFALSE(chk$status)) stop(<converter's current FALSE message, unchanged>)
     if (is.na(chk$status))   stop(<converter's current NA message, unchanged>)
     chk
   }
   ```

2. **The check runs in `.pmed_compute()`, for every marked extract.** Replace the marker gate with

   ```r
   refit <- if (!is.null(marker)) .xm_refit_stop(extract)   # first line, before .check_supported_extract()
   ...
   if (is.null(marker)) refit <- .refit_stop(.refit_agreement(extract))
   ```

   The existing diagnostics block then records `refit_verified = TRUE`, `refit_reason = NA` and
   `refit_vcov_agrees = TRUE` for every `X:M` result. `.refit_warn()` is not reached for a marked
   extract because `.xm_refit_stop()` already stops on `NA`.

3. **The converter no longer checks.** `.xm_as_mediation()` keeps its structure checks, the
   continuous-variable check and the `medfit_weights` stop, and drops its strict check and the
   `verified` argument; both callers (`R/methods-pmed.R:261` and `:411`) drop the argument. Each call
   now runs the strict check exactly once, in `.pmed_compute()`, whatever the entry point. The
   `InteractionMediationData` method gives the same stops with the same messages as before.

4. **Intercept rule on a saved design.** `.refit_equation(strict = TRUE)` returns `FALSE` ("the outcome
   model has no intercept") when an equation has no intercept (`R/refit-check.R:97-101`). The formula
   interface accepts `Y ~ 0 + X * M + C` today (probe: estimate 0.5463), and design point 2 would
   send that call through the strict check. Apply the intercept rule only when the extract has no
   saved design: with a saved design every coefficient, both residual SDs and both covariance blocks
   are compared on the design the computing methods use, so the rule adds nothing there. A bare
   `InteractionMediationData` without an intercept still stops, as now. Review 1 traced the rule:
   it began in #211 as a side effect of the `lm(reformulate())` refit, which always fits an
   intercept, and #213 (`3a506aa`) kept it explicitly. It guards nothing the saved-design comparison
   misses: weights and offsets that leave every compared number unchanged pass with or without an
   intercept and leave the estimate unchanged (0.574 both), and random weights are caught.

5. **Marked extracts must be Gaussian.** A marker copied onto a binomial-outcome `X:M` extract passes
   the strict check and returns 0.5355 (review 1). In `.pmed_compute()`, before the strict check,
   a marked extract stops unless both families are `gaussian(identity)`, and it then passes the
   converter's own `.xm_check_continuous()` (numeric mediator and outcome columns with more than two
   values, finite positive residual SDs), which runs unchanged on a `MediationData`. Review 2 showed
   that the family test alone lets through a binary mediator fitted with `lm()` (0.5275).

6. **The formula responses must be data columns.** `log(Yp) ~ X * M + C` runs through the formula
   interface on dev: the plug-in is right (0.5498), but the nonparametric bootstrap refits on raw `Yp`
   and is silently wrong (0.5274 [0.5011, 0.5715] against 0.5497 [0.5124, 0.5836]). The additive
   formula `log(Yp) ~ X + M + C` already stops at the #209 refit check, with a message that tells a
   formula user to use the formula interface. The formula method now stops first, for additive and
   `X:M` models alike, unless the left side of `formula` and of `formula_m` is a name of a column of
   `data` (`is.name(lhs) && as.character(lhs) %in% names(data)`, so a backticked name such as
   `` `my y` `` passes):
   "pmed() needs the outcome (`log(Yp)`) as a column of `data`. Add the transformed variable to
   `data` and use its name in the formula." (mediator: same wording).

### Why not keep the converter check and skip the second one

The alternative keeps the converter's check and tells `.pmed_compute()` it already ran. That signal
has to travel through `.pmed_compute()`'s arguments, and every `pmed()` method forwards `...` to it,
so `pmed(ex, <flag> = TRUE)` would forge it. A marker attribute is forgeable in the same way (this
issue). Running the check in one place removes the signal.

## Behavior changes

- A marked extract submitted to the `MediationData` method is checked strictly; an edited or
  transplanted one stops with the converter's message. This is the fix.
- `X:M` results gain `@diagnostics$refit_verified`, `refit_reason` and `refit_vcov_agrees`.
- Error order: none changes. The strict check runs first in `.pmed_compute()`, before
  `.check_supported_extract()`, which is where the converter's check ran when the extract promise
  was forced. (Rev 3 build: running it after `.check_supported_extract()` turned the `(offset)` test
  at `test-xm-interaction.R:1028` into an aliased-coefficient stop, so the check was moved first.)
- A formula with a transformed response (`log(Yp) ~ ...`) stops with its own message. For `X:M`
  this is a bug fix (the nonparametric bootstrap was wrong); for additive models only the message
  changes (it already stopped).
- Newly rejected by the same rule (review 2): `d$Y ~ ...` (the extract's outcome slot is then `d`),
  a response found in the calling environment and not in `data`, and `I(Y) ~ ...`. Under the plug-in
  and both parametric bootstraps these answer correctly today; the nonparametric bootstrap and MBCO
  already stop on them. The fix in each case is to name a column of `data`.
- Not changed: a binary factor outcome and `cbind(s, f)` already stop with their own messages before
  the response check; a numeric 0/1 outcome with `family_y = binomial()` passes.
- A marked extract with a non-Gaussian family or a non-positive SD stops.
- No estimate, draw or interval changes for a supported call. The check draws no random numbers on a
  saved design; on a bare rebuild it draws only when a term does (`I(C + 0 * rnorm(n))`, #223), and
  in the `InteractionMediationData` path it still runs before the first draw, as before.

## Acceptance criteria (from T1)

1. The issue's tampered `@source_extract` (`y_M` doubled) stops under all five methods, with the
   converter's FALSE message (not the marker guard's message, and not a later error).
2. Transplant: the marker and `probmed_design` of an unweighted formula result copied onto the bare
   extract of the same model, fitted to the identical data with non-unit weights, stops with the
   converter's refit message (not "The data have changed"); so does a marker copied onto a weighted
   bare extract with no design.
3. Exactly one strict check per call on all three entry points (formula `X:M`,
   `InteractionMediationData`, marked `MediationData`), counted by mocking `.refit_agreement()` with
   `testthat::local_mocked_bindings()` and a counter of calls with `strict = TRUE` that calls the
   original. (The helper `.xm_refit_stop()` does not exist on dev, so mocking it cannot run there;
   on dev this counter reads 0, 1 and 0, so the formula and marked `MediationData` cases fail first.)
4. Round trip: `pmed(r@source_extract)` for an untouched formula `X:M` result and for an untouched
   `InteractionMediationData` result runs and records `refit_verified = TRUE`; the formula
   no-intercept result (`Y ~ 0 + X * M + C`) also round-trips under the plug-in (MBCO already
   fails a no-intercept fit on dev).
5. Invariance against v0.7.1: install the v0.7.1 release tarball into a separate library and run, in
   separate R processes with the same seeds, the formula `X:M` call and the `InteractionMediationData`
   call under all five methods (`n_boot = 200`, `n_sim = 2000`). `estimate`, `ci_lower`, `ci_upper`,
   `boot_estimates` and `ie_estimate` are identical (`identical()`, not a tolerance). Diagnostics are
   compared separately: the only new names are the three `refit_*` fields.
6. Existing tests pass, with one planned edit: `test-xm-interaction.R:211-212` expects
   `.xm_as_mediation()` itself to stop on an outcome-only weighted fit, which only the removed strict
   check did; those two expectations call `pmed(out_w, method = "plugin")` instead.
7. A marker copied onto a binomial-outcome `X:M` extract stops, and so does a marker on a Gaussian
   `X:M` extract whose mediator is binary (`lm(Mb ~ X + C)`, `lm(Y ~ X * Mb + C)`) (design point 5).
8. `log(Yp) ~ X * M + C` and `log(Yp) ~ X + M + C` through the formula interface stop with the
   design point 6 message, as do `formula_m = log(Mp) ~ X + C`, `d$Y ~ ...` and `I(Y) ~ ...`; a
   precomputed column and a backticked column name run.

## Tests (written first, in `tests/testthat/test-refit-check.R`)

- Criteria 1 to 4 as above. Criterion 1 loops over the five methods with small `n_boot`/`n_sim`.
- Positive control for criterion 3: with the old code the marked `MediationData` path counts 0 and
  must fail the test.
- Criterion 5 runs as a one-off script (`tasks/` scratch, not in the suite) and its output goes in the
  PR body; the suite cannot install a second probmed version.

## Verification

New tests fail first; `devtools::test(filter = "refit|xm")`; the full suite with `NOT_CRAN=true` in
four parts; `rcmdcheck`; `Rscript scripts/parity-manuscript.R` (0 FAIL, 0 DRIFT); invariance script.

## Files

`R/compute-core.R`, `R/xm-interaction.R`, `R/refit-check.R` (intercept rule), `R/methods-pmed.R`
(response check; two converter calls; the formula, `pmed-InteractionMediationData` and
`pmed-MediationData` docs), `tests/testthat/test-refit-check.R`, `tests/testthat/test-xm-interaction.R`,
`NEWS.md`, regenerated `man/`.

Comments and docs that describe the converter's check or the marker gate and must change:
`R/compute-core.R:28-30`, `R/refit-check.R:12`, `R/xm-interaction.R:178-181` and `:241-245`,
`R/methods-pmed.R:317`, `vignettes/medfit-integration.qmd:153`.

## Review record

Review 1 (probmed-reviewer, 2026-12-22, source `cd3cfcc`): NOT READY, four major and five minor
findings; the design was run patched in memory and gave `identical()` estimates, intervals, draws and
`ie_estimate` to dev for formula `X:M`, `InteractionMediationData` and no-intercept fits under all
five methods, seeded and unseeded. Applied in rev 2: transformed responses (design point 6,
criterion 8); the existing converter test (criterion 6); the mock target (criterion 3); the
non-Gaussian marker (design point 5, criterion 7); identical donor data (criterion 2); the
intercept-rule history (design point 4); MBCO and no intercept (criterion 4); the RNG claim; the
stale-docs list. The error order is kept (see Behavior changes).

Review 2 (deltas only, 2026-12-22): NOT READY, one major (binary mediator under a Gaussian family
passes the family gate; fixed by calling `.xm_check_continuous()` in design point 5, criterion 7) and
minor findings (the column-name test and backticks, the newly rejected calls listed under Behavior
changes, the dev counts in criterion 3). All applied in rev 3.
