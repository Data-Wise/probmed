# SPEC: check parallel extracts under every method (#218)

Status: rev 2, 2026-12-22, implemented. Plan task T2 in `tasks/plan-open-issues-2026-12-22.md`.

## Problem

`.pmed_compute_parallel()` runs a refit check only for the nonparametric bootstrap and MBCO. The plug-in
and the parametric bootstrap return P_med for a weighted parallel fit with no stop and no warning.

## Design

1. **k single-mediator views.** `.parallel_refit_agreement(extract)` builds, for each mediator j, a
   `medfit::MediationData` from the `m{j}_*` and `y_*` coefficients, the matching covariance rows, path
   slots, residual SDs, predictors and data, and passes it to `.refit_agreement()` (#209). A mismatch in
   any view outranks an unverifiable one. So the parallel check has the #209 rules: every coefficient and
   both residual SDs, unit-aware tolerances, factor columns and no-intercept fits rebuilt, slots equal to
   the stored coefficients.
2. **Aliases.** The parametric bootstrap draws from `a{j}`, `b{j}`, not from `m{j}_X`, `y_Mj`. Each alias,
   and its covariance block, must equal the structural one, or the extract stops. Each covariance element
   is compared on the scale of its own two standard deviations.
3. **Extracts that cannot be checked** (lavaan, no stored data, `poly()`, a hand-built extract without
   named equation coefficients or covariances) run, warn once after the
   computation, and record `refit_verified = NA` with `refit_reason`.
4. **The existing check stays** for the nonparametric bootstrap and MBCO, first and with its own stops: it
   asks whether *their* refit (intercept, plain columns) equals the fit, a different question. Its advice
   to use the plug-in or parametric bootstrap is given only when the refit check did not fail, so a
   weighted fit is never sent to a method that also stops.
5. **Messages** do not point to the formula interface, which has no parallel support.
6. **Diagnostics:** `@diagnostics$refit_verified` and `refit_reason`, for every parallel result.

## Behavior by case

| Extract | plug-in, parametric bootstrap | nonparametric bootstrap, MBCO |
|---|---|---|
| lm, unweighted | same numbers, `TRUE` | same numbers, `TRUE` |
| lm, weighted / offset / masked function | **stops** (ran) | stops (as before) |
| lm, factor covariate, unweighted | same numbers, `TRUE` | stops, cannot rebuild (as before) |
| lm, no intercept, unweighted | same numbers, `TRUE` | stops (as before) |
| lm, `poly()` covariate | runs, **warns**, `NA` | stops, cannot rebuild (as before) |
| lm, no data | runs, **warns**, `NA` | stops, needs data (as before) |
| lm, models fitted to different rows | **stops** (ran) | stops (as before) |
| lm, edited path slot, alias or `c_prime` | **stops** (ran) | stops (alias, `c_prime`: **new**) |
| lavaan ML, Wishart, EQS | runs, **warns**, `NA` | runs, **warns**, `NA` |
| lavaan GLS outside the SD band | runs, **warns**, `NA` | stops (as before) |

**Different rows.** With `NA` in one mediator only, medfit keeps the complete rows in `@data` while the
other mediator's model used more. The refitting methods already stop, medfit warns that the estimates
combine different samples, and the single-mediator check stops too (deviation from D2 in the #209 spec).
The same rule is applied here; the message says to drop incomplete rows before fitting.

**Known gaps** (as for #209): weights that change no compared quantity pass; a Gaussian covariance is not
compared with the model-based one (a robust covariance is allowed).

## Tests

- The issue's reproduction stops under all four methods; weights constant within treatment groups
  (only a residual SD differs) stop; a weighted fit with a factor covariate stops.
- Unweighted fits, with factor covariate and without intercept, run and record `TRUE`.
- lavaan, no data and `poly()` warn exactly once and record `NA`; lavaan GLS runs under the plug-in.
- Edited slot, alias, alias covariance and `c_prime` stop.
- A weighted second mediator model stops (the check covers every view, not only the first).
- Changed on purpose: `test-masked-function.R` (plug-in and parametric now stop) and the missing-rows
  case of `test-pmed-parallel.R` (now stops).
- Estimates, intervals and draws equal to v0.7.1 with `identical()`, seeded and unseeded.

## Review record

- Rev 1, independent `probmed-reviewer`, 2026-12-22: FAIL, two major findings. (1) A hand-built extract
  with only `a1..b2` names failed with a raw R error; it now runs, warns and records `NA`. (2) The alias
  covariance tolerance used one global maximum, so a variance edited by a factor of 100 passed beside a
  large-scale mediator; it is now per element. Minor findings applied: tests for precedence, off-diagonal
  covariance and warning order; the mediator is named; the wording of Design item 4; `troubleshooting.qmd`.
- Second independent review, 2026-12-22: FAIL on one major finding, applied. Other hand-built `stats` extracts
  that ran in 0.7.1 still failed: a missing `n_obs`, unnamed `estimates`, `vcov` with row names only, and `NA`
  covariances (a false stop). They now run; those that cannot be compared warn and record `NA`. A covariance
  missing from only one of the two copies still stops. A probe here added two more: a missing `converged` value
  and empty predictor lists. A mutation run also showed that the test for warning order could not fail; it now
  uses a call that stops after the check. A later independent review of the final code passed with five minor findings; four are fixed, and an edited `NA` `c_prime` still stops as a mismatch on purpose.
