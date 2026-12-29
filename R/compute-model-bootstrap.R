#' Model-based response bootstrap for P_med (opt-in)
#'
#' Holds the observed treatment and covariate rows fixed and, for each draw,
#' simulates a complete synthetic dataset from the fitted sequential models:
#' the mediator from its fitted conditional model, then the outcome from its
#' fitted model **using the simulated mediator**. Both equations are refitted
#' on those same rows (so coefficients and residual scales are re-estimated
#' jointly, keeping their pairing), and P_med is recomputed, standardized over
#' the original covariate rows when the model needs it.
#'
#' The point estimate is the fitted-model plug-in estimate (not the mean of
#' the draws, which is the legacy bootstraps' convention). The interval is the
#' percentile interval of the valid draws, reported only when at least 99% of
#' the requested draws are valid (finite estimate, converged supported fits,
#' no separation); otherwise both bounds are `NA` with status
#' `"bootstrap_incomplete"`. Failed draws are never recycled or replaced.
#'
#' Without simulation (`evaluator = "exact"`, the default) the point estimate and every draw are
#' `.pmed_exact()` at their own coefficients and residual SDs. The next paragraph concerns
#' `evaluator = "simulate"` only.
#'
#' Monte Carlo control: every draw evaluates P_med on one shared set of
#' uniforms `u` (common random numbers), reducing independent per-draw noise.
#' To remove the shared anchor shift, each draw is re-centered as
#' `P_u(draw) - P_u(fit) + point`, where `P_u(fit)` is P_med at the fitted
#' coefficients on the same `u` (a control variate) and `point` uses
#' `100 * n_sim` simulated pairs. Parameter-dependent finite-`n_sim` error
#' remains; this correction does not guarantee unchanged interval width.
#' The point estimate's Monte Carlo standard deviation is at most approximately
#' `0.5 / sqrt(100 * n_sim)` for independent bounded pair scores.
#'
#' This models uncertainty under the specified sequential model and its
#' assumed confounding structure. It does not correct misspecification, and it
#' does not resample the covariate distribution.
#'
#' @keywords internal
.pmed_model_boot <- function(extract, x_ref, x_value, n_boot, ci_level, seed,
                             n_sim = 10000, evaluator = "exact", ...) {
  if (is.null(extract@data)) {
    stop("method = \"model_bootstrap\" needs the source data (and, for binary ",
         "models, the 'lpSolve' package to check separation).", call. = FALSE)
  }
  family_m <- if (is.null(extract@family_m)) stats::gaussian() else extract@family_m
  family_y <- if (is.null(extract@family_y)) stats::gaussian() else extract@family_y
  gaussian_m <- .is_gaussian(family_m)
  gaussian_y <- .is_gaussian(family_y)
  tx <- extract@treatment
  med <- extract@mediator

  # Before the seed, so that a stop leaves the random-number stream alone.
  design <- .with_preserved_rng(.refit_design(extract))
  co <- .model_boot_coefs(extract, design)
  if (!is.null(seed)) set.seed(seed)
  sigma_m <- extract@sigma_m
  sigma_y <- extract@sigma_y
  needs_std <- .needs_standardization(extract)
  # Held-level mediator slope b + d * h (the plain slope when additive): the
  # level comes from this call's contrast, the label from the marker.
  label <- .xm_coef_name(extract)
  label <- if (is.null(label)) NULL else sub("^y_", "", label)
  h <- .xm_level(extract, x_ref, x_value)
  slope <- function(cy) .b_eff(cy[[med]], if (is.null(label)) 0 else cy[[label]], h)

  # Point estimate: the fitted-model (standardized) plug-in.
  exact <- evaluator == "exact"
  point <- .pmed_plugin(extract, x_ref, x_value, n_sim = 100 * n_sim, evaluator = evaluator)@estimate
  if (!exact) u <- .crn_uniforms(n_sim)
  # The arguments that P_med and the NIE share, from one pair of fitted equations.
  inputs <- function(cm, cy, sm) {
    std <- if (needs_std) {
      .std_linear_predictors(design, cm, cy, tx, med)
    } else list(m = NULL, y = NULL)
    list(
      a = cm[[tx]], b = slope(cy),
      c_prime = if (tx %in% names(cy)) cy[[tx]] else 0,
      x_ref = x_ref, x_value = x_value, sigma_m = sm,
      family_y = family_y, family_m = family_m,
      i_y = if ("(Intercept)" %in% names(cy)) cy[["(Intercept)"]] else 0,
      i_m = if ("(Intercept)" %in% names(cm)) cm[["(Intercept)"]] else 0,
      lp_m0 = std$m, lp_y0 = std$y
    )
  }
  p_u <- function(cm, cy, sm, sy) {
    do.call(.pmed_core_simple, c(inputs(cm, cy, sm), list(sigma_y = sy, n_sim = n_sim, u = u)))
  }
  # Control variate: the fitted model on the same u. Simulation only.
  if (!exact) {
    anchor <- p_u(co$m, co$y,
                  if (gaussian_m) sigma_m else NA_real_,
                  if (gaussian_y) sigma_y else NA_real_)
  }
  ie_point <- unname(co$m[[tx]] * slope(co$y))

  eta_m <- drop(design$m %*% co$m)
  reasons <- character(n_boot)
  boot_estimates <- rep(NA_real_, n_boot)
  ie_boot <- rep(NA_real_, n_boot)
  binary <- !(gaussian_m && gaussian_y)
  nie_boot <- if (binary) rep(NA_real_, n_boot) else numeric(0)

  slow <- 0L
  for (i in seq_len(n_boot)) {
    dr <- .mb_draw(design, co, eta_m, sigma_m, sigma_y, family_m, family_y,
                   tx, med, label)
    if (!is.na(dr$reason)) {
      slow <- .count_slow_separation(slow, dr$reason)
      reasons[i] <- if (dr$reason == "timeout") "unchecked" else dr$reason
      next
    }
    cm <- dr$coef_m
    cy <- dr$coef_y
    sm <- dr$sigma_m_hat
    sy <- dr$sigma_y_hat
    # Standardized over the ORIGINAL covariate rows (fixed target).
    if (exact) {
      value <- do.call(.pmed_exact, c(inputs(cm, cy, sm), list(sigma_y = sy)))
      est <- value[["pmed"]]
    } else {
      est <- tryCatch(p_u(cm, cy, sm, sy) - anchor + point,
                      error = function(e) NA_real_)
    }
    if (!is.finite(est) || !is.finite(cm[[tx]] * slope(cy)) ||
        (gaussian_m && !is.finite(sm)) || (gaussian_y && !is.finite(sy))) {
      reasons[i] <- "nonfinite"
      next
    }
    boot_estimates[i] <- min(max(est, 0), 1)
    ie_boot[i] <- cm[[tx]] * slope(cy)
    if (binary) nie_boot[i] <- if (exact) value[["nie"]] else do.call(.nie_binary, inputs(cm, cy, sm))
    reasons[i] <- "ok"
  }

  valid <- reasons == "ok"
  n_valid <- sum(valid)
  complete <- n_valid >= ceiling(0.99 * n_boot)
  .undecided_warning(complete, sum(reasons == "unchecked"), n_boot)
  alpha <- 1 - ci_level
  probs <- c(alpha / 2, 1 - alpha / 2)
  if (complete) {
    ci <- stats::quantile(boot_estimates[valid], probs, names = FALSE)
    ie_ci <- stats::quantile(ie_boot[valid], probs, names = FALSE)
    status <- "ok"
    endpoint_status <- c(lower = "percentile", upper = "percentile")
  } else {
    ci <- ie_ci <- c(NA_real_, NA_real_)
    status <- "bootstrap_incomplete"
    endpoint_status <- c(lower = "failed", upper = "failed")
  }
  failures <- table(factor(reasons[!valid],
    levels = c("separated", "unchecked", "nonconvergence", "rank_loss", "nonfinite",
               "fit_error")))

  PmedResult(
    estimate = point,
    ci_lower = ci[1],
    ci_upper = ci[2],
    ci_level = ci_level,
    method = "model_bootstrap",
    n_boot = as.integer(n_boot),
    boot_estimates = boot_estimates,
    ie_estimate = ie_point,
    ie_ci_lower = ie_ci[1],
    ie_ci_upper = ie_ci[2],
    ie_boot_estimates = ie_boot,
    x_ref = x_ref,
    x_value = x_value,
    source_extract = extract,
    converged = complete,
    diagnostics = list(
      interval_status = status,
      endpoint_status = endpoint_status,
      n_requested = as.integer(n_boot),
      n_valid = as.integer(n_valid),
      completion_rule = 0.99,
      failures = stats::setNames(as.integer(failures), names(failures)),
      separated_draws = as.integer(sum(reasons == "separated")),
      n_sim = if (exact) NA_integer_ else as.integer(n_sim)
    ),
    nie_boot_estimates = nie_boot
  )
}

#' Coefficients of the two fitted equations, one per design column
#'
#' SEM extracts name a covariate's coefficient `M~C`, not `m_C`, so it is not found: stop, because
#' every draw would fail (#242). They carry no `m_(Intercept)` either. The intercept that
#' `.refit_design()` adds gets the coefficient 0: both equations are Gaussian there, and a constant
#' shift changes neither the refitted slopes and residual SDs nor P_med (#243).
#' @keywords internal
.model_boot_coefs <- function(extract, design) {
  co <- .split_coefs(extract@estimates, design)
  if (.is_gaussian_sem(extract)) {
    co <- lapply(co, function(b) replace(b, names(b) == "(Intercept)" & is.na(b), 0))
  }
  missing <- unique(unlist(lapply(co, function(b) names(b)[is.na(b)])))
  if (length(missing)) {
    stop("method = \"model_bootstrap\" cannot use this extract: it has no coefficient for ",
         paste0("`", missing, "`", collapse = ", "), " under the name that this method looks up, ",
         if (any(c(extract@treatment, extract@mediator) %in% missing)) {
           # A raw SEM extract always names its paths, so this is a standardized one that
           # `.sem_standardized_stop()` could not recognize.
           paste0("as in a lavaan extract made with standardized = TRUE. Extract with ",
                  "standardized = FALSE (GitHub #241).")
         } else {
           paste0("as in lavaan and medfit::fit_sem() models with covariates. Use method = ",
                  "\"parametric_bootstrap\", \"nonparametric_bootstrap\" or \"mbco\" ",
                  "(GitHub #242).")
         }, call. = FALSE)
  }
  co
}

#' One draw of the model-based response bootstrap
#'
#' Simulates `M*` from the fitted mediator model, assigns it into the outcome
#' design, refreshes the interaction column `label` (`X:M` or `M:X`, `NULL`
#' when additive) from `M*`, computes the outcome linear predictor `eta_y`
#' with the fitted (raw) outcome coefficients, simulates `Y*`, checks separation and refits
#' both equations on the same rows. The RNG calls are those of the loop in
#' `.pmed_model_boot()`, in the same order. The refresh must come before
#' `eta_y`: one `dy` feeds both the simulation and the refit, so a stale column
#' is self-consistent and invisible in the estimates (#192).
#'
#' @return `list(coef_m, coef_y, dy, eta_y, sigma_m_hat, sigma_y_hat, reason)`:
#'   the refit coefficients, the outcome design used for this draw, its linear
#'   predictor, the refit residual SDs (`NA` for a non-Gaussian equation), and
#'   `reason`, `NA` for a usable draw or the failure the loop records.
#' @keywords internal
.mb_draw <- function(design, co, eta_m, sigma_m, sigma_y, family_m, family_y,
                     tx, med, label = NULL) {
  gaussian_m <- .is_gaussian(family_m)
  gaussian_y <- .is_gaussian(family_y)
  n <- nrow(design$m)
  out <- function(reason, fit_m = NULL, fit_y = NULL) {
    list(
      coef_m = if (is.null(fit_m)) NULL else fit_m$coefficients,
      coef_y = if (is.null(fit_y)) NULL else fit_y$coefficients,
      dy = dy, eta_y = eta_y,
      sigma_m_hat = if (gaussian_m && !is.null(fit_m)) {
        sqrt(fit_m$deviance / fit_m$df.residual)
      } else NA_real_,
      sigma_y_hat = if (gaussian_y && !is.null(fit_y)) {
        sqrt(fit_y$deviance / fit_y$df.residual)
      } else NA_real_,
      reason = reason
    )
  }
  # Simulate M | X, C, then Y | X, M*, C on the observed rows.
  m_star <- if (gaussian_m) {
    eta_m + stats::rnorm(n, 0, sigma_m)
  } else {
    stats::rbinom(n, 1, family_m$linkinv(eta_m))
  }
  dy <- design$y
  dy[, med] <- m_star
  if (!is.null(label)) dy[, label] <- dy[, tx] * m_star
  eta_y <- drop(dy %*% co$y)
  y_star <- if (gaussian_y) {
    eta_y + stats::rnorm(n, 0, sigma_y)
  } else {
    stats::rbinom(n, 1, family_y$linkinv(eta_y))
  }

  sep <- c(if (!gaussian_m) .detect_separation(design$m, m_star),
           if (!gaussian_y) .detect_separation(dy, y_star))
  if (any(sep == "timeout")) return(out("timeout"))
  if (any(sep == "separated")) return(out("separated"))
  if (any(sep != "ok")) return(out("unchecked"))

  fit_m <- tryCatch(suppressWarnings(
    stats::glm.fit(design$m, m_star, family = family_m)), error = function(e) NULL)
  fit_y <- tryCatch(suppressWarnings(
    stats::glm.fit(dy, y_star, family = family_y)), error = function(e) NULL)
  if (is.null(fit_m) || is.null(fit_y)) return(out("fit_error"))
  if (!isTRUE(fit_m$converged) || !isTRUE(fit_y$converged)) {
    return(out("nonconvergence"))
  }
  if (fit_m$rank < ncol(design$m) || fit_y$rank < ncol(dy)) {
    return(out("rank_loss"))
  }
  if (!all(is.finite(fit_m$coefficients)) || !all(is.finite(fit_y$coefficients))) {
    return(out("nonfinite"))
  }
  out(NA_character_, fit_m, fit_y)
}
