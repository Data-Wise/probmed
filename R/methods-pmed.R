#' Compute P_med from Formula
#'
#' @name pmed-formula
#' @param object Formula for outcome model (Y ~ X + M + C)
#' @param formula_m Formula for mediator model (M ~ X + C). The response of each
#'   formula must be the name of a column of `data`; add a transformed outcome
#'   such as `log(Y)` to `data` as its own column.
#' @param data Data frame
#' @param treatment Character: treatment variable name
#' @param mediator Character: mediator variable name
#' @param family_y Outcome family (default: gaussian()). Use numeric or logical 0/1 data for binary responses.
#' @param family_m Family for mediator model (default: gaussian())
#' @param x_ref Reference treatment value (default: 0)
#' @param x_value Treatment value (default: 1)
#' @param method Inference method: "parametric_bootstrap", "nonparametric_bootstrap",
#'   "plugin", "mbco", or the opt-in "model_bootstrap" (see Details).
#' @param n_boot Number of bootstrap samples (minimum 2, default 1000)
#' @param ci_level Confidence level (default: 0.95)
#' @param seed Random seed for reproducibility. For single-mediator plug-in
#'   and bootstrap methods, an explicit seed resets the caller's RNG and a
#'   bootstrap then advances it. The exact plug-in draws no random numbers. MBCO does not use the seed.
#' @param n_sim Used only with `evaluator = "simulate"`: the number of outcome pairs simulated for each
#'   value of P_med (default 10000). `"model_bootstrap"` uses `100 * n_sim` pairs for its point
#'   estimate. Distinct from `n_boot`. When you set `n_sim` without `evaluator`, the result is exact and a
#'   message says that `n_sim` is not used.
#' @param evaluator How the plug-in and the bootstraps compute P_med from a set of coefficients:
#'   `"exact"` (default) or `"simulate"`, which simulates as probmed 0.8.0 and earlier did. See
#'   the section "Exact or simulated P_med".
#' @param outcome_treatment Which contrast level serves as the outcome-model
#'   treatment level, at which treatment is fixed in both potential outcomes when
#'   the outcome model has a treatment-by-mediator interaction: `"x_value"`
#'   (default, Definition 1) or `"x_ref"`. This argument was named `hold_at`
#'   before release 0.7.0; the old name raises an error. For an additive Gaussian model the two
#'   values give the same estimate. With a binary mediator or outcome,
#'   `outcome_treatment = "x_ref"` raises an error.
#'   For a marked extract passed again (`pmed(result@source_extract)`) an
#'   unsupplied `outcome_treatment` repeats the earlier rule and a supplied one replaces it.
#' @param ... Additional arguments. `weights`, `offset` and `subset` are not accepted and
#'   raise an error rather than being ignored; to analyze a subset, pass it as `data`.
#'
#' @return PmedResult object
#'
#' @section Exact or simulated P_med:
#' Since version 0.9.0, P_med is computed without simulation (`evaluator = "exact"`). "Exact" means that no
#' outcomes are simulated to evaluate P_med. The bootstraps still draw coefficients, rows or data at random, so set
#' `seed`. In the formulas, `Phi` is the standard normal distribution function, `a` the treatment coefficient of the
#' mediator model, `b` the mediator coefficient of the outcome model, `theta` that slope at the held treatment level
#' (`b` without an `X:M` term), `D` is `x_value - x_ref`, and `sigma_M` and `sigma_Y` are the residual SDs:
#'
#' * Gaussian mediator and outcome: `Phi(a * theta * D / sqrt(2 * (theta^2 * sigma_M^2 + sigma_Y^2)))`.
#' * Binary mediator, Gaussian outcome: `1/2 + (Phi(b / (sqrt(2) * sigma_Y)) - 1/2) * mean(q1 - q0)`, where
#'   `q1` and `q0` are each row's probabilities of `M = 1` at `x_value` and `x_ref`.
#' * Binary outcome: `(1 + NIE) / 2`. With a Gaussian mediator and a logit outcome the NIE
#'   is integrated numerically (error below 4e-9, so below 2e-9 in P_med).
#'
#' The plug-in, the parametric bootstrap and the estimate of the model bootstrap use the residual SDs stored in the
#' extract: corrected for the degrees of freedom from `lm()` and `glm()`, maximum-likelihood values from lavaan. The
#' draws of the nonparametric and model bootstraps use the corrected SDs of their own refits, also for a lavaan
#' extract. `"mbco"` uses maximum-likelihood variances, so its estimate can differ slightly from the plug-in.
#'
#' The parametric bootstrap also draws the residual variance of each Gaussian equation: `sigma^2` times a chi-square
#' divided by its degrees of freedom. `diagnostics$residual_sd` says which SDs were drawn. This assumes the same residual
#' variance at all treatment levels. When an SD cannot be drawn it stays fixed, with a warning, and the P_med interval can be
#' too narrow.
#'
#' With `evaluator = "simulate"` each value of P_med comes from `n_sim` simulated pairs of outcomes, as in earlier
#' versions. The simulation error makes the intervals of the parametric and nonparametric bootstraps too wide,
#' most of all in large samples. The parametric bootstrap then also keeps the residual SDs fixed, which makes its
#' intervals too narrow for strong effects. Use it to reproduce earlier results. `"mbco"` and models with several mediators
#' always compute P_med from a formula, so `"simulate"` stops there.
#'
#' If a coefficient product is too large to be represented, P_med cannot be computed. The plug-in, the parametric
#' bootstrap and the estimate of the model bootstrap then stop; a refit counts as a draw that is not valid.
#' `@diagnostics$evaluator` and `@diagnostics$n_sim` (`NA` when exact) record what was used, and `print()` shows it.
#'
#' @details
#' **Treatment-by-mediator interaction (`X:M`).** For a Gaussian mediator and
#' outcome, the outcome formula may include a treatment-by-mediator interaction,
#' written `X:M`, `M:X` or `Y ~ M * X`. With mediator model
#' `M = i_M + a X + e_M` and outcome model `Y = i_Y + c' X + b M + d X M + e_Y`
#' (in the manuscript's notation, `a = beta_1`, `b = theta_2` and
#' `d = theta_3`), fixing treatment at the outcome-model treatment level `h` in
#' both potential outcomes gives the mediator slope `theta_M(h) = b + d * h` and
#' `P_med(h) = Phi(a * (x_value - x_ref) * theta_M(h) / sqrt(2 * (theta_M(h)^2 * sigma_M^2 + sigma_Y^2)))`.
#' The argument `outcome_treatment` sets `h` to `x_value` (Definition 1) or `x_ref`;
#' `@diagnostics$outcome_treatment` records the rule and
#' `@diagnostics$outcome_treatment_level` the value of `h`. The outcome model has a single residual
#' variance `sigma_Y^2` at both treatment levels; the arm-specific variance
#' `sigma_{Y,x}^2` that the manuscript allows is not implemented.
#' `ie_estimate` reports the per-unit product `a * theta_M(h)`: the plug-in and
#' MBCO methods and the model-based bootstrap report the fitted product, the
#' parametric bootstrap reports the mean of the draw-wise products, and the
#' nonparametric bootstrap reports the mean of the valid products when at least
#' 99% of resamples are valid and otherwise the fitted product. `nie_estimate`
#' is `ie_estimate` times `x_value - x_ref`, the natural indirect effect (NIE)
#' for the contrast. For `x_ref = 0` and `x_value = 1`, `ie_estimate` is on the
#' NIE scale, and `P_med(h)` specializes to the manuscript's common-variance
#' interaction result with treatment fixed at 1 (`outcome_treatment = "x_value"`) or at
#' 0 (`"x_ref"`); a continuous treatment and a general contrast extend that
#' result. Every method accepts the interaction: `"plugin"`,
#' `"parametric_bootstrap"`, `"nonparametric_bootstrap"`, `"mbco"` and
#' `"model_bootstrap"`. For `"mbco"` the interaction column is centered at `h`,
#' `(X - h) * M`, so that the coefficient of `M` is `theta_M(h)`; for
#' `"model_bootstrap"` the interaction column is recomputed from each simulated
#' mediator. The interaction requires Gaussian identity-link models; other terms
#' involving the treatment or mediator must be main effects, and weighted fits
#' and parallel mediators are not supported. As a further package restriction,
#' when the extract stores the response columns, the mediator and the outcome
#' must each be numeric with more than two distinct non-missing values (a
#' linear-probability fit of a 0/1 variable therefore stops; GitHub #192).
#'
#' **A product column entered as a covariate.** Write the interaction in the
#' formula; do not build a column such as `XM <- X * M` and enter it as a
#' covariate. `pmed()` would hold that column fixed while the mediator varies, so
#' it stops when a covariate of the outcome model equals the product of the
#' treatment and a mediator in the data, up to a linear function of them, or when
#' the covariates contain that product together, as `H <- X * M + C` and `C` do
#' (GitHub #219). The second test needs at least 10 more distinct rows of data
#' than the model has coefficients. When the sample or a treatment group is very small, a covariate can match
#' the product by chance, and the call stops then too. It also stops when such a
#' column is used inside another term, as in `poly(XM, 2)`, `I(XM^2)` or `C:XM`
#' (GitHub #247). The check needs the stored
#' data and does not reliably find a rounded or noisy product; a nonlinear function of the
#' mediator, such as `M^2`; a product with a covariate, with another mediator or
#' with a sum of mediators; a product combined with a variable that is not itself in
#' the outcome model, such as `X * M + C` without `C`, `X * (M - C)` without `X * C`,
#' or a product centered at group means; a product combined with a covariate inside
#' another term, such as `poly(H, 2)`; such a combination when the mean of the
#' mediator is a billion or more times its standard deviation;
#' in a parallel model, a product with mediators that are almost never observed in
#' the same rows;
#' or a product entered as one of the parallel mediators. P_med
#' is wrong for each of these for the same reason.
#'
#' For single mediators the parametric bootstrap reports the draw mean and
#' stops on non-finite draws. The nonparametric bootstrap reports the valid
#' draw mean or, if incomplete, the original plug-in estimates. It stops
#' if no draws are valid. The nonparametric and model bootstraps require at
#' least 99% valid draws for both intervals. Inspect `@diagnostics$n_valid`
#' and `@diagnostics$failures`. For binary responses these two methods
#' need stored data and `lpSolve` to check separation. Separated or unchecked
#' resamples are excluded. The plug-in and parametric methods can report
#' an unchecked original fit in `@diagnostics$separation`.
#'
#' The Gaussian MBCO exact null is the union of `a = 0` and `b = 0`;
#' both reduced-model likelihoods are fitted and their maximum is used.
#' Single-mediator MBCO uses ML residual variances (SSE/n) for both its
#' point estimate and likelihood. This can change the point estimate relative
#' to the earlier residual-df scale convention.
#' Numerical statuses and, for P_med, the scan resolution are in `result@diagnostics`.
#' Verified P_med roots use tolerance at most 1e-9. The bounded-domain scan for P_med has
#' spacing at most half the outward-search step and can miss narrower
#' components; it does not prove global connectedness. Detected disconnected
#' sets or failed profiles return missing interval bounds. Domain-truncated
#' bounds remain diagnostic bounds and are not verified LR endpoints.
#' With one mediator, the limits of the indirect effect need no scan over candidate
#' values: the likelihood ratio rises on each side of the estimate, so each limit is a single root
#' (GitHub #248).
#'
#' `method = "model_bootstrap"` (opt-in; not the default) simulates complete
#' synthetic datasets from the fitted sequential models with the observed
#' treatment and covariate rows held fixed: the mediator from its model, then
#' the outcome using the simulated mediator. Both equations are refitted on the
#' same rows, so coefficients and residual scales are re-estimated jointly. The
#' estimate is the fitted-model plug-in; the percentile interval is reported
#' only when at least 99% of draws are valid (finite, converged, not
#' separated), otherwise both bounds are `NA` with
#' `result@diagnostics$interval_status = "bootstrap_incomplete"`. It models
#' uncertainty under the specified model; it does not correct misspecification.
#' Calibration is limited to the documented simulation cells (see NEWS);
#' it does not establish general nominal coverage.
#'
#' `method = "mbco"` returns a Model-Based Constrained Optimization interval
#' (Tofighi & Kelley, 2020): a likelihood-ratio interval for P_med and for the
#' indirect effect `a*b`, obtained by inverting the constrained-likelihood test
#' rather than by resampling. It is deterministic (no `n_boot`, no `seed`) and
#' supports a Gaussian outcome and mediator, with covariates, and any treatment
#' contrast `x_ref != x_value`. Use bootstrap methods for binary responses
#' with logit or probit links. Other families and links are unsupported.
#'
#' For single-mediator `method = "mbco"`, `converged` requires two verified
#' **P_med** LR endpoints and no detected re-entry on the scan. It does not
#' establish coverage calibration. The indirect-effect interval is reported
#' separately. It is `NA` when its two calculations disagree or cannot be done, and
#' `@diagnostics$ie$reason` then says why; check `ie_ci_lower` / `ie_ci_upper` directly.
#' Both intervals are `NA` when the residuals are only rounding error (a perfect fit).
#'
#' **Composite null.** MBCO inverts profile likelihood-ratio tests over
#' candidate values of P_med. For a nonzero contrast, the test of P_med = 0.5
#' uses the union null a = 0 or b = 0 in an additive model and a = 0 or
#' `theta_M(h) = 0` at the outcome-model treatment level `h` with an interaction;
#' because MBCO centers the interaction column at `h`, its second branch
#' statistic tests `theta_M(h) = 0`. At the double null a = b = 0,
#' the profile LR at P_med = 0.5 is the minimum of the two branch statistics, so
#' the chi-square(1) interval is conservative: in the package's additive
#' Gaussian calibration simulations, coverage was 0.997 to 0.998 at the 95%
#' level, and about 0.994 near the origin. These values were not re-estimated
#' for the interaction model. `@diagnostics$pmed$branch_lr` holds the LR statistics for
#' a = 0 and for the mediator branch (b = 0 in an additive model,
#' theta_M(h) = b + d*h = 0 with an `X:M` term).
#' `@diagnostics$pmed$near_double_null` is `TRUE` when both branch LR
#' statistics are finite and strictly below the chi-square(1) cutoff of the
#' interval (neither path individually significant), and `print()` then adds a
#' note. The flag describes the fitted data; it does not establish coverage for
#' an individual fit. In the same simulations the minimum observed coverage on
#' the tested lattice was 0.9415, which is not a uniform coverage guarantee, and
#' the interval remained conservative until one path was about 4 standard
#' errors from zero, so the flag can be `FALSE` in conservative configurations.
#'
#' @examples
#' # Toy example: Simple mediation model
#' # Generate data where X affects Y through M
#' set.seed(123)
#' n <- 100
#' data <- data.frame(
#'   X = rnorm(n),
#'   C = rnorm(n)
#' )
#' data$M <- 0.5 * data$X + 0.3 * data$C + rnorm(n, sd = 0.5)
#' data$Y <- 0.4 * data$M + 0.2 * data$X + 0.2 * data$C + rnorm(n, sd = 0.5)
#'
#' # Compute P_med using plugin estimator (fast, no CI)
#' result_plugin <- pmed(
#'   Y ~ X + M + C,
#'   formula_m = M ~ X + C,
#'   data = data,
#'   treatment = "X",
#'   mediator = "M",
#'   method = "plugin"
#' )
#' print(result_plugin)
#'
#' \donttest{
#' # With parametric bootstrap for confidence intervals
#' result_boot <- pmed(
#'   Y ~ X + M + C,
#'   formula_m = M ~ X + C,
#'   data = data,
#'   treatment = "X",
#'   mediator = "M",
#'   method = "parametric_bootstrap",
#'   n_boot = 200,  # Use more (e.g., 1000+) in practice
#'   seed = 456
#' )
#' print(result_boot)
#' }
S7::method(pmed, S7::class_formula) <- function(object,  # formula_y
                                                formula_m,
                                                data,
                                                treatment,
                                                mediator,
                                                family_y = stats::gaussian(),
                                                family_m = stats::gaussian(),
                                                x_ref = 0,
                                                x_value = 1,
                                                method = c("parametric_bootstrap",
                                                          "nonparametric_bootstrap",
                                                          "plugin",
                                                          "mbco",
                                                          "model_bootstrap"),
                                                n_boot = 1000,
                                                ci_level = 0.95,
                                                seed = NULL,
                                                n_sim = 10000,
                                                outcome_treatment = c("x_value", "x_ref"),
                                                evaluator = c("exact", "simulate"),
                                                ...) {

  method <- match.arg(method)
  .stop_fit_arguments(...names())
  ot_supplied <- !missing(outcome_treatment)
  outcome_treatment <- match.arg(outcome_treatment)
  ev_supplied <- !missing(evaluator)
  n_sim_supplied <- !missing(n_sim)
  .check_controls(x_ref, x_value, n_boot, ci_level, seed, n_sim, method)
  evaluator <- .check_evaluator(evaluator, ev_supplied, n_sim_supplied, simulates = method != "mbco")
  if (evaluator == "simulate") .pair_count_stop(n_sim, method)
  .check_supported_formulas(object, formula_m, treatment, mediator,
                            family_y = family_y, family_m = family_m)
  .check_formula_data_complete(object, formula_m, data)
  .check_formula_responses(object, formula_m, data)

  # Store call
  call <- match.call()
  
  # Fit models. A Gaussian identity family is refitted with the standard
  # stats::gaussian(): a modified `initialize` can change the offset or prior
  # weights inside glm.fit() without glm() reporting either.
  std_gauss <- function(f) {
    if (inherits(f, "family") && identical(f$family, "gaussian") &&
        identical(f$link, "identity")) stats::gaussian() else f
  }
  family_m <- std_gauss(family_m)
  family_y <- std_gauss(family_y)
  fit_m <- stats::glm(formula_m, data = data, family = family_m)
  fit_y <- stats::glm(object, data = data, family = family_y)
  # A data column named `(weights)` or `(offset)` used in a formula becomes glm
  # prior weights or an offset; the calculation would ignore either.
  if (any(fit_m$prior.weights != 1) || any(fit_y$prior.weights != 1) ||
      !is.null(fit_m$offset) || !is.null(fit_y$offset)) {
    stop("pmed() fitted prior weights or an offset (a column named `(weights)` ",
         "or `(offset)` in a formula); rename the column.", call. = FALSE)
  }
  
  design <- list(m = stats::model.matrix(fit_m), y = stats::model.matrix(fit_y),
                 variables = unique(c(all.vars(formula_m), all.vars(object))))
  if (anyDuplicated(colnames(design$m)) || anyDuplicated(colnames(design$y))) {
    stop("The fitted design has duplicate column names. Rename the conflicting variables.",
         call. = FALSE)
  }
  # Extract structure
  extract <- extract_mediation(
    fit_m,
    treatment = treatment,
    mediator = mediator,
    model_y = fit_y,
    data = data
  )
  # Compare with the caller's data: medfit keeps only the rows a fit used, so
  # rows dropped from both fits would otherwise go unnoticed.
  n_data <- nrow(data)
  if (nrow(design$m) != n_data || nrow(design$y) != n_data) {
    # A term that returns NA for some rows (I(ifelse(C < 0, NA, C)), say) drops
    # rows from a fit, so the models and the stored data no longer line up.
    stop("The mediator and outcome models were not both fitted to every row of the data ",
         "(a term that returns NA for some rows?). Remove those rows from the data first.",
         call. = FALSE)
  }
  if (S7::S7_inherits(extract, medfit::InteractionMediationData)) {
    # Both models were fitted here; .pmed_compute() checks them on the saved design.
    extract <- .xm_as_mediation(extract, outcome_treatment)
  }
  # Keep both fitted matrices with the result so covariate
  # standardization never has to guess column meanings from names.
  # Serialize the data so by-reference edits cannot alter the fitted snapshot.
  design$data_snapshot <- serialize(extract@data, NULL)
  attr(extract, "probmed_design") <- design

  # Compute P_med
  result <- .pmed_compute(
    extract = extract,
    x_ref = x_ref,
    x_value = x_value,
    method = method,
    n_boot = n_boot,
    ci_level = ci_level,
    seed = seed,
    n_sim = n_sim,
    outcome_treatment = if (ot_supplied) outcome_treatment,
    evaluator = evaluator,
    ...
  )
  
  # Add call
  result@call <- call
  
  return(result)
}

#' Compute P_med from MediationData
#'
#' `pmed()` assumes unweighted fits without offsets, and an extract may have been
#' edited or, from medfit before 0.27.0, carry no record of them. Before any
#' computation, `pmed()` therefore refits each equation without weights on the
#' data stored in the object (`@data`), rebuilding factor, logical and
#' transformed predictors from their coefficient names, and compares every
#' coefficient and, for a Gaussian equation, the residual standard deviation.
#' A binary equation is refitted with its own family and link. This is an
#' agreement check, not a record of how the model was fitted: it detects
#' weights, offsets, a `subset`, models fitted to different rows and edited
#' extracts (including the `a_path`, `b_path` and `c_prime` slots) when they change a
#' compared quantity, not in every case. A factor coded with a custom contrast
#' matrix passed to `lm(contrasts = )` can stop as well.
#'
#' Three kinds of model stop before the refit, because P_med would usually be wrong (GitHub #247):
#'
#' * With a binary mediator or outcome, a factor covariate that is not coded by level
#'   indicators, such as one with sum contrasts. Use the default contrasts or the formula
#'   interface. A sum-coded covariate in a Gaussian model is accepted, because it cancels.
#' * A mediator model fitted for a transformed mediator, such as `log(M) ~ X`. Only medfit
#'   0.27.0 or later records the response. Without the record the refit finds such a model, and when
#'   the refit of the mediator model cannot run, a warning says that this was not checked. Another spelling of `M`, such as `I(M)`, or `factor(M)` for a
#'   binary mediator, is accepted when the refit confirms the model.
#' * An outcome model that uses a stored product of the treatment and the mediator inside another
#'   term, such as `poly(XM, 2)`; see [pmed()] for a formula.
#'
#' Without medfit's record, contrasts are found only when they are stored with the factor in the
#' data, not when they came from `lm(contrasts = )`, `options(contrasts = )` or `C(G, contr.sum)`.
#'
#' * Extracts made by medfit 0.27.0 or later record the weights and the
#'   offset of each model. Recorded weights or a recorded offset stop first, also
#'   when a refit could not show them. Weights that are all 1 (within 1e-8) and an
#'   offset that is exactly 0 in every row are accepted.
#' * A mismatch stops and points to the formula interface of [pmed()], which
#'   fits both models itself.
#' * When the check cannot be run (no stored data, a variable missing from it,
#'   `poly()` or spline terms, a coefficient name with two possible meanings,
#'   a factor with stored non-default contrasts, or an extract from a source
#'   other than `stats`, such as lavaan), `pmed()` computes the estimate, warns
#'   once and `print()` notes it; if the computation stops, no warning is given.
#' * A binary equation whose covariance matrix differs from its model-based
#'   covariance (a robust covariance matrix, or constant weights that medfit
#'   did not record) also warns; a Gaussian equation's covariance
#'   matrix is not compared, so a robust covariance matrix is accepted.
#'
#' The outcome is recorded in `@diagnostics$refit_verified` (`TRUE` or `NA`),
#' `@diagnostics$refit_reason` and `@diagnostics$refit_vcov_agrees`.
#' `@diagnostics$refit_recorded` is `TRUE` when medfit recorded no offset and no
#' weights other than 1 (within 1e-8) in either model.
#'
#' An extract also stops when a Gaussian model has no residual standard deviation
#' (`sigma_m` or `sigma_y`), as in an object pooled over imputations with
#' missingmed. Only `method = "nonparametric_bootstrap"` can run without them,
#' for a lavaan or `medfit::fit_sem()` extract that holds its data: it takes
#' them from its refits.
#'
#' An extract stops when a model has the treatment or the mediator inside an
#' interaction with a covariate or a transformation, such as `X * poly(C, 2)`,
#' `X * factor(G)` or `I(M > 0)`. The check reads the coefficient names, so it
#' does not find a column that you computed yourself, such as `XC <- X * C`, or
#' a term that names the variable in a string, such as `I(get("M")^2)`. Without
#' stored data it also misses a term built from the factor behind the
#' treatment, such as `I(arm == "B"):C` with treatment `armB`. With stored data
#' it misses that term when `armB` disagrees with `arm` in some row.
#'
#' An extract with a treatment-by-mediator interaction, such as the
#' `@source_extract` of a formula result with `X:M`, gets the strict check
#' described in [pmed-InteractionMediationData] instead (on its saved design
#' when it has one, where a model without an intercept is accepted); a mismatch,
#' a non-Gaussian model or a check that cannot be run stops (GitHub #216).
#'
#' For an extract from lavaan or `medfit::fit_sem()`:
#'
#' * `"nonparametric_bootstrap"` and `"model_bootstrap"` refit both equations with an
#'   intercept, which these extracts do not carry (GitHub #243). An intercept that your
#'   model fixes at 0 is refitted as free; use `"parametric_bootstrap"` for such a model.
#' * `"nonparametric_bootstrap"` warns and names both sets of paths, or both sets of residual SDs, when the
#'   other paths of its unweighted refit alone move P_med by more than 0.01, or the other paths and residual SDs together
#'   do (beyond the usual difference between dividing by n and by the degrees of freedom), for example with sampling weights or with fixed intercepts, paths or
#'   residual variances. It does not find clusters (GitHub #219). For such a model use `"parametric_bootstrap"` with an
#'   unstandardized extract.
#' * `"parametric_bootstrap"` draws a residual variance with the standard error of the fit, also under a
#'   label. One that the model fixes stays fixed. That needs a medfit after 0.31.0, which records where the variances are; with an older
#'   one, or a saved extract, a variance is found by its own name only, such as `M~~M`, and a label or a fixed value keeps it
#'   fixed, with a warning. The draws do not respect bounds, and other constraints on a variance only approximately. In
#'   small samples the intervals stay too narrow, because lavaan's variances and standard errors do not count the estimated
#'   coefficients; use `lm()` fits there.
#' * `"mbco"` stops when the model fixes one of the two paths, because it estimates both.
#' * `"model_bootstrap"` stops when the model has covariates (GitHub #242).
#' * A lavaan extract made with `standardized = TRUE` works with `"plugin"` only; every other method stops (GitHub #241),
#'   because each standardized path moves together with its residual SD, which the draws do not follow. For the same P_med with an interval,
#'   extract without `standardized = TRUE` and multiply the contrast by the SD of the treatment.
#'
#' @name pmed-MediationData
S7::method(pmed, medfit::MediationData) <- function(object,
                                                     x_ref = 0,
                                                     x_value = 1,
                                                     method = c("parametric_bootstrap",
                                                               "nonparametric_bootstrap",
                                                               "plugin",
                                                               "mbco",
                                                               "model_bootstrap"),
                                                     n_boot = 1000,
                                                     ci_level = 0.95,
                                                     seed = NULL,
                                                     n_sim = 10000,
                                                     outcome_treatment = c("x_value", "x_ref"),
                                                     evaluator = c("exact", "simulate"),
                                                     ...) {

  method <- match.arg(method)
  ot_supplied <- !missing(outcome_treatment)
  outcome_treatment <- match.arg(outcome_treatment)
  ev_supplied <- !missing(evaluator)
  n_sim_supplied <- !missing(n_sim)
  .check_controls(x_ref, x_value, n_boot, ci_level, seed, n_sim, method)
  evaluator <- .check_evaluator(evaluator, ev_supplied, n_sim_supplied, simulates = method != "mbco")
  if (evaluator == "simulate") .pair_count_stop(n_sim, method)

  .pmed_compute(
    extract = object,
    x_ref = x_ref,
    x_value = x_value,
    method = method,
    n_boot = n_boot,
    ci_level = ci_level,
    seed = seed,
    n_sim = n_sim,
    outcome_treatment = if (ot_supplied) outcome_treatment,
    evaluator = evaluator,
    ...
  )
}

#' Compute P_med from InteractionMediationData
#'
#' Converts a `medfit::InteractionMediationData` (a Gaussian outcome model with
#' a treatment-by-mediator term) into an extract evaluated at the outcome-model
#' treatment level, then continues as
#' the `MediationData` method.
#'
#' The mediator and outcome must be continuous Gaussian variables. `medfit`
#' already rejects a non-Gaussian or non-identity family with an interaction;
#' `pmed()` adds its own check on the stored data and stops, naming GitHub #192,
#' when the mediator or outcome column is not numeric (factor, logical or
#' character) or has at most two distinct non-missing values (this column check
#' needs the data stored in the object and is skipped when `@data` is `NULL` or
#' lacks the column), or when either
#' residual standard deviation is not finite and positive. A linear-probability
#' fit of a binary mediator or outcome with an interaction is therefore not
#' supported.
#'
#' The object must also pass a consistency check: an unweighted refit of both
#' equations from the data stored in it must reproduce every coefficient, the
#' covariance matrix and both residual standard deviations. Otherwise `pmed()`
#' stops, because it cannot verify that the stored data and unweighted fits
#' without an offset give this extract. The check therefore also rejects a robust (sandwich) covariance
#' matrix and an outcome model without an intercept. Factor and logical
#' covariates with default contrasts are rebuilt from their coefficient names. The check cannot be run
#' when `@data` is `NULL`, with `poly()` or spline terms, or when a coefficient
#' name could be either a data column or a factor level; `pmed()` then stops.
#' The formula interface of [pmed()] fits both models itself and covers these
#' cases.
#'
#' The outcome-model treatment level, the closed form, the scale of `ie_estimate` and
#' the single outcome residual variance are described under
#' "Treatment-by-mediator interaction" in [pmed-formula].
#'
#' @name pmed-InteractionMediationData
S7::method(pmed, medfit::InteractionMediationData) <- function(object,
                                                                x_ref = 0,
                                                                x_value = 1,
                                                                method = c("parametric_bootstrap",
                                                                          "nonparametric_bootstrap",
                                                                          "plugin",
                                                                          "mbco",
                                                                          "model_bootstrap"),
                                                                n_boot = 1000,
                                                                ci_level = 0.95,
                                                                seed = NULL,
                                                                n_sim = 10000,
                                                                outcome_treatment = c("x_value", "x_ref"),
                                                                evaluator = c("exact", "simulate"),
                                                                ...) {

  method <- match.arg(method)
  ot_supplied <- !missing(outcome_treatment)
  outcome_treatment <- match.arg(outcome_treatment)
  ev_supplied <- !missing(evaluator)
  n_sim_supplied <- !missing(n_sim)
  .check_controls(x_ref, x_value, n_boot, ci_level, seed, n_sim, method)
  evaluator <- .check_evaluator(evaluator, ev_supplied, n_sim_supplied, simulates = method != "mbco")
  if (evaluator == "simulate") .pair_count_stop(n_sim, method)

  .pmed_compute(
    extract = .xm_as_mediation(object, outcome_treatment),
    x_ref = x_ref,
    x_value = x_value,
    method = method,
    n_boot = n_boot,
    ci_level = ci_level,
    seed = seed,
    n_sim = n_sim,
    outcome_treatment = if (ot_supplied) outcome_treatment,
    evaluator = evaluator,
    ...
  )
}

#' Compute parallel (joint) P_med from a ParallelMediationData object
#'
#' Computes the joint P_med for k parallel mediators (all moved together from
#' their control to their treated levels). Gaussian outcome and mediators only.
#' See `vignette("parallel-mediation", package = "probmed")` for the estimand.
#'
#' **Correlated mediators.** This is about the *residuals* of the mediators: what is left of each after its own predictors. They can be
#' correlated, for example because of a common cause or because one mediator affects another. Whether they are is your decision when you
#' write the model; `pmed()` follows it, says what it assumed, and reports what the data show. It does not decide about identification:
#' the joint effect needs that nothing unmeasured confounds the mediators with the *outcome*, which no correlation between mediators can
#' show.
#'
#' | The model says | `"plugin"` and the default method use | `residual_covariance` |
#' |---|---|---|
#' | `M1 ~~ M2` for every pair of a lavaan or `fit_sem()` model, or another value than 0 for some | the covariances of the model | `"model"`, or `"data"` where least squares gives the same |
#' | `M1 ~~ 0*M2` for every pair, or `residual_cov` with every 0 in `medfit::extract_mediation()` | 0 | `"stated_zero"` |
#' | nothing for some pairs, and no 0 | the correlation in the data, for all pairs | `"data"` |
#' | a 0 or another fixed value for some pairs and nothing for others | nothing: every method stops and names the missing lines | |
#' | nothing, in `lm()` or `glm()` fits | the correlation in the data | `"data"` |
#' | a latent variable without indicators of its own that a mediator or the outcome loads on (`F =~ 1*M1 + 1*M2`) | nothing: every method stops, because the residual SDs leave its part out | |
#'
#' This is in `@diagnostics$parallel`, and the printed result has a line on it. The table needs a medfit after 0.31.0, which records
#' what the model says; with an older one a lavaan model counts as saying nothing. medfit itself keeps the 0 that lavaan gives a pair
#' without a line, so its interval for the same indirect effect can differ. To have the same in both packages, write the line. When the
#' mediators have different covariates or the paths are constrained, lavaan estimated the paths under that 0, and P_med joins them with
#' a correlation from the data.
#'
#' `"mbco"` always assumes uncorrelated residuals, for its estimate and its limits. `pmed()` warns when P_med differs by more than 0.01,
#' and when the interval is probably too narrow: when the correlation makes the standard error of the indirect effect more than 5% larger
#' and chance is an unlikely reason for that. Without a warning the assumption is still there. In simulated data with four
#' mediators, 100 rows and a correlation of .5, its 95% interval for the natural indirect effect held the true value in 81%
#' of data sets, and that of the other two methods in 94% to 95%.
#'
#' **Notes on a 0 that you state.** One warning (class `probmed_stated_zero_covariance`) for either of two reasons:
#'
#' * P_med with the observed correlation differs by more than 0.01, and the correlation is more than chance explains (a 5% test of all
#'   zeros together). Small samples often show a correlation by chance: with 50 rows, .14 is ordinary when the true one is 0.
#' * The interval uses the 0 and is probably too narrow, by the rule above. This happens also where P_med does not move, as without an
#'   effect of the treatment on the mediators.
#'
#' The test assumes independent, unweighted rows; with robust or clustered standard errors the warning says so. When the data cannot
#' confirm the 0, as with missing values, there is a short warning (class `probmed_unchecked_zero_covariance`).
#'
#' **What the default method draws.** The paths, with the correlation of the `a` paths that follows from the residuals, and the
#' residual variances. With other covariates in each mediator model, the residuals share only a part of their degrees of
#' freedom, and the correlation is corrected for that. Where least squares does not reproduce a lavaan fit (missing values with
#' `missing = "fiml"`, constraints, weights, or `M1 ~~ M2` with other covariates for each mediator), the draws use the covariance matrix
#' of the fit, also for the residual variances and covariances. What the model fixes stays fixed. Without medfit's record of the
#' variances (0.31.0 or older, saved extracts) the residual SDs and the correlation stay fixed, with the warning
#' `probmed_fixed_residual_sd`. Robust, clustered and bootstrap standard
#' errors are kept, with a warning.
#'
#' **When no correlation is available** the residuals are taken as uncorrelated, with a warning; the other two methods stop for most of these models,
#' because they refit them. This happens when the extract has no data, a mediator model has a `poly()` term or a factor made in the formula
#' (`factor(arm)`; make it a column of the data), the mediator models use different rows, or an older medfit did not record the model. With
#' missing values and a pair without a line, lavaan's values are used, so that pair has a covariance of 0; a warning names the lines.
#' In a resample of the nonparametric bootstrap the correlation, unless it is stated as 0, needs at least 3 more distinct rows than each mediator
#' model has coefficients; otherwise that draw fails, for P_med and for the indirect effect.
#'
#' Every method stops for a term that carries part of the effect outside the `a` and `b` paths: a
#' transformed treatment in a mediator model (`I(X^2)`, `cut(X, 3)`), a treatment-by-covariate
#' interaction there (`arm * age`), a transformed mediator in the outcome model (`I(M1^2)`), or one
#' mediator in another mediator's model. The check reads the
#' term labels, so a column built by hand, such as `X2 <- X^2`, is not found. A transformed
#' treatment in the outcome model is accepted, because it cancels.
#'
#' The treatment coefficient in each mediator model must be the difference between two arms. With a
#' factor treatment, every method stops for a mediator model with contrasts that give another
#' quantity (such as sum contrasts; -0.5 and 0.5 are accepted), or without an intercept and with a
#' coefficient for every arm, as in `M1 ~ 0 + arm`. Two numeric arm indicators, `0 + control + active`,
#' are not found. A stored product of the treatment and a mediator stops, also inside another term of
#' the outcome model, and so does a mediator model that medfit recorded as fitted for a transformed
#' mediator (GitHub #247).
#'
#' Before computing, every method refits an `lm()` or `glm()` extract without weights on
#' `extract@data` and stops when the refit does not reproduce its coefficients and residual
#' SDs (weights, an offset, models fitted to different rows, an edited extract, or a
#' transformed response such as `log(Y)`, which must be its own column of the data). An extract
#' that cannot be checked (lavaan, no stored data, a `poly()` term) runs with a warning. The
#' outcome is in `@diagnostics$refit_verified` (`TRUE` or `NA`) and `refit_reason`.
#' Weights or an offset that medfit recorded stop first; `refit_recorded` is `TRUE` when it
#' recorded none.
#' The nonparametric bootstrap and `"mbco"` also need models that can be refitted with an
#' intercept from the columns of `extract@data`, and stop otherwise (a factor covariate, no
#' intercept, a lavaan GLS fit whose residual SDs differ); MBCO stops when the outcome model
#' has no treatment term.
#'
#' A covariate that affects both a mediator and the outcome belongs in both models: without it in the outcome model, its
#' effect goes into the `b` paths.
#'
#' A lavaan extract made with `standardized = TRUE` works with `"plugin"` only, and the other
#' methods stop (GitHub #241): in it each path moves together with its residual SD, which the draws do not follow, so the intervals were too narrow.
#' `x_ref` and `x_value` count standard deviations of the treatment there. For the same P_med with an interval, extract without
#' `standardized = TRUE` and multiply the contrast by the SD of the treatment.
#'
#' The bootstraps report an interval only when at least 99% of the requested
#' draws are valid, as the single-mediator bootstraps do; the counts are in
#' `@diagnostics`.
#'
#' MBCO reports a limit only when its search finds that no accepted value lies beyond it by more than 1e-4 of the
#' interval width (GitHub #248). That is proved in exact arithmetic; rounding is allowed for by estimates. Otherwise both
#' limits of that interval are `NA`, and `diagnostics$pmed$reason` or `diagnostics$ie$reason` says why. The most common
#' reason is the limit of 3,000 steps, mostly with 10 rows or fewer, and for P_med with nine or more mediators; such a
#' search can take half a minute. P_med and the indirect effect are searched apart, so one can be missing alone. The
#' estimate uses the residual variances of `lm()`, the limits those of maximum likelihood, so at very low confidence
#' levels (1% in one example) the estimate can lie outside its interval.
#'
#' @param object A `medfit::ParallelMediationData` from
#'   `medfit::extract_mediation(..., structure = "parallel")`.
#' @param x_ref,x_value Treatment control and treated values.
#' @param method `"parametric_bootstrap"` (default), `"nonparametric_bootstrap"`,
#'   `"plugin"` or `"mbco"`.
#' @param n_boot Number of bootstrap draws.
#' @param ci_level Confidence level.
#' @param seed Optional integer seed.
#' @param ... Passed to the method. `weights`, `offset` and `subset` raise an error.
#' @param evaluator `"exact"`, the only value here: P_med of several mediators is always computed from a formula.
#'   Give it by name.
#'
#' @examples
#' set.seed(1)
#' n <- 200
#' d <- data.frame(X = rnorm(n))
#' d$M1 <- 0.5 * d$X + rnorm(n)
#' d$M2 <- 0.4 * d$X + rnorm(n)
#' d$Y <- 0.3 * d$X + 0.5 * d$M1 + 0.4 * d$M2 + rnorm(n)
#' ex <- extract_mediation(
#'   lm(M1 ~ X, d), model_y = lm(Y ~ X + M1 + M2, d), treatment = "X",
#'   mediator = c("M1", "M2"), mediator_models = list(lm(M2 ~ X, d)),
#'   structure = "parallel", data = d
#' )
#' pmed(ex, method = "plugin")
#' \donttest{
#' pmed(ex, method = "parametric_bootstrap", n_boot = 200, seed = 1)
#' }
#' @name pmed-ParallelMediationData
S7::method(pmed, medfit::ParallelMediationData) <- function(
    object,
    x_ref = 0,
    x_value = 1,
    method = c("parametric_bootstrap", "nonparametric_bootstrap",
               "plugin", "mbco"),
    n_boot = 1000,
    ci_level = 0.95,
    seed = NULL,
    ...,
    evaluator = c("exact", "simulate")) {
  method <- match.arg(method)
  .check_evaluator(evaluator, !missing(evaluator), simulates = FALSE)
  .stop_renamed_hold_at(...names())
  .stop_fit_arguments(...names())
  # Parallel P_med is closed form: no n_sim, so validate the rest only.
  .check_controls(x_ref, x_value, n_boot, ci_level, seed, n_sim = 1L, method)

  .pmed_compute_parallel(
    extract = object,
    x_ref = x_ref,
    x_value = x_value,
    method = method,
    n_boot = n_boot,
    ci_level = ci_level,
    seed = seed,
    ...
  )
}
