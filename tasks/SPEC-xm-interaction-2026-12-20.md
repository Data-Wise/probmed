# SPEC: treatment-by-mediator interaction (`X:M`) in `pmed()` (#192)

Status: draft rev 7, 2026-12-20. Review history: rev 1 NOT READY (2 blockers, 6 majors); rev 2 NOT READY (3 majors); rev 3 NOT READY (3 majors: the adapter that overwrote `y_M` broke MBCO, `model_bootstrap` and the nonparametric bootstrap; test 5 could not fail; `.pps_check_eligible` has no `PmedResult`); rev 4 NOT READY (2 majors: the stale-column defect was undetectable because one `dy` feeds both the simulation and the refit; a stale marker `h` gave a silent wrong answer). rev 5 NOT READY (1 major: the test-5 assertion on the returned `dy` caught "refresh removed" but not "refresh placed after `eta_y`", the very failure the spec cites). Rev 6 fixed it and the seven minors and was reviewed READY (0 blockers, 0 majors, 6 minors; merged in #201). Rev 7 settles those six minors and has not been re-reviewed (minors only; the first test-first build step re-checks them). Not implemented. Source: issue #192, the code on `origin/dev` at `2547062`, and the manuscript (`~/projects/research/pmed/pmed.qmd:344-411`, read-only, branch `draft`).

## Goal

Let `pmed()` fit a Gaussian outcome model with an `X:M` term and report P_med at a stated treatment level.

## Facts checked (2026-12-20, medfit 0.21.3.9000)

- `extract_mediation(lm(M ~ X), model_y = lm(Y ~ X + M + X:M))` returns `medfit::InteractionMediationData`. It has no `family_m` or `family_y` slot; `pmed()` has no method for it. `@estimates` holds the model coefficients (`m_(Intercept)`, `m_X`, `y_(Intercept)`, `y_X`, `y_M`, `y_X:M`; eight with one covariate) plus derived entries (`a`, `b`, `c_prime`, `theta3`, `b0`). Its `vcov` also carries the derived rows (11 x 11, rank 6, without covariates).
- `Y ~ M*X` yields the names `y_M`, `y_X`, `y_M:X` and `outcome_predictors` `"M:X"`, so the coefficient must be found under either order.
- A binary outcome with `X:M` stops inside medfit ("Four-way decomposition ... Gaussian only").
- The class has existed since medfit 0.4/0.5 and probmed already references it (`sensitivity-probability.R:323`) under the 0.21.3 floor; no DESCRIPTION change.
- About 20 places read `@family_m` or `@family_y`, so an interaction object cannot reach the compute paths as is.
- Reviewer-verified: the closed form, direct simulation and the core with `b_eff` agree at h = -1, 0, 1, 2 (n = 4e6); the centered MBCO profile LR matches an independent constrained fit to 1e-5; overwriting `y_M` with `b_eff` is correct for the plugin and parametric bootstrap but not for MBCO (reproducibility check), `model_bootstrap` (simulates from `co$y`) or the nonparametric bootstrap, which is why rev 4 does not overwrite it.

## Estimand

For `E[Y | X, M] = i + c'·X + b·M + d·X·M`, the mediator slope at held level `h` is `theta_M(h) = b + d·h`. For homoskedastic Gaussian models

`P_med(h) = Phi( a·(x_value - x_ref)·theta_M(h) / sqrt(2·(theta_M(h)^2·sigma_M^2 + sigma_Y^2)) )`.

The manuscript states this result for binary treatment `x in {0,1}` (`pmed.qmd:393-411`): `theta_M(x) = theta_2 + theta_3·x`, `sigma_{D_x}^2 = 2{theta_M(x)^2·sigma_M^2 + sigma_{Y,x}^2}`, `P_med(x) = Phi(beta_1·theta_M(x) / sigma_{D_x})`, with `psi_NIE(1) = beta_1(theta_2 + theta_3)`. This spec matches it at `x_ref = 0`, `x_value = 1`; a continuous treatment and a general contrast `x_value - x_ref` are an extension beyond the manuscript, to be stated as such in NEWS and the vignette. The manuscript allows arm-specific outcome variance `sigma_{Y,x}`; the package fits one residual SD, so v1 uses `sigma_Y`. The manuscript's proof (Supplementary Appendix I) was not checked.

Hold at `x_value` is Definition 1 and the default. Hold at `x_ref` is `P(Y(x*, M(x)) > Y(x*, M(x*)))`. With `d = 0` the two holds coincide for Gaussian models only. The IE reported with a result is `a·theta_M(h)`.

## Scope (v1: Gaussian mediator and outcome)

| Path | In v1 | Change |
|---|---|---|
| Family guard | yes | `.check_supported_formulas()` gains the two families, resolved the way `pmed()` resolves them (a function such as `binomial`, a string, or a family object all work today). `X:M` is accepted only when both are `gaussian(identity)`; otherwise stop with a probmed message naming #192, before medfit is called |
| Term guard (`.offending_terms`) | yes | allow the literal labels `X:M` or `M:X` on the **outcome** side only (a variable-set rule would admit `I(X*M)`, `X:I(M^2)`, `log(X):M`). The mediator formula still rejects any interaction |
| Extract guard (`.check_supported_extract`) | yes | accepts `X:M` / `M:X` in `outcome_predictors` **only** on an extract carrying the marker below; a plain `MediationData` that happens to list `X:M` is still rejected, because it would silently drop `d·h` |
| `hold_at` | yes | non-default `hold_at` with a non-Gaussian family stops with a probmed message; with a Gaussian model and no interaction it has no effect |
| Binary mediator or outcome with `X:M` | no | stops at the family guard |
| Weighted fits | no | stops in the converter (see Design). `docs/ideas/probmed-paper-gap.md:38` asked this spec to decide; weights stay out of v1, so the JOBS II table remains supplement-only |
| Parallel mediation | no | no probmed guard exists; medfit stops first for continuous X. No change, no promised message. `hold_at` reaches a `ParallelMediationData` method only through `...` and is ignored there; that is harmless, because it has no effect without an interaction (the `hold_at` row above), and the parallel roxygen says it applies to single-mediator fits |
| Sensitivity tools | no | see Design, "Sensitivity" |

## Design

**Held-level extract.** One internal function, `.xm_as_mediation(ix, hold_at)`, converts an `InteractionMediationData` into an ordinary `MediationData` that keeps the **raw** coefficients: `estimates` (the model coefficients only, including `y_M` and the interaction coefficient `y_X:M` or `y_M:X`), the matching `vcov` block with the derived rows dropped, `outcome_predictors` including the interaction label, sigmas, data, and `gaussian()` families. It stops with a message naming the offending term unless the outcome formula contains exactly one of `X:M` or `M:X` and **no other term on either side involves `X` or `M` beyond their main effects**. (medfit returns the interaction class only when the outcome has an `X:M`-type term, so an outcome `X:C`, a mediator-side `X:C` and `M:C` arrive as a plain `MediationData` and are stopped by `.check_supported_extract`; `X:M + X:C` does arrive as an `InteractionMediationData` and is stopped here.) Weighted fits are out of v1: it also stops with its own message ("pmed() does not support weighted fits with a treatment-by-mediator interaction in v1"; not the sensitivity message, which names `pmed_probability_sensitivity()`) when `attr(extract@data, "medfit_weights")` is non-NULL **or** `.pps_unweighted_check()` returns `FALSE`. The attribute alone is not enough: medfit sets it from the mediator model's weights only, so an outcome-only weighted fit carries no attribute while its coefficients shift (-0.0101 in the rev 6 review). `.pps_unweighted_check()` refits both equations unweighted on `extract@data`; it runs on the converted extract, whose `b_path` is the raw `y_M` and whose outcome predictors include the interaction label, so it compares the raw slope. Move it to a shared helper if it is called from outside the sensitivity file. `NA` (not checkable) does not stop. It then sets one attribute, `probmed_xm = list(label = <"X:M" or "M:X">, hold_at = <"x_value" or "x_ref">)`, the marker (the constructor drops attributes, so set it after construction). The converter does **not** set `probmed_design`: it has no design to attach. The formula method sets `probmed_design` after the conversion, as it does today; a bare extract (the `InteractionMediationData` method, or `res@source_extract` reused) has none, and every refit path then rebuilds the design from the data through `.design_matrices()` and `.design_column()`. The marker holds **no numeric `h`**: the level is resolved at every compute call from the contrast, so an extract reused with a different `x_value` cannot carry a stale level (rev 4 M2).

**Slope helper.** `.xm_hold(extract, x_ref, x_value)` returns the held level (`x_value` or `x_ref` per the marker's `hold_at`, `NA` when unmarked). `.b_eff(slope, inter, h)` is arithmetic only, `slope + inter·h`, and returns `slope` when `h` is `NA`; `slope` and `inter` are numbers or vectors of draws that the caller has already looked up (each site keeps its own naming convention: prefixed `y_M` in `estimates` and `theta_star`, bare `M` in refit coefficient vectors). `h` is applied only through `.b_eff()`. Whenever a marked extract is computed, `.pmed_compute()` stops if `hold_at` is not a valid choice, so a `pmed(res@source_extract, x_value = 2)` call recomputes `h` from the new contrast and gives the correct estimate for it. Call sites (`origin/dev`, re-grep before editing):

| Site | Use |
|---|---|
| `compute-core.R:49` (`b <- extract@b_path`) and `:74` (`ie_est`) | `b <- .b_eff(<y_M>, <y_X:M>, h)`; `ie_est <- a * b` follows |
| `compute-bootstrap.R:24-27` and `:74` (parametric) | `b_s <- .b_eff(theta_star[, nm_b], theta_star[, nm_xm], h)`; `ie_boot_estimates <- a_s * b_s` and the finiteness check at `:66` use it |
| `compute-bootstrap.R:182` and `:220` (nonparametric) | `b_boot <- .b_eff(cy[extract@mediator], cy[label], h)` from the refit coefficient vector. The design is built once and rows are resampled, so the design is built once per run; with no `probmed_design` on the extract it is built through `.design_matrices()`, which calls `.design_column()` |
| `compute-model-bootstrap.R:63`, `:77`, `:139`, `:145` | `cy[[med]]` becomes `.b_eff(cy[[med]], cy[[label]], h)` in `p_u`, `ie_point` and the loop. The simulation at `:93` (`eta_y <- drop(dy %*% co$y)`) keeps the raw `co$y` |
| `compute-model-bootstrap.R:92-93` (`dy[, med] <- m_star`, then `eta_y`) | recompute the interaction column of `dy` immediately after line 92 and **before** `eta_y` at line 93 (done after, mean `theta_M` was 0.574 against 0.8365). One `dy` feeds both the simulation and the refit, so a stale column is self-consistent and invisible in the estimates (rev 4 M1: 200 draws gave mean `theta_M(1)` 0.8369 stale against 0.8345 correct). To make it testable, extract the per-draw step of the loop into an internal function `.mb_draw(extract, design, co, eta_m, sigma_m, sigma_y, family_m, family_y, gaussian_m, gaussian_y, ...)` that performs, in the loop's current order and with the same RNG calls: simulate `M*`, assign it into `dy`, refresh the interaction column, compute `eta_y <- drop(dy %*% co$y)`, simulate `Y*`, refit both models. It returns `list(coef_m, coef_y, dy, eta_y, sigma_m_hat, sigma_y_hat, rank, reason)`: `sigma_m_hat` and `sigma_y_hat` are the refit residual SDs, `sqrt(deviance/df.residual)`, that the loop uses to build `p_u`, and `rank` is the design rank the loop checks; at build time list every other object the loop reads after the refit and return it too. `reason` is `NA` or the same string the loop records for each existing `next` branch. Extraction must not change additive results: capture `boot_estimates` and the interval from a seeded additive `model_bootstrap` run on unmodified `origin/dev` into a small `.rds` fixture before the refactor, and assert `identical()` after it |
| `compute-mbco.R:282-299` | run `.mbco_free_fit`'s reproducibility check on the **uncentered** design, then refit on the design with the interaction column centered at `h`, `(X - h)·M`. Take `b_hat` and `se_b` from that second fit (the check cannot be reused on it). Point estimate uses ML variances (`rss/n`) |

Gaussian `c'` cancels, so `.pmed_core_simple()` gets no new argument and no change.

**Entry points.** The formula method calls `extract_mediation()` (`methods-pmed.R:168`); if the result is an `InteractionMediationData` it calls `.xm_as_mediation()` before it sets `probmed_design`. A `pmed()` method for `InteractionMediationData` does the same conversion and then continues as the extract method. **Reuse of a marked extract:** an explicitly supplied `hold_at` overrides the marker's `hold_at` for that call (use `missing(hold_at)` to tell); when `hold_at` is not supplied, the marker's value applies. The effective value is recorded in `@diagnostics$held_at` and in the new result's marker. So `pmed(res@source_extract)` repeats the original result's held level and `pmed(res@source_extract, hold_at = "x_ref")` changes it.

**API.** `hold_at = c("x_value", "x_ref")` on the `pmed()` methods, default `"x_value"`. `PmedResult` records `@diagnostics$held_at` (numeric) and `@diagnostics$interaction = TRUE`; `print()`/`summary()` show the held level when an interaction is present, and the interpretation text at `methods-print.R:77-82` (which hard-codes holding at `x_value`) and the "Product of Coefficients" label at `:35` follow it.

**Sensitivity.** `.pps_check_eligible(extract)` is called with the extract, never a `PmedResult` (`sensitivity-probability.R:336`), so the check keys on the marker: its first statement stops with the existing V1 message (`sensitivity-probability.R:324-325`, "Treatment-by-mediator interactions are not supported in V1: pmed_probability_sensitivity() needs an additive model."; factor it into one helper so both places use the same text) when `attr(extract, "probmed_xm")` is non-NULL, before the family read at `:269`. That covers a `PmedResult` and a raw `res@source_extract`. `pmed_sensitivity()` already stops on any `PmedResult` (`sensitivity.R:61`); leave it.

## Open questions

1. Resolved: the manuscript states the interaction result for binary treatment (see Estimand). Continuous treatment, a general contrast and `hold_at = "x_ref"` as a named option are extensions; NEWS and the vignette say so.
2. Release target: recommendation 0.7.0 (new argument, new accepted class, new estimand variant).
3. Do `pmed()` and `.pmed_compute()` read any slot of the converted extract that the conversion leaves stale (for example `c_prime`, `b_path`)? The conversion keeps `b_path` and `c_prime` raw; the build must grep every remaining `@b_path` read (`sensitivity-probability.R:256`, `:338` are guarded by the marker). The rev 4 review found no missed slope read.

## Tests (test first; every DGP and tolerance is pinned)

Common DGP: continuous `X ~ N(0, 1)`, `M = 0.5·X + e_M`, `Y = 0.3·X + 0.4·M + 0.4·X·M + e_Y`, `sigma_M = sigma_Y = 1`, `n = 5000`, fixed seed. Two contrasts, because `theta_M(-1) = 0` makes the truth at `hold_at = "x_ref"` exactly 0.5 for the first: (A) `x_ref = -1`, `x_value = 1`; (B) `x_ref = 0`, `x_value = 2`. Sampling SD of the estimate about 0.0051 (reviewer: max error 0.019 over 2000 replicates).

1. Closed form (at the fitted parameters throughout, except test 2 which uses the truth), plugin, both `hold_at` levels, both contrasts: `|estimate - closed form| < 4 SE` of the Monte Carlo draw, computed in the test from `n_sim` (5e6).
2. Positive control: `|estimate - truth| < 0.03` (about 5 sampling SD), both levels, both contrasts.
3. `d = 0` DGP: the two holds differ by less than 0.03 (SD 0.0052, max 0.018 observed), and both are within 0.03 of the additive model's estimate. Do not condition on the fitted `d`.
4. MBCO at both levels: limits within 1e-6 of a new independent oracle that builds the constrained fit from the design with the interaction column (`parity_mbco_interval()` takes sufficient statistics for a two-regressor design and cannot be reused); point estimate equals the closed form with ML variances to 1e-12. Planted defect: center at 0 instead of `h` and require this test to fail.
5. `model_bootstrap` column refresh: call `.mb_draw()` on a fixture with a pinned seed and assert the returned `dy` has `dy[, label] == dy[, treatment] * dy[, mediator]` and that the refit coefficient `theta_M(h)` is finite. Also assert `eta_y == drop(dy %*% coefs$y)` (so a refresh placed **after** `eta_y` fails: the returned `dy` would be right but `eta_y` would be built from the stale column). Two defects are covered here, "refresh removed" and "refresh after `eta_y`"; rev 5's reviewer showed the second one gives CI [0.555, 0.568] excluding the point 0.5883 and a mean `ie_boot` of 0.2685 against 0.3987. End-to-end estimates have no power against "refresh removed" alone (rev 4: mean `theta_M` 0.8369 stale against 0.8345 correct), so add an end-to-end check that against the ordering defect: on the DGP, with `n_boot = 200` and a pinned seed, the mean of `ie_boot` is within 3 SE of the mean of `ie_point` (the ordering defect sits about 90 SE away). Run the `dy` and `eta_y` assertions for both label orders (`Y ~ X + M + X:M` and `Y ~ M*X`, whose label is `M:X`). Planted defects: remove the refresh, and move it after `eta_y`; require the assertions to fail for each.
6. IE, all at the fitted parameters: `ie_estimate` equals `a·theta_M(h)` exactly for the plugin and MBCO; at `h = 1` this equals `medfit`'s `nie` (`a·(b + d)` = 0.36598 on the reviewer's fixture), while `medfit`'s `pie` is `a·b` (0.18709) and is not the reported IE; for the draw-mean methods it is within 3 bootstrap SE of `a·theta_M(h)`. Stale-marker check (M2): `pmed(res@source_extract, x_value = 2)` equals a fresh `pmed(fit, x_value = 2)` to Monte Carlo error.
7. Helper unit tests, no RNG: `.b_eff()` for scalars and a vector of draws, and `NA` `h` returns the slope unchanged; `.xm_hold()` for both `hold_at` values and an unmarked extract; the converter for `X:M` and `M:X` orders (`Y ~ X + M + X:M` and `Y ~ M*X`), with and without one covariate, where the converted `vcov` equals the model-coefficient submatrix of the medfit `vcov`; the converter stops for `X:M + X:C`, for two interaction terms, for `X:M:C`, and for a mediator-side `X:C` with outcome `X:M` (all four arrive as an `InteractionMediationData`; reviewer-verified with `medfit::extract_mediation`); an outcome `X:C` without `X:M`, a mediator-side `X:C` without an outcome `X:M`, and `M:C` are tested through `.check_supported_extract()` and the formula guard (test 8), because medfit returns a plain `MediationData` for them. Weights: the converter stops for a mediator-weighted fit and for an outcome-only weighted fit (no `medfit_weights` attribute), with its own message. Reuse of a marked extract: `res_ref <- pmed(fit, hold_at = "x_ref")`; `pmed(res_ref@source_extract)` repeats `held_at` of `res_ref`; adding an explicit `hold_at = "x_value"` changes it.
8. Guards: `I(M^2)`, `X:C`, `M:C`, `X:M:C`, `log(X)`, `I(X*M)`, `X:I(M^2)`, `log(X):M` stop; `X:M` or `X:C` in the **mediator** formula stops; a binary outcome or mediator with `X:M` (including `family_y = binomial` given as a function) stops with probmed's message (assert the text); `hold_at = "x_ref"` with a binary model stops; a plain `MediationData` listing `X:M` without the marker stops.
9. Sensitivity: `pmed_probability_sensitivity()` on an interaction `PmedResult` and on `res@source_extract` stops with the existing V1 message from `sensitivity-probability.R:324-325` (assert the exact text; no "Can't find property" and no "unweighted fits only"). Update `test-sensitivity-probability.R:134-140` only if the wording changes.
10. Smoke: end-to-end nonparametric bootstrap on the DGP returns a finite estimate and an interval, and its mean-of-draws estimate is within 3 bootstrap SE of the closed form (bracketing the estimate proves nothing here, since the estimate is the mean of the draws); a covariate model with main effects only (no covariate interaction) runs for the plugin, parametric bootstrap and MBCO.
11. `.design_column()` returns the product for `X:M` and `M:X` on a fixture where a range would differ. This matters for any bare extract whose design is rebuilt from the data without `probmed_design`, in all three refit paths; it matters whenever the extract has no `probmed_design` (a bare extract); with a formula-built extract the design is stored and not rebuilt.
12. Planted defects: drop `inter·h` from `.b_eff()` and require tests 1 and 6 to fail; remove the column refresh from `.mb_draw()`, and separately move it after `eta_y`, and require test 5's assertions to fail for each; center at 0 and require test 4 to fail; bake a numeric `h` into the marker and require test 6's stale-marker check to fail (that check fits with the default `x_value = 1` first and reuses the extract with `x_value = 2`, so a baked `h = 1` is wrong).

## Documentation update

Change each file in the same PR as the code, then `grep -rniE "interaction|additive single-mediator"` over `R/ man/ vignettes/ NEWS.md README.qmd CLAUDE.md _pkgdown.yml inst/ tests/` to confirm none still says `X:M` is rejected where it is now supported. Line numbers are from `origin/dev` at `2547062`; re-grep before editing. `man/` is regenerated with `devtools::document()`, never edited by hand.

| File | Change |
|---|---|
| `R/methods-pmed.R` (roxygen of the three methods plus the new `InteractionMediationData` method, the note near `:77`, and the MBCO null paragraph) | document `hold_at`, the accepted `X:M` term and the Gaussian-only scope; in the MBCO paragraph state that the null is `theta_M(h) = 0` and what `branch_lr` means then |
| `R/methods-print.R:35`, `:77-82` | the "Product of Coefficients" label and the interpretation text follow `held_at`; show the held level |
| `R/generics.R:33`, `:47`, `:64` | `:33` and `:47`: the cancellation and IE statements hold only for additive models, add the interaction case; `:64` is the latent-mediator sentence, check it still reads correctly |
| `R/classes.R:36-37` | indirect effect: with `X:M` it depends on the held level |
| `R/compute-core.R:49`, `:74`, header `:117` | comment that the slope comes from `.b_eff()`; no signature change, so no `dot-pmed_core_simple.Rd` change |
| `R/support-guard.R` header, the `:31` example list and both error messages | a treatment-by-mediator term on the outcome side is supported for Gaussian models; covariate interactions and transformed terms are not |
| `R/standardize.R:7` and `.design_column` | the "Gaussian additive models are not standardized" sentence; document the product column |
| `R/sensitivity-catalog.R:30` | "no interaction" stays true for the sensitivity tools; state it and name #192 |
| `R/sensitivity-probability.R:323-324`, the roxygen near `:712` and `:770` | keep the V1 limit; add that `pmed()` supports `X:M` for Gaussian models |
| `vignettes/troubleshooting.qmd:41-46` | the error example is exactly `X:M`; replace with `X:C` or `I(M^2)`, update cause and fix, add the Gaussian-only message |
| `vignettes/cookbook.qmd:85` | remove interactions from the rejected list; add a worked example with `hold_at` |
| `vignettes/introduction.qmd:28`, `vignettes/technical-note-estimand.qmd:34` | keep the additive statement, add one sentence on the interaction case |
| `vignettes/technical-note-estimand.qmd` (new section) | derive `P_med(h)`, both levels, `b_eff`, the MBCO centering and the IE definition |
| `vignettes/sensitivity-analysis.qmd:74-76` | claim unchanged; confirm the wording |
| `tests/testthat/test-support-guard.R:65`, `test-sensitivity-probability.R:134-140` | update as in tests 8 and 9 |
| `NEWS.md` | bullet under "# probmed (development version)": `X:M`, `hold_at`, Gaussian only, parallel and sensitivity paths unchanged. Leave the historical line near `:367` |
| `README.qmd` (then render `README.md`) | edit only if it lists supported model structures; check first and say so if it does not. Never edit `README.md` directly |
| `inst/WORDLIST` | add any new term the spell check flags |
| `_pkgdown.yml` | no new topic expected; confirm the reference index still builds |
| `CLAUDE.md` | one line on `X:M` (Gaussian only, covariate interactions unsupported), the MBCO centering, and the code map if a new `R/` file is added; update the Testing file count if a test file is added |
| `.STATUS` | feature, release target, worktree |
| `tests/testthat/test-pmed-print.R` | cover the held-level display and the interpretation text for `hold_at = "x_ref"` |
| `docs/ideas/probmed-paper-gap.md` | it lists the interaction slice as a gap; note its status after the feature ships (currency check first) |
| `tasks/todo.md:104` | keep the checked item as history; add a dated note |

Doc currency check before editing: `git log -1 -- <file>` for each file, and report which were already current.

## Verification before a PR

- Full suite with `NOT_CRAN=true` in this worktree, with counts; `scripts/run-tests-no-skip.R` on the release-gate files.
- Layer B (`scripts/parity-manuscript.R`) unchanged. Recorded 2026-12-20 on macOS arm64 (`tasks/plan-parity-gate.md`): 22 rows, 0 accuracy FAIL, 0 DRIFT; rerun before the PR and quote the output.
- `rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "error")` and the vignette build.
- Mutation checks as in test 12.
- A blind `probmed-reviewer` pass on the final spec revision before code, and on the diff before the PR.
- No CRAN, release or merge-to-`main` step is part of this spec.
