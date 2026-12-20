# SPEC: treatment-by-mediator interaction (`X:M`) in `pmed()` (#192)

Status: draft rev 3, 2026-12-20. Review history: rev 1 NOT READY (2 blockers, 6 majors); rev 2 NOT READY (0 blockers, 3 majors). Rev 3 folds in every finding and has not been re-reviewed. Not implemented. Source: issue #192 and the code on `origin/dev` at `2547062`. The manuscript was not checked for an interaction result.

## Goal

Let `pmed()` fit a Gaussian outcome model with an `X:M` term and report P_med at a stated treatment level.

## Facts checked (2026-12-20, medfit 0.21.3.9000)

- `extract_mediation(lm(M ~ X), model_y = lm(Y ~ X + M + X:M))` returns `medfit::InteractionMediationData`. It has no `family_m` or `family_y` slot; `pmed()` has no method for it. `@estimates` holds the model coefficients (`m_(Intercept)`, `m_X`, `y_(Intercept)`, `y_X`, `y_M`, `y_X:M`; eight with one covariate) plus derived entries (`a`, `b`, `c_prime`, `theta3`, `b0`). The `vcov` also carries the derived rows (11 x 11, rank 6, without covariates).
- `Y ~ M*X` yields the names `y_M`, `y_X`, `y_M:X` and `outcome_predictors` `"M:X"`, so the coefficient must be found by either order.
- A binary outcome with `X:M` stops inside medfit ("Four-way decomposition ... Gaussian only").
- The class has existed since medfit 0.4/0.5, and probmed already references it (`sensitivity-probability.R:323`) under the 0.21.3 floor. No DESCRIPTION change is needed.
- About 20 places read `@family_m` or `@family_y` (`compute-core.R:11,65`, `compute-bootstrap.R:36,118`, `compute-mbco.R:218`, `compute-model-bootstrap.R:41`, `separation.R:56`, `standardize.R:132`, `support-guard.R:103,217,224`, `sensitivity-probability.R:269`). An interaction extract fails at the first with "Can't find property @family_m".
- Closed form and MBCO centering were verified numerically by the reviewer (closed form, direct simulation and the core with `b_eff` agree at h = 0, 1, 2 at n = 4e6; the centered profile LR matches an independent constrained fit to 1e-5).

## Estimand

For `E[Y | X, M] = i + c'·X + b·M + d·X·M`, the mediator slope at held level `h` is `theta_M(h) = b + d·h`. For homoskedastic Gaussian models

`P_med(h) = Phi( a·(x_value - x_ref)·theta_M(h) / sqrt(2·(theta_M(h)^2·sigma_M^2 + sigma_Y^2)) )`.

Hold at `x_value` is Definition 1 and the default. Hold at `x_ref` is `P(Y(x*, M(x)) > Y(x*, M(x*)))`. With `d = 0` the two holds coincide for Gaussian models only (for a binary outcome they do not, which is one reason binary is out of v1). The IE reported with a result is `a·theta_M(h)`.

## Scope (v1: Gaussian mediator and outcome)

| Path | In v1 | Change |
|---|---|---|
| Family guard | yes | `.check_supported_formulas()` gains the two families. `X:M` is accepted only when both are `gaussian(identity)`; otherwise stop with a probmed message ("a treatment-by-mediator term needs a Gaussian mediator and outcome; see #192"), before medfit is called |
| Term guard (`.offending_terms`, extract guard) | yes | allow the literal labels `X:M` or `M:X` on the **outcome** side only. A variable-set rule would admit `I(X*M)`, `X:I(M^2)` and `log(X):M`, so match labels literally. The mediator formula still rejects any interaction |
| `hold_at` | yes | a non-default `hold_at` with a non-Gaussian family stops with a probmed message; with a Gaussian model and no interaction it has no effect |
| Binary mediator or outcome with `X:M` | no | stops at the family guard |
| Parallel mediation | no | no probmed guard exists; medfit stops first for continuous X. No change, no promised message |
| Sensitivity tools | no | see Design, "Sensitivity" |

## Design

**Adapter (decides rev 2's open question 1).** One internal function, `.xm_at(extract, h)`, takes an `InteractionMediationData` and the held level and returns an ordinary additive `MediationData` whose outcome slope is `b_eff = y_M + y_X:M·h`. It replaces the covariance rows for `y_M` by the linear map (`Var(b_eff) = Var(y_M) + h²·Var(y_X:M) + 2h·Cov`, with the matching cross-covariances), keeps the other coefficients, sigmas, data and predictors, and sets Gaussian identity families. Because it returns the type every compute path already reads, the plugin, parametric bootstrap and `ie_estimate = a·b_eff` need no further change, and the `@family_*` reads never see an interaction object. Gaussian `c'` cancels, so the core gets no new argument (rev 1's `x_hold` is dropped). The adapter, not the core, adds `d·h`.

**Refitting methods.**
- Nonparametric bootstrap: each refit uses the formulas of the original fit (including `X:M`), then passes the refitted extract through `.xm_at()`.
- `model_bootstrap`: after `dy[, med] <- m_star` (`compute-model-bootstrap.R:92`) the `X:M` column must be recomputed from `M*` before refitting. A stale column inflated the SE of `theta_M(1)` to 0.0944 against 0.0746 analytic (reviewer, 3000 draws). `.design_column()` must return the product of the two columns for the label `X:M`; today `:` is evaluated as a range.
- MBCO: build the design from the data, run `.mbco_free_fit`'s reproducibility check on the **uncentered** design, then recenter the interaction column at `h`, `(X - h)·M`, so the `M` coefficient is `theta_M(h)`. The profile LR needs only the design and the SSE quadratics. The point estimate uses ML variances (`rss/n`), not `lm`'s sigma.

**API.** `hold_at = c("x_value", "x_ref")` on the `pmed()` methods, default `"x_value"`. `PmedResult` records `@diagnostics$held_at` (the numeric level) and `@diagnostics$interaction = TRUE`. `print()`/`summary()` show the held level when an interaction is present, and the interpretation text in `methods-print.R:77-82`, which hard-codes holding at `x_value`, follows `held_at`.

**Sensitivity.** `.pps_check_eligible` (`sensitivity-probability.R`) tests `@diagnostics$interaction` first and then the extract class, before any family read (`:269`), and stops with the existing message. `pmed_sensitivity()` already stops on any `PmedResult` (`sensitivity.R:61`); leave it.

## Open questions

1. Is the extension in the manuscript? Not checked. If Definition 1 is stated for additive models only, NEWS and the vignette must say this is an extension.
2. Release target: recommendation 0.7.0 (new argument, new accepted class, new estimand variant).
3. Does `PmedResult@source_extract` accept the adapted `MediationData`? It should; confirm when building, and keep the original interaction fit reachable via `@diagnostics` only if a user needs it.

## Tests (test first; every DGP and tolerance is pinned)

Common DGP unless stated: continuous `X ~ N(0, 1)`, `M = 0.5·X + e_M`, `Y = 0.3·X + 0.4·M + 0.4·X·M + e_Y`, `sigma_M = sigma_Y = 1`, `n = 5000`, fixed seed; contrast `x_ref = -1`, `x_value = 1` (so `x_ref != 0` and `d != 0`, and a "hold at literal 0" or a centering-at-0 bug cannot pass). The sampling SD of the P_med estimate there is about 0.0057 (reviewer: max error 0.0205 in 2000 replicates).

1. Closed form, plugin, both `hold_at` levels: `|estimate - P_med(h)| < 4 SE` of the Monte Carlo draw (computed in the test from `n_sim`), at a memory-safe `n_sim` (5e6, not 2e7), using the true parameters plus the fitted ones.
2. Positive control from the DGP above: `|estimate - truth| < 0.03` (about 5 SD of the sampling error) for both levels.
3. `d = 0` DGP: the two holds differ by less than 0.03 (the difference has SD 0.0055, max 0.018 over replicates), and both are within 0.03 of the additive model's estimate. Do not condition on the fitted `d`.
4. MBCO at both levels: limits within 1e-6 of a new independent oracle that builds the constrained fit from the design with the interaction column (`parity_mbco_interval()` takes sufficient statistics for a two-regressor design and cannot be reused); point estimate equals the closed form with ML variances to 1e-12.
5. `model_bootstrap`: SE of `theta_M(1)` over 3000 draws within 3% of the analytic value (stale column gives about 8% over: 0.0792 against 0.0735, recomputed 0.0740). Plus a unit test that the `X:M` column is recomputed.
6. IE: `ie_estimate` equals `a·theta_M(h)` exactly for the plugin and MBCO, matching `medfit`'s `nie` at `h = 1` (and `pie = a·b`); for the draw-mean methods it is within 3 bootstrap SE.
7. Adapter unit test, no RNG: `b_eff`, its variance and the cross-covariances equal the linear map for fixed inputs, for both `Y ~ X + M + X:M` and `Y ~ M*X`, with and without one covariate.
8. Guards: `I(M^2)`, `X:C`, `M:C`, `X:M:C`, `log(X)`, `I(X*M)`, `X:I(M^2)`, `log(X):M` stop; `X:M` in the mediator formula stops; a binary outcome or mediator with `X:M` stops with probmed's message (assert the text); `hold_at = "x_ref"` with a binary model stops. Update `test-support-guard.R:65`.
9. Sensitivity: `pmed_probability_sensitivity()` on an interaction `PmedResult` stops with the existing message (assert the text, and that no "Can't find property" error appears). Update `test-sensitivity-probability.R:134-140` only if the wording changes.
10. End-to-end nonparametric bootstrap, a covariate model, and a mediator-side `X:C` model each run once and return a finite estimate with an interval bracketing it.
11. `.design_column("X:M", d)` returns the product on a fixture where a range would differ.
12. Planted defects: drop `d·h` from the adapter and require test 1 to fail; leave the column stale in `model_bootstrap` and require test 5 to fail; center at 0 instead of `h` and require test 4 to fail.

## Documentation update

Change each file in the same PR as the code, then `grep -rniE "interaction|additive single-mediator"` over `R/ man/ vignettes/ NEWS.md README.qmd CLAUDE.md _pkgdown.yml tests/` to confirm none still says `X:M` is rejected where it is now supported. Line numbers are from `origin/dev` at `2547062`; re-grep before editing. `man/` is regenerated with `devtools::document()`, never edited by hand.

| File | Change |
|---|---|
| `R/methods-pmed.R` (roxygen of the three methods, the note near `:77`, and the MBCO null paragraph) | document `hold_at`, the accepted `X:M` term and the Gaussian-only scope; in the MBCO paragraph state that the null is `theta_M(h) = 0` and what `branch_lr` means then |
| `R/methods-print.R:77-82` | the interpretation text follows `held_at`; show the held level |
| `R/generics.R:33`, `:47`, `:64` | `:33` and `:47`: the cancellation and IE statements hold only for additive models, add the interaction case; `:64` is the latent-mediator sentence, check it still reads correctly |
| `R/classes.R:36-37` | indirect effect: with `X:M` it depends on the held level |
| `R/compute-core.R:74` (`ie_est <- a * b`) and the `.pmed_core_simple` header at `:117` | comment that callers pass the held-level slope; no signature change, so no `dot-pmed_core_simple.Rd` change |
| `R/support-guard.R` header, the `:31` example list and both error messages | say a treatment-by-mediator term on the outcome side is supported for Gaussian models; covariate interactions and transformed terms are not |
| `R/standardize.R:7` and `.design_column` | the "Gaussian additive models are not standardized" sentence; document the product column |
| `R/sensitivity-catalog.R:30` | "no interaction" stays true for the sensitivity tools; state it and name #192 |
| `R/sensitivity-probability.R:323-324` and the roxygen near `:770` | keep the V1 limit; add that `pmed()` supports `X:M` for Gaussian models |
| `vignettes/troubleshooting.qmd:41-46` | the error example is exactly `X:M`; replace with `X:C` or `I(M^2)` and update cause and fix; add the Gaussian-only message |
| `vignettes/cookbook.qmd:85` | remove interactions from the rejected list; add a worked example with `hold_at` |
| `vignettes/introduction.qmd:28`, `vignettes/technical-note-estimand.qmd:34` | keep the additive statement, add one sentence on the interaction case |
| `vignettes/technical-note-estimand.qmd` (new section) | derive `P_med(h)`, both levels, the adapter's `b_eff`, the MBCO centering and the IE definition |
| `vignettes/sensitivity-analysis.qmd:74-76` | claim unchanged; confirm the wording |
| `tests/testthat/test-support-guard.R:65`, `test-sensitivity-probability.R:134-140` | update as in tests 8 and 9 |
| `NEWS.md` | bullet under "# probmed (development version)": `X:M`, `hold_at`, Gaussian only, parallel and sensitivity paths unchanged. Leave the historical line near `:367` |
| `README.qmd` (then render `README.md`) | edit only if it lists supported model structures; check first and say so if it does not. Never edit `README.md` directly |
| `_pkgdown.yml` | no new topic expected; confirm the reference index still builds |
| `CLAUDE.md` | one line on `X:M` (Gaussian only, covariate interactions unsupported) and the MBCO centering; update the Testing file count if a test file is added |
| `.STATUS` | feature, release target, worktree |
| `tasks/todo.md:104` | keep the checked item as history; add a dated note |

Doc currency check before editing: `git log -1 -- <file>` for each file, and report which were already current.

## Verification before a PR

- Full suite with `NOT_CRAN=true` in this worktree, with counts; `scripts/run-tests-no-skip.R` on the release-gate files.
- Layer B (`scripts/parity-manuscript.R`) unchanged: 22 rows, 0 accuracy FAIL, 0 DRIFT on macOS.
- `rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "error")` and the vignette build.
- Mutation checks as in test 12.
- A blind `probmed-reviewer` pass on this rev 3 before code, and on the diff before the PR.
- No CRAN, release or merge-to-`main` step is part of this spec.
