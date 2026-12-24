# Plan: stop on non-additive terms whose coefficient names do not parse (#233)

Status: rev 3, approved by the author 2026-12-23 (T1 to T4). Built on `feature/233-nonadditive-terms`; T1 to T4 done, results below.
Spec: `tasks/SPEC-233-nonadditive-extract-terms-2026-12-23.md` (rev 6, approved 2026-12-23). Target 0.7.3.

## Before any code

1. The 0.7.2 work (branch `claude/sad-neumann-5171b9`) is merged into `dev`, which then has `.label_parts()`, `.coef_label_vars()` and `.label_factor()`.
2. The author asks for the feature branch.

The pull request merges into `dev` only after 0.7.2 is released and NEWS has a new development section, so that this change does not ship in 0.7.2.

## Tasks

| Id | Task | Files | Done when |
|---|---|---|---|
| T1 | Write groups A to C and record which fail. Then add `.offending_columns()`, call it under `.with_preserved_rng()` at four places (both predictor lists in `.check_supported_extract()` and in `.xm_as_mediation()`), and extend both messages | `R/support-guard.R`, `R/xm-interaction.R`, `tests/testthat/test-nonadditive-terms.R` (new) | the "red first" tests fail before and pass after; `test-support-guard.R` and `test-xm-interaction.R` pass unedited; every mutation below is caught |
| T2 | Docs. NEWS: wrong values now stop, `:X` and `:M` levels start to run, the accepted new stops, the "still stops" cases. Troubleshooting article: correct its stale quote of the formula message, and add the extract message, the `X:M` message, the fix, and the two cases not found (a hand-built column, `get("M")`). `?pmed`; `devtools::document()` | `NEWS.md`, `vignettes/troubleshooting.qmd`, `R/methods-pmed.R`, `man/` | a `grep` shows each quoted message in the code; docs tests pass |
| T4 | Two gaps for edited extracts (Codex review, below). Own commit, before T2's docs | `R/compute-bootstrap.R`, `R/support-guard.R`, `tests/testthat/test-refit-check.R`, `NEWS.md` | the T4 tests fail before and pass after |
| T3 | Finish, below | | |

## Tests

Plug-in unless stated. A stop test matches "Unsupported term(s)" and the label that does not parse. Factor levels are written out, because their order decides what some tests catch.

**A. Red first**
- `M ~ X * poly(C, 2)`, `M ~ X * factor(G)`, `Y ~ X + M * poly(C, 2)`, `Y ~ X + M * factor(G)`, `Y ~ X + M + I(M > 0)`, `Y ~ X * factor(G) + M`: stop under all five methods (Gaussian), with a binary outcome, and in `pmed_probability_sensitivity()`.
- `X` with `cut()`, `splines::ns()`, `stats::poly()`, `base::factor()`, `I(C > 0)`; `factor(G):X`; the three-way label `X:C:factor(G)b`.
- `Y ~ X * M + X:poly(C, 2) + poly(C, 2)`, and `M ~ X * poly(C, 2)` with `Y ~ X * M + C`: stop with the `.xm_as_mediation()` wording.
- `K` with levels `p`, `:X`, `1:M`: `K`, `K * C`, `K * L` (logical `L`) and `K * I(C / sd(C))` run.
- Both messages hold the new advice.

**B. Labels**
- Levels `c("a:X", "a")`: `G * X` stops, and additive `G` runs. Levels `c("a", "a:X")`: additive `G` still stops. Levels `X` and `M`: additive runs.
- `arm` with levels `p`, `B`, `C`: `arm * factor(N)` stops; without data, `arm + C` and `factor(arm) + C` run. Formula interface with a dummy `armB`: `arm * C` and `arm * factor(N)` stop, also with `armB` in the outcome model, and `arm + C` runs. A copied `probmed_design` with `@data <- NULL` stops.
- `log(dose)`: `log(dose) * C` and an added `dose` stop.
- No data: `hyhi-dose:C`, `C:hyhi-dose` and `o.Q` beside `o.L` stop. `dose` beside `dose.L` stops without data and runs with it. Levels `a(b`, `c(d` in `Y ~ X + G + M + C + G:M:C` stop. Mediator `log(M1)`: an added `M1` stops, and without it the model runs.
- Levels `p`, `a(b`, `G * M`: stops stored, without data, and made by a user function; additive runs.
- `rec(N)` with level `q:X` stops, and runs as a stored column. `K * poly(C, 2)` stops, and runs with renamed levels.
- Unchanged earlier stops: a binary outcome without data; a binary outcome or `X:M` in the sensitivity function.

**C. No side effects**
- The spec's additive models run as extracts, as formulas, and as `@source_extract` fed back in.
- For one additive extract and one formula, under each method: estimate, draws and interval are `identical()` with the check mocked to find nothing.
- `.Random.seed` is unchanged after a stop on a term that draws random numbers: one test for each of the four calls.

## T4: edited extracts

Both gaps were reproduced on 0.7.1, on `dev` (`486bc79`) and on the 0.7.2 branch code. Both need an extract changed by hand: `lm()`, `glm()`, `X:M` and lavaan extracts all store the estimates and the covariance in the same order.

1. **Covariance order.** `.pmed_parametric_boot()` hands `extract@vcov` to `MASS::mvrnorm()`, which pairs it with the estimates by position, while the refit check compares by name. With both axes reversed and still named, an `X:M` interval went from [0.5614, 0.6429] to [0.5068, 0.6963] with `refit_verified` still `TRUE`. Fix: put the matrix in the order of `names(extract@estimates)`; stop when it is named but the names do not match; leave an unnamed matrix as it is. The parallel bootstrap already selects by name.
2. **Marker label.** `.check_supported_extract()` accepts any outcome term as the `probmed_xm` label. A marker copied onto an additive fit and pointed at `C` gave 0.6351 instead of 0.5705, "verified". Fix: the label must be `X:M` or `M:X`. A forged label was already listed as open in the 0.7.2 build plan.

Tests: reversed named axes give `identical()` draws and interval, additive and `X:M`; mismatched names stop; a marker labeled `C` stops under the plug-in and the parametric bootstrap; a real `X:M` and `M:X` still run. Mutation checks: remove each fix. Results for ordinary extracts do not change.

In a scratch copy, both fixes gave these results, and the support-guard, refit, `X:M`, bootstrap, estimand and label tests passed (1836 passes, 0 failures).

## Mutation checks

Run as one script; each must fail a named test: an unreadable label counts as harmless; `data` not passed to the reader; in *unread*, `clash` dropped, the no-value case dropped, `is.null(p$value)` dropped; rule 1 without the treatment, without the mediator, start only, end only, not the middle; the treatment-factor exemption removed; the variables behind the treatment label, and the mediator label, dropped; the `o.L` line without `o`, without `.Q`, and without its no-data condition; the lookup environment changed to `baseenv()`; the text after each `:` not read, only the first `:`, only the last `:` (rev 5); (since rev 5, rule 1 without the mediator label changes no result, because the text rule finds the mediator; the label stays as a second guard); the variables behind a label taken without the constant-within-level filter, a factor never counted, and a non-factor filtered too (rev 6); the wrapper removed, and the old check restored, at each of the four calls.

## Finish

1. At the same time where the machine allows: the full suite with `NOT_CRAN=true`; `scripts/run-tests-no-skip.R` with the file list from `release-gate.yaml`; `rcmdcheck`; `scripts/parity-manuscript.R`.
2. The issue #233 example before and after, and a comparison with v0.7.1 of the calls that run in both, quoted in the pull request. Calls that change from stop to run are listed separately.
3. One blind `probmed-reviewer` pass on the diff.
4. Leak scan and a pull request into `dev`, when the author asks. Release 0.7.3 is a separate decision.

## Risk

The rule reads names, so a rare valid name is refused. A new case found in the build goes back to the author.

## Review record

- Rev 1, three independent reviewers, 2026-12-23. The mutation and coverage reviews finished, and a second reviewer checked each one's findings; all accepted ones are applied: level orders, seed and `X:M` tests for each call, three untested branches, the 0.7.2 release condition, the no-skip arguments, the article's stale quote, tests that passed before the fix, and two missing tests. The review that ran the planned tests was stopped at the author's request to shorten the process; writing the tests first in T1 does the same check. Tasks cut from five to three.
- Codex adversarial review of `dev` (`486bc79`) against local `main`, 2026-12-23: needs attention, two high findings, both reproduced here and added as T4. Codex read the code and did not run R. It did not cover the 0.7.2 branch, and it raised nothing against this plan.
- Build, two blind `probmed-reviewer` passes, 2026-12-23: `32ab1b15` FAIL (a level with an open bracket hid a term; spec rev 5) and `1987ac06` FAIL (an unrelated factor counted as the treatment's; spec rev 6). With the author's approval, the second reviewer's comparison was rerun in place of a third pass.

## Results (T3, 2026-12-23)

On `c081ed2d` (the commits after it change only documentation):

- Full suite, `NOT_CRAN=true`: 39 files, 8,098 pass, 0 fail, 1 skip (`test-release-version.R`, expected for a development version), 13 warnings in `test-pmed-parallel.R`, the same number as 0.7.2. The no-skip gate exits 1 for that skip only.
- `rcmdcheck --as-cran --no-manual`: 0 errors, 0 warnings, 0 notes. `scripts/parity-manuscript.R`: 0 accuracy FAIL, 0 DRIFT.
- Seeded comparison: all 59 calls that run in both 0.7.2 and here are identical, and all 56 for 0.7.1. Stop to run: additive models with a `:X` or `1:M` level. Run to stop: `X * poly(C, 2)`, `X * factor(G)`, `M * poly(C, 2)`, `I(M > 0)`.
- Grid of 29,490 extracts against 0.7.2: all 3,542 additive runs are unchanged; non-additive runs drop from 7,272 to 164, and none is new. The 164 are one gap that 0.7.2 has too, listed in NEWS: no stored data, and a term built from the factor behind the treatment.
- Mutation checks: each planned change to the code fails a test, except one listed in the plan as redundant.
- Two blind reviews found one missed case and one false stop. Both are fixed and tested. There was no third review; the second reviewer's comparison was rerun in full instead.

## Follow-up (2026-12-24, branch `feature/233-followup`)

Two reviews of `release/0.7.3` found three gaps, and a Codex review of the first fix (`fa0a198`) found one more (spec rev 7). Fixed in `.offending_columns()`, `.unverified_level_stop()` and `.own_label_vars()`, tests first. Mutation checks: 48 changes to the code; each fails a test except two that are redundant, the mediator label in `vars` and the two-readings test (`clash`), which design item 4 now also covers.

The website audit of the same day (one blind reader, code run against the articles) found no article missing. Five corrections are on this branch: the message for a character or 1/2 binary column, the lavaan `meanstructure` stop, the reporting checklist, the simulation noise of the plug-in estimate, and the ordered-treatment stop.

Results on `637e9e1` (the commit after it changes only text): 39 files, 8,131 pass, 0 fail, 1 expected skip, 13 usual warnings. `rcmdcheck --as-cran --no-manual`: 0 errors, 0 warnings, 1 note (new submission and a development version number). Parity script: 0 accuracy FAIL, 0 DRIFT. Seeded calls: all 59 that also run in 0.7.2 are identical. Grid of 29,490 extracts: all 3,542 additive runs are unchanged and 164 non-additive ones still run, the documented case without stored data.
