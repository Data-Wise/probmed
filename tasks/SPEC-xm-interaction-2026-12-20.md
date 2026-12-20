# SPEC: treatment-by-mediator interaction (`X:M`) in `pmed()` (#192)

Status: draft rev 2, 2026-12-20. Rev 1 got a blind `probmed-reviewer` verdict of NOT READY (2 blockers, 6 majors, several minors, all folded in below). Rev 2 has not been re-reviewed. Not implemented. Source: issue #192 and the code on `origin/dev` at `2547062`. The manuscript was not checked for an interaction result.

## Goal

Let `pmed()` fit a Gaussian outcome model with an `X:M` term and report P_med at a stated treatment level.

## Scope (v1: Gaussian only)

medfit returns a different class for an `X:M` outcome (checked 2026-12-20 on medfit 0.21.3.9000):

- `medfit::extract_mediation(lm(M ~ X), model_y = lm(Y ~ X + M + X:M))` returns `medfit::InteractionMediationData`, not `MediationData`. It has no `family_m` or `family_y` slot, and `@estimates` holds the six model coefficients (`m_(Intercept)`, `m_X`, `y_(Intercept)`, `y_X`, `y_M`, `y_X:M`) plus derived entries (`a`, `b`, `c_prime`, `theta3`, `b0`). The reviewer observed a 13 x 13 `vcov` and a medfit error for a binary outcome ("Four-way decomposition ... Gaussian only").
- So v1 supports Gaussian mediator and outcome only. Binary outcomes and mediators with `X:M` need medfit support first and are out of scope. This removes the standardization questions from v1 and makes the binary claims in rev 1 moot.
- The CRAN medfit floor (0.21.3) may lack this class. Unverified; the implementation must check the DESCRIPTION floor.

| Path | In v1 | Change |
|---|---|---|
| `pmed()` methods (formula, extract, generic) | yes | accept `InteractionMediationData`; read the six model coefficients by name from `@estimates`, ignore the derived entries; take the covariance block for those six only |
| Formula guard (`.check_supported_formulas`) | yes | allow the literal label `X:M` or `M:X` on the **outcome** side only. A variable-set rule would admit `I(X*M)`, `X:I(M^2)` and `log(X):M`, so match labels literally. The mediator formula still rejects any interaction |
| Extract guard (`.check_supported_extract`, `.offending_terms`) | yes | same literal allowance on `outcome_predictors` |
| `.covariate_terms` (`support-guard.R`) | yes | must not count `X:M` as a covariate (it would trigger standardization and demand data) |
| `.design_column()` (`standardize.R`) | yes | `"X:M"` currently evaluates `:` as a range and silently returns `1 2 3 4`; build interaction columns as the product of the two columns |
| Plugin, parametric bootstrap, nonparametric bootstrap | yes | per-draw `b_eff = y_M + y_X:M·h` |
| `model_bootstrap` | yes | after `dy[, med] <- m_star` (`R/compute-model-bootstrap.R:92`) recompute the `X:M` column from the new `M*`. Rev 1's reviewer measured SE of theta(1) over 3000 draws: 0.0944 with the stale column, 0.0767 recomputed, 0.0746 analytic |
| MBCO | yes | centered reparametrization, with the reproducibility check run on the uncentered design first (see Design) |
| Core `.pmed_core_simple()` | needs a held-level input | see Design |
| Parallel mediation | no | no probmed guard exists; medfit stops first for continuous X ("Can't find method for pmed(<JointMediationData>)"). No change; do not promise a message |
| `pmed_sensitivity()` / `pmed_probability_sensitivity()` | no | the `PmedResult` route reaches `.pps_check_eligible` and then `.check_supported_extract` (`sensitivity-probability.R:275`), so relaxing the shared guard would silently drop today's rejection. Add an explicit interaction check in `.pps_check_eligible` that keeps the current message. Keep the existing `InteractionMediationData` stop at `:323-324` |

## Estimand

For `E[Y | X, M] = i + c'·X + b·M + d·X·M`, the mediator slope at held level `h` is `theta_M(h) = b + d·h`. For homoskedastic Gaussian models

`P_med(h) = Phi( a·(x_value - x_ref)·theta_M(h) / sqrt(2·(theta_M(h)^2·sigma_M^2 + sigma_Y^2)) )`.

Rev 1 reviewer check: simulation at n = 4e6 (SE 2.5e-4) gave hold at 2: closed .7335, direct .7333, core with `b_eff` .7339; hold at 0: closed .6303, direct .6305, core .6302.

Hold at `x_value` is Definition 1 and the default. Hold at `x_ref` is `P(Y(x*, M(x)) > Y(x*, M(x*)))`. With `d = 0` the two coincide **for Gaussian models only**; rev 1's statement that they always coincide is false for a binary outcome (the reviewer's logit case gave .5101 against .5567), which is one more reason binary is out of v1.

## Design

- **Core input.** The core applies `c_prime·x_value`. Holding at `x_ref` needs the direct term at `x_ref`, so the core gains one argument, `x_hold` (default `x_value`), used for both `c_prime·x_hold` and the slope. For Gaussian models `c_prime` cancels, so results do not change, but the argument keeps the core correct for any later family. Rev 1's "core needs no change" is retracted.
- **API.** `hold_at = c("x_value", "x_ref")` on the `pmed()` methods, default `"x_value"`. With no interaction it has no effect on Gaussian models. `PmedResult` records the held numeric level in `@diagnostics$held_at` (no new slot); `print()` and `summary()` show it only when an interaction is present.
- **Indirect effect.** `ie_estimate`, the IE interval and the bootstrap IE draws use `a·b` with the `X = 0` slope today (`compute-core.R:72`, `compute-bootstrap.R:74` and `:220`, `compute-model-bootstrap.R:77` and `:145`, `compute-mbco.R:146`). With an interaction they must all use `a·theta_M(h)`, or the methods disagree (centered MBCO already yields `a·theta_M(h)`). Documented at `classes.R:36-37`, `generics.R:47` and in `print()`.
- **MBCO.** Centering the interaction column at the held level, `(X - h)·M`, makes `theta_M(h)` the main-effect coefficient of `M`; the reviewer showed this is exact (`Y - theta·M` on the centered design equals the uncentered model with `b = theta - d·h`) and that the likelihood ratio needs only the design and the SSE quadratics, no covariance. `.mbco_free_fit` fails on the centered design ("does not reproduce ... `y_M`"), so run its reproducibility check on the uncentered design and recenter afterward.

## Open questions

1. Where does the `InteractionMediationData` to `PmedResult` conversion live: a new `pmed()` method on that class, or a shim that builds the fields the compute paths read? Recommendation: a new method plus a small internal accessor returning `(a, b_eff, c_prime, sigma_m, sigma_y, six-coefficient covariance)`, so the compute paths stay unchanged apart from reading it.
2. Does `ie_estimate = a·theta_M(h)` match what readers expect, or should the result also report the effect at the other level? Recommendation: report the held level only; users call `pmed()` twice.
3. Is the extension in the manuscript? Not checked. If Definition 1 is stated for additive models only, NEWS and the vignette must say this is an extension.
4. Release target: recommendation 0.7.0 (new argument, new accepted class, new estimand variant).
5. medfit floor: does 0.21.3 on CRAN have `InteractionMediationData`? If not, raise the floor in DESCRIPTION.

## Tests (test first)

1. Closed form: Gaussian fit with `X:M`, both `hold_at` levels, plugin within 4 SE of the formula, SE computed in the test from the chosen `n_sim` (use a size that fits memory; 2e7 is heavy, so 5e6 or chunked draws).
2. Positive control: simulate from known `(a, b, d, c', sigma_M, sigma_Y)` at a fixed seed and require `|estimate - P_med(h)| < 0.02` for both levels at n = 5000.
3. Coincidence at `d = 0`: simulate data with `d = 0`, fit the interaction model, and require both holds within the interval Monte Carlo and sampling error of the additive model's estimate. Do not condition on the fitted `d` being zero.
4. MBCO: limits at both levels against a new independent oracle that builds the constrained fit from the design with the interaction column. `parity_mbco_interval()` takes sufficient statistics for a two-regressor, no-covariate design (`helper-parity.R:244`) and cannot be reused; point estimate equals the closed form to 1e-12.
5. Bootstrap methods: unit test the `b_eff` assembly helper with no RNG. For `model_bootstrap`, a test that the `X:M` column is recomputed (SE of `theta_M(1)` within 5% of analytic over 3000 draws on a fixed seed).
6. IE consistency: for every method, `ie_estimate` equals `a·theta_M(h)`.
7. Guards: `I(M^2)`, `X:C`, `M:C`, `X:M:C`, `log(X)`, `I(X*M)`, `X:I(M^2)`, `log(X):M` stop; `X:M` in the mediator formula stops; the message names the unsupported term. Update `test-support-guard.R:65`, which asserts `X:M` is rejected.
8. Sensitivity routes: a `PmedResult` built from an interaction fit is rejected by `pmed_sensitivity()` and `pmed_probability_sensitivity()` with the existing message (update `test-sensitivity-probability.R:134-140` if its wording changes).
9. `.design_column("X:M", d)` returns the product, not a range.
10. Planted defect: drop `d·h` from `b_eff` and require test 1 to fail; leave the `X:M` column stale in `model_bootstrap` and require test 5 to fail.

## Documentation update

Change each file in the same PR as the code, then `grep -rniE "interaction|additive single-mediator"` over `R/ man/ vignettes/ NEWS.md README.qmd CLAUDE.md _pkgdown.yml` to confirm none still says `X:M` is rejected where it is now supported. Line numbers are from `origin/dev` at `2547062`; re-grep before editing.

| File | Change |
|---|---|
| `R/methods-pmed.R` (roxygen, three methods; also the note near `:77`) | document `hold_at` and the accepted `X:M` term; regenerate `man/pmed.Rd` with `devtools::document()` (never edit `man/` by hand) |
| `R/generics.R:33`, `:47`, `:64` | `:33` and `:47`: the cancellation and IE statements hold only for additive models, add the interaction case; `:64` is the latent-mediator sentence, check it still reads correctly |
| `R/classes.R:36-37` | the indirect-effect description: add that with `X:M` it depends on the held level |
| `R/compute-core.R:117` and the `x_hold` argument | internal docs; regenerates `man/dot-pmed_core_simple.Rd` |
| `R/support-guard.R` header and both error messages | say the treatment-by-mediator term on the outcome side is supported; covariate interactions and transformed terms are not |
| `R/standardize.R:7` | "Gaussian additive models are not standardized": add the interaction case |
| `R/sensitivity-catalog.R:30` | "no interaction" stays true for the sensitivity tools; state it and name #192 |
| `R/sensitivity-probability.R:323-324` and the roxygen near `:770` | keep the V1 limit; add that `pmed()` supports `X:M` for Gaussian models |
| `vignettes/troubleshooting.qmd:41-46` | the error example is exactly `X:M`; replace with `X:C` or `I(M^2)` and update cause and fix |
| `vignettes/cookbook.qmd:85` | remove interactions from the rejected list; add a worked example with `hold_at` |
| `vignettes/introduction.qmd:28`, `vignettes/technical-note-estimand.qmd:34` | keep the additive statement, add one sentence on the interaction case |
| `vignettes/technical-note-estimand.qmd` (new section) | derive `P_med(h)`, both levels, the centering used by MBCO, and the IE definition |
| `vignettes/sensitivity-analysis.qmd:74-76` | claim unchanged; confirm the wording |
| `tests/testthat/test-sensitivity-probability.R:134-140`, `tests/testthat/test-support-guard.R:65` | update as in tests 7 and 8 |
| `NEWS.md` | bullet under "# probmed (development version)": `X:M`, `hold_at`, Gaussian only, parallel and sensitivity paths unchanged. Leave the historical line near `:367` |
| `README.qmd` (then render `README.md`) | edit only if it lists supported model structures; check first and say so if it does not |
| `_pkgdown.yml` | no new topic expected; confirm the reference index still builds |
| `CLAUDE.md` | one line on `X:M` (Gaussian only, covariate interactions unsupported) and the MBCO centering; update the Testing section's file count if a test file is added |
| `.STATUS` | feature, release target, worktree |
| `tasks/todo.md:104` | keep the checked item as history; add a dated note |

Doc currency check before editing: `git log -1 -- <file>` for each file, and report which were already current.

## Verification before a PR

- Full suite with `NOT_CRAN=true` in this worktree, with counts; `scripts/run-tests-no-skip.R` on the release-gate files.
- Layer B (`scripts/parity-manuscript.R`) unchanged: 22 rows, 0 accuracy FAIL, 0 DRIFT on macOS.
- `rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "error")` and the vignette build.
- Mutation checks as in test 10.
- A blind `probmed-reviewer` pass on this rev 2 before code, and on the diff before the PR.
- No CRAN, release or merge-to-`main` step is part of this spec.
