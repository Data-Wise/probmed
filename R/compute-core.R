#' Core P_med Computation Dispatcher
#'
#' `outcome_treatment` is `NULL` when the caller did not supply it. For an extract
#' carrying the `probmed_xm` marker the effective rule is the supplied value,
#' else the marker's, else `"x_value"`; the outcome-model treatment level is
#' resolved here from this call's contrast and recorded in `@diagnostics$outcome_treatment_level`.
#'
#' @keywords internal
.pmed_compute <- function(extract, x_ref, x_value, method, n_boot, ci_level, seed,
                          n_sim = 10000, outcome_treatment = NULL, evaluator = "exact", ...) {
  .stop_renamed_hold_at(...names())
  .stop_fit_arguments(...names())
  if (!is.null(outcome_treatment)) .check_outcome_treatment(outcome_treatment)
  # The X:M marker is not trusted: every marked extract gets the strict refit
  # check, once, here and first, where the converter used to run it (#211, #216).
  # Checks that rebuild a design do not move the random-number stream (#223).
  refit <- if (!is.null(attr(extract, "probmed_xm", exact = TRUE))) {
    .recorded_fit_stop(extract)
    .extract_stops(extract)
    .with_preserved_rng(.xm_refit_stop(extract))
  }
  # Reject unsupported families/structures before any random draw.
  .check_supported_extract(extract, method = method)
  .latent_covariance_stop(extract)
  .sem_standardized_stop(extract, method)
  .standardized_units_message(extract)
  # Before the refit check, which cannot see every weight (constant weights in a binary equation), and
  # after the family check: a grouped binomial response is not made usable by dropping its weights.
  .recorded_fit_stop(extract)
  # The nonparametric bootstrap takes the residual SDs from its refits; MBCO has its own stop.
  if (!method %in% c("nonparametric_bootstrap", "mbco")) .residual_sd_stop(extract)
  # Models that would be computed wrongly (#247).
  .extract_stops(extract)
  # A hand-built X*M covariate, before the refit check: lavaan gets only a warning there (#219).
  .product_column_stop(extract)
  # Both before the refit check, which would only say that the refit differs.
  .with_preserved_rng(.inaccurate_fit_stop(extract, x_ref, x_value))
  .with_preserved_rng(.not_converged_stop(extract))
  marker <- attr(extract, "probmed_xm", exact = TRUE)
  if (!is.null(marker)) {
    effective <- if (is.null(outcome_treatment)) marker$outcome_treatment else outcome_treatment
    .check_outcome_treatment(effective)
    # Record the effective rule in this call's marker (the level is not stored).
    attr(extract, "probmed_xm") <- list(label = marker$label, outcome_treatment = effective)
  } else if (!is.null(outcome_treatment) && !identical(outcome_treatment, "x_value") &&
             !(.is_gaussian(extract@family_m) && .is_gaussian(extract@family_y))) {
    stop("`outcome_treatment = \"", outcome_treatment, "\"` applies to Gaussian models only: a ",
         "binary mediator or outcome has no treatment-by-mediator interaction ",
         "to hold (GitHub #192).", call. = FALSE)
  }
  # An additive extract may have been edited, or have no record of weights or an offset (#209). A
  # formula-interface extract is checked against its saved design, so a design
  # attribute alone is not trusted.
  if (is.null(marker)) {
    refit <- .refit_stop(.with_preserved_rng(.refit_agreement(extract)), extract)
    .unverified_level_stop(extract, refit)
  }
  # A separated binary fit has no MLE; stop rather than simulate from it.
  separation <- .with_preserved_rng(.check_original_separation(extract))
  if (method %in% c("nonparametric_bootstrap", "model_bootstrap") &&
      (!.is_gaussian(extract@family_m) || !.is_gaussian(extract@family_y)) &&
      (!length(separation) || any(separation != "ok"))) {
    if (length(separation) && .lpsolve_usable()) {
      stop("The separation check could not decide whether the predictors of the ",
           paste(names(separation)[separation != "ok"], collapse = " and "), " model separate its responses, and a ",
           "bootstrap that refits needs that. Check for an extreme value, center predictors with a ",
           "mean far from 0, or remove one that nearly repeats another; or use method = \"parametric_bootstrap\".", call. = FALSE)
    }
    stop("Binary refit bootstraps require a completed separation check. ",
         "Supply the original data and ensure lpSolve (5.6.18 or later) is available.", call. = FALSE)
  }
  result <- switch(method,
    parametric_bootstrap = .pmed_parametric_boot(
      extract, x_ref, x_value, n_boot, ci_level, seed, n_sim = n_sim, evaluator = evaluator, ...
    ),
    nonparametric_bootstrap = .pmed_nonparametric_boot(
      extract, x_ref, x_value, n_boot, ci_level, seed, n_sim = n_sim, evaluator = evaluator, ...
    ),
    plugin = .pmed_plugin(
      extract, x_ref, x_value, n_sim = n_sim, seed = seed, evaluator = evaluator, ...
    ),
    # Deterministic, but it rebuilds the designs.
    mbco = .with_preserved_rng(.pmed_mbco(
      extract, x_ref, x_value, ci_level = ci_level, ...
    )),
    model_bootstrap = .pmed_model_boot(
      extract, x_ref, x_value, n_boot, ci_level, seed, n_sim = n_sim, evaluator = evaluator, ...
    )
  )
  # How P_med was computed; MBCO never simulates it and has no `n_sim`.
  diagnostics <- result@diagnostics
  diagnostics$evaluator <- evaluator
  if (method != "mbco") diagnostics$n_sim <- if (evaluator == "exact") NA_integer_ else as.integer(n_sim)
  result@diagnostics <- diagnostics
  if (length(separation)) {
    diagnostics <- result@diagnostics
    diagnostics$separation <- separation
    result@diagnostics <- diagnostics
  }
  if (!is.null(refit)) {
    # pmed() fitted a formula-interface extract itself, so an unverifiable
    # refit there is recorded, not warned about.
    if (is.null(attr(extract, "probmed_design", exact = TRUE))) .refit_warn(refit, extract)
    diagnostics <- result@diagnostics
    diagnostics$refit_verified <- refit$status
    diagnostics$refit_reason <- refit$reason
    diagnostics$refit_vcov_agrees <- refit$vcov_agrees
    diagnostics$refit_recorded <- .recorded_fit(extract)$plain
    result@diagnostics <- diagnostics
  }
  if (!is.null(marker)) {
    diagnostics <- result@diagnostics
    diagnostics$interaction <- TRUE
    diagnostics$outcome_treatment <- attr(extract, "probmed_xm", exact = TRUE)$outcome_treatment
    diagnostics$outcome_treatment_level <- .xm_level(extract, x_ref, x_value)
    result@diagnostics <- diagnostics
  }
  .attach_nie(result, extract, x_ref, x_value)
}

#' Plugin Estimator (Point Estimate Only)
#'
#' @keywords internal
.pmed_plugin <- function(extract, x_ref, x_value, n_sim = 10000, seed = NULL, evaluator = "exact", ...) {
  # The nonparametric bootstrap can fall back on this estimate.
  .residual_sd_stop(extract)
  # Match bootstrap semantics: explicit seeds reset and then advance caller RNG.
  if (!is.null(seed)) set.seed(seed)
  # Extract parameters
  a <- extract@a_path
  # Mediator slope at the held level (the plain slope for an additive model).
  b <- .b_eff(extract@b_path, .xm_inter(extract), .xm_level(extract, x_ref, x_value))
  c_prime <- extract@c_prime
  sigma_y <- extract@sigma_y
  sigma_m <- extract@sigma_m
  std <- .std_for(extract, extract@estimates)

  # Compute P_med
  inputs <- list(
    a = a,
    b = b,
    c_prime = c_prime,
    x_ref = x_ref,
    x_value = x_value,
    sigma_y = sigma_y,
    sigma_m = sigma_m,
    family_y = extract@family_y,
    family_m = extract@family_m,
    i_y = .named_or(extract@estimates, "y_(Intercept)"),
    i_m = .named_or(extract@estimates, "m_(Intercept)"),
    lp_m0 = std$m,
    lp_y0 = std$y
  )
  # Indirect effect (a * b; a * theta_M(h) with an interaction)
  ie_est <- (a + 0) * b
  if (evaluator == "exact") {
    pmed_est <- do.call(.pmed_exact, inputs)[["pmed"]]
    if (is.na(pmed_est) || !all(is.finite(ie_est))) {
      stop("pmed() cannot compute P_med from this fit: P_med or the product of the paths is not finite. A coefficient or a residual SD may be ",
           "too large; rescale the variables.", call. = FALSE)
    }
  } else {
    pmed_est <- do.call(.pmed_core_simple, c(inputs, list(n_sim = n_sim)))
  }

  PmedResult(
    estimate = pmed_est,
    ci_lower = NA_real_,
    ci_upper = NA_real_,
    ci_level = NA_real_,
    method = "plugin",
    n_boot = NA_integer_,
    ie_estimate = ie_est,
    ie_ci_lower = NA_real_,
    ie_ci_upper = NA_real_,
    x_ref = x_ref,
    x_value = x_value,
    source_extract = extract,
    converged = TRUE
  )
}

#' Look up a named coefficient, returning a default when absent
#'
#' @keywords internal
.named_or <- function(estimates, name, default = 0) {
  if (!is.null(estimates) && name %in% names(estimates)) {
    unname(estimates[[name]])
  } else {
    default
  }
}

#' Is a family Gaussian (NULL is treated as Gaussian)?
#'
#' @keywords internal
.is_gaussian <- function(family) {
  is.null(family) || identical(family$family, "gaussian")
}

#' Simple P_med Core Computation
#'
#' Computes the mediation estimand
#' \eqn{P_{med} = P(Y(x, M(x)) > Y(x, M(x^*))) + \tfrac12 P(Y(x, M(x)) = Y(x, M(x^*)))}:
#' the mediator is drawn under BOTH treatment levels independently while the
#' treatment is held at `x_value` for both outcomes, so only the mediator input varies.
#' The common treatment term cancels for an additive Gaussian outcome.
#' For a binary outcome it can shift both risks and change their difference. The intercepts and
#' families matter only for non-Gaussian models (they cancel in the Gaussian
#' linear contrast); their defaults keep Gaussian behavior unchanged.
#' `lp_m0` / `lp_y0`, when given, are per-row covariate linear predictors
#' (see `.std_linear_predictors()`); each pair then draws one analysis row and
#' uses it in both arms, standardizing over the observed covariates.
#' `u`, when given, is an `n_sim` x 5 matrix of uniforms (see `.crn_uniforms()`)
#' used in place of fresh RNG draws via the inverse CDF. Reusing one `u` across
#' bootstrap draws (common random numbers) makes their Monte Carlo error move
#' together, so it no longer inflates the bootstrap spread.
#'
#' @keywords internal
.pmed_core_simple <- function(a, b, c_prime, x_ref, x_value,
                              sigma_y = 1, sigma_m = 1, n_sim = 10000,
                              family_y = NULL, family_m = NULL,
                              i_y = 0, i_m = 0,
                              lp_m0 = NULL, lp_y0 = NULL, u = NULL) {
  # Residual SDs are NULL/NA for non-Gaussian models; treat as 0 (unused there,
  # since the family branch draws responses directly). Callers stop first when a
  # Gaussian model has none: see `.residual_sd_stop()`.
  if (is.null(sigma_m) || is.na(sigma_m)) sigma_m <- 0
  if (is.null(sigma_y) || is.na(sigma_y)) sigma_y <- 0

  gaussian_m <- .is_gaussian(family_m)
  gaussian_y <- .is_gaussian(family_y)
  # Double, because a product of two integers overflows beyond 2^31 - 1.
  x_ref <- x_ref + 0
  x_value <- x_value + 0

  # --- Draw the mediator under BOTH treatment levels, independently ---
  # E[M | X] on the link scale; intercept cancels for Gaussian but is needed
  # for a nonlinear link.
  if (!is.null(lp_m0)) {
    # Standardize over the analysis rows: one row per pair, shared by both arms.
    rows <- if (is.null(u)) {
      sample.int(length(lp_m0), n_sim, replace = TRUE)
    } else {
      pmin(floor(u[, 1] * length(lp_m0)) + 1L, length(lp_m0))
    }
    i_m <- lp_m0[rows]
    i_y <- lp_y0[rows]
  }
  mu_m_t <- i_m + a * x_value # mediator mean under treatment
  mu_m_c <- i_m + a * x_ref # mediator mean under control
  if (!is.null(u)) {
    if (gaussian_m) {
      m_t <- mu_m_t + sigma_m * stats::qnorm(u[, 2])
      m_c <- mu_m_c + sigma_m * stats::qnorm(u[, 3])
    } else {
      m_t <- as.integer(u[, 2] < family_m$linkinv(mu_m_t))
      m_c <- as.integer(u[, 3] < family_m$linkinv(mu_m_c))
    }
  } else if (gaussian_m) {
    m_t <- stats::rnorm(n_sim, mean = mu_m_t, sd = sigma_m)
    m_c <- stats::rnorm(n_sim, mean = mu_m_c, sd = sigma_m)
  } else {
    # Non-Gaussian mediator (e.g. binary): draw responses on the correct scale
    m_t <- stats::rbinom(n_sim, 1, family_m$linkinv(mu_m_t))
    m_c <- stats::rbinom(n_sim, 1, family_m$linkinv(mu_m_c))
  }

  # --- Outcomes with treatment held at x_value for both scenarios ---
  eta_t <- i_y + b * m_t + c_prime * x_value # outcome lin. predictor, treated mediator
  eta_c <- i_y + b * m_c + c_prime * x_value # outcome lin. predictor, control mediator
  if (!is.null(u)) {
    if (gaussian_y) {
      y_t <- eta_t + sigma_y * stats::qnorm(u[, 4])
      y_c <- eta_c + sigma_y * stats::qnorm(u[, 5])
    } else {
      y_t <- as.integer(u[, 4] < family_y$linkinv(eta_t))
      y_c <- as.integer(u[, 5] < family_y$linkinv(eta_c))
    }
  } else if (gaussian_y) {
    y_t <- eta_t + stats::rnorm(n_sim, 0, sigma_y)
    y_c <- eta_c + stats::rnorm(n_sim, 0, sigma_y)
  } else {
    # Non-Gaussian outcome (e.g. binary): map through the link, draw responses
    y_t <- stats::rbinom(n_sim, 1, family_y$linkinv(eta_t))
    y_c <- stats::rbinom(n_sim, 1, family_y$linkinv(eta_c))
  }

  # P_med = P(Y(x, M(x)) > Y(x, M(x*))) + 0.5 * P(tie)   (Definition 1)
  mean(y_t > y_c) + 0.5 * mean(y_t == y_c)
}

#' Uniforms for common random numbers in `.pmed_core_simple()`
#'
#' Columns: standardization row, M(x), M(x*), Y | M(x), Y | M(x*).
#'
#' @keywords internal
.crn_uniforms <- function(n_sim) {
  matrix(stats::runif(5L * n_sim), ncol = 5L)
}
