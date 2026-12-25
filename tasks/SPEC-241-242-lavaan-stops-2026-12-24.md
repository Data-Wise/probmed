# SPEC: lavaan fixes: two clear stops (#241, #242) and missing intercepts (#243)

Status: rev 2, 2026-12-24, after the one review. All three rules are approved by the author for 0.7.4 (2026-12-24). Built 2026-12-25 at the author's request (`R/`, `tests/testthat/test-sem-extracts.R`).

## Problem

Simulated data, n = 400, seed 1, `dev` f9587eb (`R/` equals v0.7.3), medfit 0.21.3.9000, lavaan 0.7.3.

**#241, `standardized = TRUE`.** The extract holds standardized paths but raw data and a raw covariance matrix.

| Method | Single mediator | Parallel mediators |
|---|---|---|
| `plugin` | correct | correct |
| `parametric_bootstrap` (default) | stops, `subscript out of bounds` | **wrong interval**: [0.539, 0.620]; the same model fitted to standardized columns gives [0.560, 0.606] |
| `nonparametric_bootstrap` | **wrong estimate and interval**: 0.5205 [0.5091, 0.5318]; the exact value is 0.5661 | stops, message about weights |
| `mbco` | stops, message about a design column | stops, message about weights |
| `model_bootstrap` | estimate, no interval | not available |

The parallel default-method error was found while writing this spec; it is not in #241 yet. It draws standardized paths with raw standard errors.

**#242, covariates.** `model_bootstrap` looks up `m_C` and `y_C`; SEM extracts name them `M~C` and `Y~C`. Every draw fails and the interval is `NA`. `medfit::fit_sem()` extracts (`source_package = "medfit"`) fail the same way, so the check must not depend on lavaan.

**Missing intercepts (#243, found by the review).** SEM extracts, lavaan and `medfit::fit_sem()`, carry no `m_(Intercept)` or `y_(Intercept)`, even with `meanstructure = TRUE`. `.design_matrices()` then leaves out the intercept column, and the two refitting bootstraps refit through the origin. This affects ordinary **raw** single-mediator extracts whenever the variables are not centered. v0.5.0, v0.6.0 and v0.7.0 also give wrong values. MBCO adds the column itself, and parallel mediators refit with intercepts.

n = 400, X mean 3, M = 5 + .4X + e, Y = 10 + .3M + .2X + e, 500 draws, seed 1:

| Extract | `nonparametric_bootstrap` | `model_bootstrap` |
|---|---|---|
| formula interface (reference) | 0.5344 [0.5177, 0.5520] | 0.5340 [0.5216, 0.5486] |
| lavaan or `fit_sem()`, today | **0.7255 [0.7100, 0.7405]** | 0.5342 [**0.5231, 0.5439**], too narrow |
| lavaan or `fit_sem()`, rule 3 tried in memory | 0.5344 [0.5177, 0.5520] | 0.5342 [0.5217, 0.5487] |

Coverage of the closed form on 150 datasets (200 draws, `n_sim = 2000`, target 0.95): nonparametric 0 today and 1.00 with rule 3; model bootstrap 0.873 today and 0.927 with rule 3 (Monte Carlo SE about 0.02 to 0.03).

## Rules

1. **Standardized extract.** For `source_package == "lavaan"` and any method except `plugin`, stop before any random draw or refit if either holds:
   - a residual variance stored in `@estimates` (`M~~M`, `Y~~Y`, one per mediator) differs from the square of the matching residual SD slot by more than a relative 1e-8. medfit keeps the raw variance in `@estimates` and puts the standardized SD in the slot. In 9 fit settings (ML, MLR, GLS, ULS, Wishart, EQS, `fixed.x = FALSE`, `std.ov`, mean structure), single and parallel, the difference was exactly 0 for raw extracts and at least 0.1% on the SD scale for standardized ones;
   - single mediator only: `m_<treatment>` or `y_<mediator>` is missing from `@estimates`. This covers a labeled residual variance, which has another name.
2. **Missing design coefficient.** In `model_bootstrap`, any source: stop before the draws if a design column other than the intercept has no coefficient (`NA` from `.split_coefs()`).
3. **Intercepts for SEM extracts.** For `source_package` `"lavaan"` or `"medfit"`, both refitting bootstraps use designs with an intercept column (`.mbco_with_intercept()`, as MBCO does). In `model_bootstrap` the missing intercept coefficient is 0: these models are Gaussian, and a constant shift changes neither the refitted slopes and residual SDs nor P_med. `lm`/`glm` extracts are untouched, including fits without an intercept.

Messages (final wording at build time):

- Rule 1: "This lavaan extract has standardized coefficients, but its data and covariance matrix are not standardized, so method = "..." would mix two scales. Use method = "plugin", or standardize the columns before fitting the model and extract with standardized = FALSE."
- Rule 1 through the missing name alone: the same advice, saying the extract "has no coefficient named `m_X`", which also happens for a latent or ordered variable.
- Rule 2: names the columns and says "Use method = "parametric_bootstrap", "nonparametric_bootstrap" or "mbco"." Naming the nonparametric bootstrap is right only together with rule 3.

## Where

- `R/support-guard.R`: one helper for rule 1, which accepts a `NULL` residual SD slot, called from `.pmed_compute()` after `.check_supported_extract()`, and from `.pmed_compute_parallel()` before `.pmed_parallel_require_reproducible()`.
- `R/compute-model-bootstrap.R`: rule 2, right after `.split_coefs()`.
- `R/compute-bootstrap.R` and `R/compute-model-bootstrap.R`: rule 3, right after `.design_matrices()`.
- `vignettes/lavaan-integration.qmd` (two passages), `NEWS.md`, `R/methods-pmed.R` help.

## Tests (written first, `skip_if_not_installed("lavaan")`)

1. Single and parallel standardized extracts: every method except `plugin` stops with the rule 1 message. The single `nonparametric_bootstrap` and parallel `parametric_bootstrap` cases must fail on today's code.
2. `plugin` on both still matches the closed form on standardized columns within Monte Carlo error.
3. No false stops: raw extracts under the 9 fit settings are not stopped by rule 1, single and parallel.
4. Workaround: columns divided by their SD but **not** centered, with `standardized = FALSE` give an interval that contains the closed form.
5. A standardized single extract with a labeled residual variance stops.
6. `model_bootstrap` with covariate `C` stops for lavaan and `fit_sem()` extracts; for `lm` with and without `C`, seeded results are unchanged.
7. Rule 3, on **uncentered** data, lavaan and `fit_sem()`, with and without `C` (`model_bootstrap` without): seeded nonparametric results equal the formula interface's; `model_bootstrap` limits agree with the formula interface's within 0.002. Both must fail on today's code.
8. Adding a constant to M and Y leaves seeded results unchanged for both methods.
9. The stops leave `.Random.seed` unchanged.

## Behavior changes

- Raw single-mediator SEM extracts get different, corrected intervals (and a corrected nonparametric estimate) unless the variables were centered. NEWS must tell users to rerun them.
- Two calls that returned a wrong interval now stop.
- `model_bootstrap` with SEM covariates now stops instead of returning an estimate with an `NA` interval.
- A standardized extract from columns that already had unit variance also stops; it needs `standardized = FALSE`.

## Not covered

- An SEM fit with an intercept fixed at 0 is refitted with a free one, as MBCO does today.
- Making `model_bootstrap` work with SEM covariates (map `M~C` to `C`): later.
- Intervals for standardized extracts: they need the scale to vary between draws; later.
- A parallel standardized extract whose residual variances are all labeled or fixed is not detected; nor is a single one whose paths are labeled `m_X` and `y_M` and whose variances are labeled. A flag set by medfit would close this; that is a change in another repository.
- `extract_mediation()` on `lm` models ignores `standardized = TRUE` without a message; also medfit.

## Process

The one review is done (verdict: not ready, because of the missing intercepts; rules 1 and 2 held up: no false stop in 11 fit settings). Next: tests first, one full check run (suite with `NOT_CRAN=true`, `rcmdcheck --as-cran`, parity script).
