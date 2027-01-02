# CLAUDE.md for probmed

Guidance for Claude Code in this repo. Current state, research lines and holds live in `.STATUS` (single source).

## What this is

R package computing **P_med**, a scale-free probabilistic effect size for causal mediation (P_med in [0, 1]); S7 classes; GLM/lavaan models via **medfit**; Gaussian and binary outcomes. Since ADR-003 (2026-12-14) the package was core-only; ADR-004 (2026-12-15) releases the core plus the restored items as 0.6.0. `main` and `dev` export `pmed()`, `PmedResult`, `extract_mediation()`, the sensitivity tools (`pmed_sensitivity()`, `pmed_probability_sensitivity()`, `sensitivity_catalog()`, `sensitivity_info()`, with `PmedSensitivity` and `PmedProbabilitySensitivity`), parallel mediation and the `multilevel_designs` data. Release 0.7.0 adds a treatment-by-mediator interaction `X:M` for Gaussian models under all five methods (#192; argument `outcome_treatment` sets the outcome-model treatment level `h`; a bare `InteractionMediationData` must pass the strict unweighted refit check in `.pps_unweighted_check(strict = TRUE)`, #211; MBCO re-centers the interaction column at `h`, `(X - h)*M`, so its null is `theta_M(h) = 0`; a mediator or outcome with at most two values stops; spec `tasks/SPEC-xm-interaction-2026-12-20.md`). The other extension estimators (gauge, incremental, Sobol, Wasserstein, rg-flow) exist only in the GitHub releases v0.3.0 to v0.4.2 and in the local research repository `~/projects/research/probmed-research` (no remote; never push from it).

For treatment X (treated `x`, control `x*`), mediator M, outcome Y:

- P_med = P(Y(x, M(x)) > Y(x, M(x*))) + ½·P(Y(x, M(x)) = Y(x, M(x*)))
- Treatment is held at `x` for **both** potential outcomes; only the mediator varies (draws independent). The direct effect `c'` cancels, so P_med is mediation-only. > 0.5 = positive mediation; 0.5 = null.
- Computed by `.pmed_exact()` (`R/evaluator.R`), the default since 0.9.0 (#190). `evaluator = "simulate"` uses `.pmed_core_simple()` (`R/compute-core.R`) and gives the results of 0.8.0, for one mediator with the plug-in and the bootstraps. Both match manuscript Definition 1.

## Commands

```r
remotes::install_deps(dependencies = TRUE)
devtools::load_all(); devtools::document(); devtools::test()
rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "error")
pkgdown::build_site()
```

Run covr with `NOT_CRAN=true`; otherwise `skip_on_cran()` tests are skipped and coverage reads low.

## Coding standards

- R >= 4.1.0, native pipe `|>`, tidyverse style, S7 for classes.
- Always namespace non-base calls: `package::function()`.
- Naming: functions/args/properties snake_case; internals dot-prefixed (`.pmed_core_simple()`); S7 classes CamelCase (`PmedResult`).
- **Scalar branches:** never `ifelse(scalar, vec, vec)` (returns length 1; it made corner-EIF weights one constant per fold from PR #8 to PR #34). Use `if (z == 1) p1 else 1 - p1`.
- Check an estimator by simulation against exact truth with a positive control, never against its own grid.

## Code map

```text
R/
├── aaa-imports.R, probmed-package.R, zzz.R, utils.R   # imports, docs, .onLoad, helpers
├── classes.R, generics.R, data.R                      # PmedResult, pmed() generic, multilevel_designs
├── methods-pmed.R, methods-print.R                    # pmed() methods; print/summary/plot
├── methods-result.R                                   # confint() and as.data.frame() (#195), with their warnings
├── compute-core.R                                     # dispatch, plug-in, simulated P_med
├── evaluator.R                                        # `evaluator` argument (#190): `.pmed_exact()`, `.check_evaluator()`
├── compute-bootstrap.R                                # parametric + nonparametric bootstrap; `.draw_coefs()` draws from the correlation matrix; `.draw_from_design()` draws from the weighted design when `.covariance_unusable()` (binary models), gated by the strict refit check
├── residual-sd.R                                      # one mediator: the default method draws the residual variances (`.residual_sd_plan()`); SEM variances by medfit's record `residual_params` (`.residual_params()`), without it by name only, else fixed with a warning (ADR-006); several mediators of an SEM: `.draw_recorded_variance()` draws `b'Wb` with the matrix of the fit
├── compute-parallel.R, compute-parallel-mbco.R        # parallel mediation (joint P_med); `.parallel_terms_stop()` stops on transformed treatment or mediator terms
├── sensitivity.R, sensitivity-probability.R           # pmed_sensitivity(), pmed_probability_sensitivity(); its plot() and autoplot() methods
├── sensitivity-plot.R                                # what a plot shows, as data (`.pps_plot_spec()`); conversion to medfit's `SensitivityPlotData` (>= 0.28.0, looked up at run time); older drawing without it
├── sensitivity-catalog.R                              # sensitivity_catalog(), sensitivity_info()
├── compute-model-bootstrap.R                          # method = "model_bootstrap"
├── compute-mbco.R, compute-mbco-verified.R            # MBCO intervals (designs from `.design_matrices()`, not coefficient names; `.mbco_center_xm()` centers `X:M` at `h`)
├── parallel-covariance.R                             # several mediators: residual correlation with the trace of the product of the residual projections (own residuals; never one regression on all covariates), `.parallel_covariance()` gives the matrix the default method draws from (`lm()`, SEM, robust SEM); `.draw_mediator_variance()` draws the mediators' part of the variance (one chi-square with equal covariates, new projected errors otherwise); not used by `"mbco"` (tasks/SPEC-correlated-mediators-2026-12-30.md); `.stated_zero_covariance()` reads medfit's `residual_cov`: a 0 stated for every pair replaces the covariance of the data; `.stated_covariance()` gives the matrix and degrees of freedom for SEM fits, where robust standard errors keep their own matrix (tasks/SPEC-stated-zero-covariance-2026-12-31.md, tasks/SPEC-stated-zero-covariance-sem-2027-01-01.md)
├── model-covariance.R                                # several mediators: what an SEM model says about the residual covariances, from medfit's record (`.covariance_record()`): one source for all pairs (`.model_covariance()`), stop for pairs left out beside a stated 0, test of stated zeros (`.zero_test()`), stop for latent variables that add to a residual variance (`.latent_covariance_stop()`), recognition of standardized extracts (`.standardized_parallel()`, by `residual_params$standardized` where recorded; tasks/SPEC-0.14.0-2027-01-01.md)
├── mbco-parallel-limits.R                             # parallel MBCO limits (#248): `.pl_limits()`, branch and bound with a lower bound of the LR; derivation in `tasks/DERIVATION-parallel-mbco.md`; limits only withheld or certified
├── mbco-ie-limits.R                                   # one-mediator MBCO limits of a*b: quartic root, checked against the accepted region (#248)
├── xm-interaction.R                                   # X:M support (#192): `.b_eff()`, `.xm_hold()`, `.xm_as_mediation()`, marker `probmed_xm`
├── refit-check.R                                      # refit agreement check for extracts (#209, #216, #218); `.sem_refit_note()` warns when the nonparametric refit has other paths than an SEM (#219)
├── nie.R                                              # natural indirect effect (#191): `.nie_binary()`, `.nie_risk()`; `.attach_nie()` at the exit of both dispatchers; `.nie()` reads old results
├── extract-stops.R                                   # stops for models computed wrongly (#247): factor coding, hidden products, transformed mediators, a coefficient for every arm
├── product-column.R                                   # stop on a hand-built `X*M` covariate (#219)
├── fit-stop.R                                         # stops for inaccurate coefficients (condition number with intercept above 1e14, `.design_condition()`) and binary models that did not converge
└── support-guard.R, separation.R, standardize.R       # pre-RNG family guard (`.offending_columns()` finds non-additive terms in an extract's coefficient names, #233), LP separation on an orthonormal basis of the columns, standardization, `.design_matrices()`; `.label_parts()` reads coefficient labels: text from the data is matched, never parsed or evaluated
```

Model extraction lives in **medfit** (`extract_mediation()` re-exported; returns `medfit::MediationData`). probmed's bootstrap is its own (`R/compute-bootstrap.R`), not `medfit::bootstrap_mediation()`. Requires medfit >= 0.32.0 since 0.14.0, a GitHub and r-universe release: CRAN has 0.21.3, so `DESCRIPTION` has `Remotes: Data-Wise/medfit@v0.32.0`, which must go before a CRAN submission (not `@*release`: `remotes` resolves that to medfit 0.3.2). Code for extracts without `residual_cov` or `residual_params` stays, for saved objects.

| Generic | Returns | Notes |
|---------|---------|-------|
| `pmed()` | `PmedResult` | `estimate`, `ci_lower`, `ci_upper`, `boot_estimates`, `ie_estimate` (coefficient product), `nie_estimate` (response scale, with bounds and draws) |
| `pmed_sensitivity()` | `PmedSensitivity` | additive bias on an indirect/total ratio |
| `pmed_probability_sensitivity()` | `PmedProbabilitySensitivity` | residual-correlation and cross-world scenarios |

## Computation methods (`pmed(method = )`)

| Method | Description | Use when |
|--------|-------------|----------|
| `"plugin"` | Point estimate only | Quick checks |
| `"parametric_bootstrap"` | Sample from N(theta, Sigma), and the residual variances | Default, fast |
| `"nonparametric_bootstrap"` | Resample data, refit | Normality questionable |
| `"mbco"` | Deterministic LR-inversion interval (Tofighi & Kelley 2020), nloptr inner solver | Gaussian + covariates. No undercoverage failure detected under the study's decision rule (not a uniform guarantee: the manuscript's misspecified Mechanism 5 undercovers at 92.45% to 93.95%); conservative (up to ~1-α²) near the double null; `@diagnostics$pmed$near_double_null` flags its core. Calibrated cutoffs rejected (`docs/reports/MBCO-NULL-T5-FEASIBILITY-2026-10-14.md`) |
| `"model_bootstrap"` | Simulate M, then Y given M*, refit; >= 99% valid draws | Binary M/Y with covariates; coverage: `docs/reports/CALIBRATION-2026-10-14.md`. Gaussian M and Y at N = 1000 is INCONCLUSIVE and leans low (0.9345 [0.9228, 0.9449]); the research record (I4, s6/N = 1000) reports about 0.011 below the exact reference, not re-run here |

## Testing

- Target > 90% overall, 100% for the P_med core.
- `tests/testthat/`: one `test-<topic>.R` per `R/` area (58 test files, 8 helpers). `test-evaluator.R` compares every exact draw with oracles rebuilt from the same resamples. `test-pmed-estimand.R` is the estimand gate (closed form, c'-invariance, IE = a*b).
- `test-parity-gate.R` with `helper-parity.R` (#181) is the numerical parity gate: closed-form, independent-oracle (MBCO helper solver, parametric-bootstrap percentiles) and outcome-shift pin checks on a seeded Gaussian stand-in. The heavy tier sits under `skip_on_cran()` and runs with no skips in the release gate. Layer B, `scripts/parity-manuscript.R` (the manuscript's Imagery calls on `RMediation::memory_exp`, loaded at runtime; the paper's values were simulated, so they run with `evaluator = "simulate"`, and the exact values and the sensitivity figure have accuracy rows), is a manual release step, also run on Linux and Windows by `.github/workflows/parity-manuscript.yaml` (a pull request touching the script, the helper or the MBCO and core code, or by hand; the R-CMD-check jobs skip `test-parity-manuscript.R` because `scripts/` is not in the built package): run `Rscript scripts/parity-manuscript.R` before a release PR, copy the step into that release's `tasks/plan-release-*.md`, and report every DRIFT row in the PR. Accuracy rows (dataset pin, OLS sigma, plugin and binary against exact references, MBCO against an independent solver and a raw-data profile) set the exit status; drift rows never do (they include the supplement's eight classrooms). Its pure functions are tested in `test-parity-manuscript.R` (spec `tasks/SPEC-parity-t5-2026-12-19.md`).

## Ecosystem

probmed is an application package in the mediationverse (medfit foundation, RMediation CIs, medrobust sensitivity, medsim simulation; all under `github.com/data-wise/`). Cascade checklist: `CASCADE-PLAN-2026-06-25.md` in the research repository (moved out of `docs/` in #129). Each package's own `.STATUS` is the source of truth for its state. Manuscript source: `~/projects/research/pmed/` (target *Psychological Methods*).

## Git workflow

- `main` protected (PR required, no force-push/deletion; required check `ubuntu-latest (release)`; admin override available). `dev` = integration. `gh-pages` = pkgdown. `feature/*` = worktrees.
- **CI policy (2026-10-21):** hosted R-CMD-check (macOS, Windows, Ubuntu release/devel/oldrel-1) runs on PRs to `main` and stays the required gate. The local gates (`scripts/check-full-local.sh`, `scripts/check-container-local.sh`) are optional pre-flight tools, not required checks; the author judged them too slow to replace hosted CI. Branch protection is unchanged.
- **Local Linux gate (optional):** `scripts/check-container-local.sh [--pr N]` runs `R CMD check` in Docker for R release, oldrel-1 and devel on the exact `HEAD` export. It is not required; hosted CI is. Needs Docker running.
- **`production` branch (retired 2026-12-14):** the generated CRAN-core branch and `codex/cran-eight-core` were deleted from `origin` once `main` became core-only (ADR-003). Both tips are kept in the local research repository. A future CRAN candidate is built from reviewed `main`; `tasks/plan-cran-production.md` steps that mention `production` and `scripts/make-cran-core.sh` are historical until that candidate is planned.
- **Holds:** PRs #54/#55 were merged on 2026-10-21 at the author's instruction; the scientific hold on the boundary diagnostics is NOT cleared (the frozen bias gate was shown infeasible; see `REPORT-boundary-point-risk-2026-10-21.md` in the research repository). v0.4.0, v0.4.1 and v0.4.2 are GitHub releases only: no CRAN or manuscript submission is authorized until the author says so at the time.

- **Site flavors (2026-12-14):** `dev` and `main` carry identical site sources with the release wording (home page, README, `_pkgdown.yml`, `vignettes/introduction.qmd`). The Dev site build rewrites the dev wording (install from `probmed@dev`, the "Release build" link in the home sidebar's package link list becomes "Dev build") in its disposable CI checkout with `scripts/apply-dev-flavor.R`, so a `dev` to `main` sync no longer conflicts on those files. Change a flavored sentence in the release wording and update the rule in that script if it moves.
- **Release gate (ADR-004, accepted):** `.github/workflows/release-gate.yaml` runs `scripts/release-gate.R` (G0, G1, G2, G4, G5, G10; G2 and G4 are version-scoped since #183: G4 requires the first NEWS section to name every restored item for 0.6.0 and otherwise each export and data set new against the base branch, and G2 exempts historical wording such as "added in version X"), builds both site flavors with `scripts/build-flavor-sites.sh` and checks them with `scripts/check-built-site.R` (G9), and fails on any skipped test (`scripts/run-tests-no-skip.R`, which runs `test-docs-site.R`, `test-release-version.R`, `test-parity-gate.R`, `test-parity-manuscript.R`, `test-core-exports.R` and `test-release-gate.R`). The pkgdown workflow and the gate share `scripts/prepare-site-flavor.R`. It is a required check on `main` (with `ubuntu-latest (release)`) since 2026-12-15, so a pull request into `main` cannot merge without it unless the admin override is used.
- **Versions (2026-12-14):** `main` carries a release version; `dev` may carry a development version such as `0.5.0.9000` after a release. `tests/testthat/test-release-version.R` fails a pull request into `main` whose `DESCRIPTION` has a fourth version component, because pkgdown's `auto` mode would write the release site to `docs/dev`. Take the release version from `.STATUS` and set it before the release pull request.

**Version**: `main` is 0.14.0 (tag `v0.14.0`, GitHub release 2027-01-02, a GitHub-only minor release that changes results: with several mediators P_med follows what a lavaan or `fit_sem()` model says about the residual covariances, the default method draws the residual variances and covariances of such fits, standardized lavaan extracts work with `"plugin"` only, latent variables that add to a residual variance stop, and medfit >= 0.32.0 is needed; 0.13.0, tag `v0.13.0`, GitHub release 2027-01-01, a GitHub-only minor release that changes results: P_med and the default intervals use the correlation of the mediators' residuals, the default method draws the residual variances, `residual_cov = M1 ~~ 0*M2` of medfit is respected, and more models with wrong results stop; 0.12.0, tag `v0.12.0`, GitHub release 2026-12-30, a GitHub-only minor release: new limits for parallel `"mbco"` (#248) with an interval for the natural indirect effect, and a warning for correlated mediator residuals; no estimate changes; known problems in NEWS: the default P_med interval for strong effects, correlated mediators, and lavaan fits without `M1 ~~ M2`; 0.11.1, tag `v0.11.1`, GitHub release 2026-12-29, a GitHub-only patch release: `pmed()` stops when the covariates contain `X * M` only together (#219), and warnings are clearer for `log(M)` with an older medfit and for lavaan weights in the nonparametric bootstrap; no other number changes; 0.11.0, tag `v0.11.0`, GitHub release 2026-12-29, a GitHub-only minor release: models with nearly dependent predictors or extreme means are computed in more cases, and stop where the fit is not accurate (some right fits stop too), the separation check is new, and lpSolve >= 5.6.18 is needed; parallel MBCO limits near zero, #248, stay a known problem; 0.10.1, tag `v0.10.1`, GitHub release 2026-12-29, a GitHub-only patch release: the default bootstrap draws its coefficients on a common scale, so default results move within simulation error and models with very different scales or extreme means are no longer wrong without a warning, and binary models with nearly dependent covariates stop; binary models without covariates and an extreme mean stay a known problem; 0.10.0, tag `v0.10.0`, GitHub release 2026-12-27, a GitHub-only minor release: the sensitivity plots draw through medfit's plot class with medfit >= 0.28.0, with `autoplot()` (#195); no number changes; 0.9.0, tag `v0.9.0`, GitHub release 2026-12-27, a GitHub-only minor release that changes results: `pmed()` computes P_med exactly by default (#190), and `evaluator = "simulate"` gives the results of 0.8.0 apart from bug fixes; 0.8.0, tag `v0.8.0`, GitHub release 2026-12-26, a GitHub-only minor release: `pmed()` also reports the natural indirect effect (#191), and `PmedResult` has `confint()` and `as.data.frame()` (#195); P_med results are unchanged; 0.7.6, tag `v0.7.6`, GitHub release 2026-12-26, a GitHub-only patch release: more models that gave a wrong P_med now stop (#247), and so do fits with weights or an offset that medfit recorded (#219); 0.7.5, tag `v0.7.5`, GitHub release 2026-12-25, a GitHub-only patch release: one-mediator MBCO limits that were wrong or missing near a residual variance of 1 (#251) or with small paths (#248, one mediator only), and warnings when the parallel residual-correlation check cannot run (#247) and when an SEM refit moves P_med (#219, #243); 0.7.4, tag `v0.7.4`, GitHub release 2026-12-25, a GitHub-only patch release: lavaan and `fit_sem()` extracts are refitted with an intercept in the two refitting bootstraps (#243), standardized lavaan extracts stop (#241), and a Gaussian model without a residual SD stops (#249); 0.7.3, tag `v0.7.3`, GitHub release 2026-12-24, a GitHub-only patch release: extracts with the treatment or mediator inside a term such as `X*poly(C, 2)` now stop (#233), and additive models with a level such as `:X` run; 0.7.2, tag `v0.7.2`, GitHub release 2026-12-23, a GitHub-only patch release: more inputs that gave a wrong or unchecked P_med now stop, and text from the data is never run as code; 0.7.1, tag `v0.7.1`, GitHub release 2026-12-21, a GitHub-only patch release: the refit agreement check for #209 and #210, with no change to estimates for extracts that pass it; 0.7.0, tag `v0.7.0`, GitHub release 2026-12-21, a GitHub-only minor release adding the `X:M` interaction; 0.6.2, tag `v0.6.2`, GitHub release 2026-12-20, a GitHub-only patch release of documentation and internal fixes with no change to any estimate; 0.6.1, tag `v0.6.1`, GitHub release 2026-12-17, a GitHub-only patch release of bug fixes in MBCO and parallel mediation; 0.6.0, tag `v0.6.0`, GitHub release 2026-12-15, added the restored sensitivity tools, parallel mediation and `multilevel_designs` under ADR-004 and its G0 exception for `main`, the Release site, GitHub releases and r-universe) and `dev` is 0.14.0.9000. Not on CRAN. A CRAN release is planned in `tasks/plan-cran-production.md` and is not authorized to submit without the author's go-ahead at each step.

## Harness: probmed development

**Goal:** a spec -> plan -> test-first build -> local checks -> adversarial review loop for probmed's estimators, sensitivity analyses and tests.

**Orchestrator:** `probmed-orchestrator` (agents `probmed-builder`, `probmed-tester`, `probmed-reviewer`; skills `probmed-local-checks`, `probmed-math-review`; all under `.claude/`). Use it for spec, plan, build, check and review work; answer trivial questions directly.

**Change history:**
| Date | Change | Target | Reason |
|------|--------|--------|--------|
| 2026-12-11 | Initial setup | All | Codify the workflow used for #75 (spec, review, tests first, mutation checks, local checks) |
| 2026-12-16 | Report contract: `Source:` and `Verdict:` lines, staleness rules, `_agents_workspace/` | `.claude/skills/probmed-orchestrator/`, `.claude/agents/` | Adopted from medfit's harness so a stale PASS cannot reach Phase 5 |
