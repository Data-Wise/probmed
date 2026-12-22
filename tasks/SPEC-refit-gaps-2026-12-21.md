# SPEC: two refit-check gaps left after #209 and #210 (2026-12-21)

Status: rev2 (implemented). Branch `feature/refit-gaps` from dev `c7520a3`. Source: the Codex review of
PR #214 (findings 3 and 4), reproduced in `_agents_workspace/gaps/probe*.R`.

## Facts (verified on dev `c7520a3`)

1. The formula method attaches the private attribute `probmed_design` (fitted model matrices `m`, `y`,
   `variables`, `data_snapshot`) to the extract it builds, and the extract is kept in
   `PmedResult@source_extract` with the attribute. Passing it back to `pmed()` reuses the saved design.
2. `.pmed_compute()` skips the #209 refit check whenever the attribute is present
   (`R/compute-core.R:31`). `.design_matrices()` (`R/standardize.R:109`) uses a saved matrix only when
   it is a matrix with `nrow(data)` rows and every needed column; otherwise it silently rebuilds that
   equation from the data with `.design_column()`. So an extract whose saved design is present but
   unusable (a matrix dropped or edited, or predictors edited) gets a rebuilt design with no check.
   Probe: a formula fit with a locally defined `log()`, saved `y` matrix removed, nonparametric
   bootstrap 0.52798 against 0.52821 with the saved design: the rebuild used `base::log()`.
3. `pmed_probability_sensitivity()` runs its own check, `.pps_unweighted_check()`
   (`R/sensitivity-probability.R:245`): it refits with `lm(reformulate(...))` on the stored data and
   compares `a`, `b` and both residual SDs. Two failures:
   - False rejection: a valid formula-interface result fitted with a locally defined `log()` stops
     ("supports unweighted fits only"), because `reformulate()` evaluates `base::log()`.
   - False acceptance: a bare extract with a weighted mediator model and a factor covariate gives NA
     (the dummy name `Fb` is not a column), so the analysis runs with
     `unweighted_verified = FALSE`; `.refit_agreement()` returns FALSE for the same extract.

## Changes (rev2, after a Codex spec review: NOT READY, one blocker, three majors)

A. A saved design is used as fitted or not at all.
   - `.design_matrices()`: when `probmed_design` is present but is not a list, or a needed equation's
     saved matrix is missing, has the wrong row count or lacks a needed column, stop: "The saved design
     of this extract does not match its predictors or data. Refit with the formula interface of
     pmed()." No silent rebuild. A bare extract (no attribute) is unchanged.
   - The formula method stops when either fitted model matrix has fewer rows than the stored data
     (a term such as `I(ifelse(C < 0, NA, C))` drops rows from one fit; Codex major 1). Before, the
     plug-in ran and the refitting methods silently rebuilt that equation.
   - `.check_supported_data()` reads `$variables` only from a list attribute.
   - Scope: the Gaussian plug-in and parametric bootstrap do not call `.design_matrices()`; MBCO
     already compares its own free refits with the extract before centering.

B. One agreement check, against the design the methods use (replaces "attribute means verified", the
   Codex blocker: a design attribute copied onto a weighted extract would have passed).
   - `.refit_equation()` refits a formula-interface extract on its saved matrices (through
     `.design_matrices()`; an unusable saved design gives `FALSE`) and a bare extract on the
     rebuilt design as before.
   - `.pmed_compute()` runs `.refit_agreement()` for every additive extract, with or without the
     attribute. Formula-interface results now record `refit_verified = TRUE` (before: absent).
   - `pmed_probability_sensitivity()` uses `.refit_agreement()` (non-strict) once in
     `.pps_check_eligible()`; `FALSE` stops with the existing lead plus the reason, `NA` runs with
     `unweighted_verified = FALSE`. `.pps_unweighted_check()` is removed; its direct tests move to
     `.refit_agreement()`.
   - Accepted differences from the old sensitivity check (Codex majors 2 and 3, documented in the
     help): it compares every coefficient, so an offset that moves only an intercept is now rejected;
     a bare extract whose term names are ambiguous (a factor `F` with level `b` and a numeric column
     `Fb`) is unverifiable (`NA`, runs unverified, as `pmed()` warns) where the old check could
     reject it.

## Tests (written first; `tests/testthat/test-refit-gaps.R`)

1. A formula result's extract with the saved `y` (then `m`) matrix removed stops on the nonparametric
   bootstrap, MBCO and the model bootstrap with "saved design of this extract does not match".
2. The same with the saved matrix truncated by one row, a needed column dropped, or a non-list
   attribute.
3. An `X:M` formula result's extract with a dropped saved matrix stops the same way.
4. Control: the untouched formula extract re-run through `pmed()` gives the formula result exactly.
5. `pmed_probability_sensitivity()` runs on a formula result fitted with a locally defined `log()`
   and records `unweighted_verified = TRUE`.
6. It stops on a bare extract with a weighted mediator and a factor covariate, naming the reason;
   the unweighted control is verified.
7. A design attribute copied onto a weighted extract stops `pmed_probability_sensitivity()` and
   every `pmed()` method.
8. The formula method stops when a term drops rows from a fit.
9. Formula results record `refit_verified = TRUE`.
10. Mutation checks: restoring the silent rebuild, the attribute skip in `.pmed_compute()`, a
    skipped sensitivity check, or no row check each fails a test.
