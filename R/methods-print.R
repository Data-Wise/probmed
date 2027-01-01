# Parallel mediation: one line says where the covariance of the mediators' residuals comes from, more when it matters.
# Results saved before 0.13.0 have no `residual_covariance`; they assumed uncorrelated residuals.
.print_parallel_diagnostics <- function(pd) {
  if (is.null(pd)) return(invisible(NULL))
  checked <- !isFALSE(pd$residual_correlation_checked)
  largest <- sprintf("(largest |r| = %.2f)", if (is.null(pd$max_abs_residual_correlation)) NA_real_ else pd$max_abs_residual_correlation)
  line <- switch(
    if (is.null(pd$residual_covariance)) "none" else pd$residual_covariance,
    stated_zero = "uncorrelated, as stated in the model.",
    model = paste0("covariances as in the model ", largest, "."),
    data = paste0("correlation from the data ", largest, "."),
    independent = if (checked) "taken as uncorrelated (the method assumes it)." else paste0("taken as uncorrelated (", pd$reason, ").")
  )
  if (!is.null(line)) {
    cat("Mediator residuals: ", line, if (length(pd$unstated_pairs) && pd$residual_covariance %in% c("model", "data")) {
      " The model does not state every pair."
    }, "\n", sep = "")
  }
  if (!checked) {
    if (!identical(pd$residual_covariance, "independent")) cat("Mediator residual correlation not checked:", pd$reason, "\n")
  } else if (abs(pd$estimate_with_residual_correlation - pd$estimate_independent_residuals) > 0.01) {
    text <- if (identical(pd$residual_covariance, "data")) {
      "Mediator residual correlation: largest |r| = %.2f; plugin P_med with it = %.3f (without it: %.3f).\n"
    } else {
      "Mediator residual correlation: largest |r| = %.2f; P_med with it = %.3f (independent residuals assumed: %.3f).\n"
    }
    cat(sprintf(text, pd$max_abs_residual_correlation, pd$estimate_with_residual_correlation,
                pd$estimate_independent_residuals))
  }
  if (isTRUE(pd$interval_too_narrow)) {
    cat(sprintf(paste0("Mediator residual correlation: the interval is probably too narrow (standard error of the ",
                       "indirect effect %.0f%% larger with it).\n"), 100 * (pd$se_ratio - 1)))
  }
  invisible(NULL)
}

# The block of the natural indirect effect; nothing for a result without one (saved before 0.8.0).
.print_nie <- function(x, digits, held = NULL) {
  estimate <- .nie(x, "nie_estimate")
  info <- x@diagnostics$nie
  if (is.na(estimate) && is.null(info)) return(invisible(NULL))
  cat("\nNatural Indirect Effect (", if (.result_gaussian(x, "family_y")) "outcome scale" else "risk difference", ")",
      if (!is.null(held)) paste(" at h =", format(held, digits = digits)), ":\n", sep = "")
  cat("Estimate:", format(estimate, digits = digits), "\n")
  ci <- c(.nie(x, "nie_ci_lower"), .nie(x, "nie_ci_upper"))
  level <- if (!is.na(x@ci_level)) paste0(x@ci_level * 100, "% CI:")
  if (!anyNA(ci)) {
    cat(level, "[", format(ci[1], digits = digits), ", ", format(ci[2], digits = digits), "]\n")
  } else if (!is.null(info) && !is.na(info$reason)) {
    cat(if (is.null(level)) "Not reported: " else paste0(level, " not reported ("), info$reason,
        if (!is.null(level)) ")", "\n", sep = "")
  }
  invisible(NULL)
}

# TRUE where the coefficient product is the NIE by construction. A rule on the model, not a
# comparison of numbers. Parallel MBCO before 0.12.0 keeps the product, because only the product has limits there.
.product_repeats_nie <- function(x) {
  is.finite(.nie(x, "nie_estimate")) && isTRUE(.contrast(x@x_ref, x@x_value) == 1) &&
    .result_gaussian(x, "family_m") && .result_gaussian(x, "family_y") &&
    !.unsearched_limits(x)
}

# How P_med was computed; nothing for a result saved before 0.9.0, which does not say.
.print_evaluator <- function(x) {
  evaluator <- x@diagnostics$evaluator
  if (identical(evaluator, "exact")) {
    cat("P_med: exact\n")
  } else if (identical(evaluator, "simulate")) {
    cat("P_med: simulated, n_sim = ", format(x@diagnostics$n_sim, scientific = FALSE),
        if (x@method == "model_bootstrap") ", 100 times as many for the estimate", "\n", sep = "")
  }
  invisible(NULL)
}

#' Print PmedResult
#'
#' @name print-PmedResult
S7::method(print, PmedResult) <- function(x, digits = 3, ...) {
  cat("\n")
  cat("P_med: Probability of Mediated Shift\n")
  cat("====================================\n\n")

  cat("Estimate:", format(x@estimate, digits = digits), "\n")

  if (!is.na(x@ci_lower)) {
    cat(
      paste0(x@ci_level * 100, "% CI: ["),
      format(x@ci_lower, digits = digits), ", ",
      format(x@ci_upper, digits = digits), "]\n"
    )
  }

  interaction <- isTRUE(x@diagnostics$interaction)
  held <- x@diagnostics$outcome_treatment_level
  .print_nie(x, digits, if (interaction) held)
  if (!is.na(x@ie_estimate) && !.product_repeats_nie(x)) {
    if (interaction) {
      cat("\nProduct of Coefficients, a * theta_M(h) at h =", format(held, digits = digits),
          "(fitted scales):\n")
    } else {
      cat("\nProduct of Coefficients (fitted scales):\n")
    }
    cat("Estimate:", format(x@ie_estimate, digits = digits), "\n")
    if (!is.na(x@ie_ci_lower)) {
      cat(
        paste0(x@ci_level * 100, "% CI: ["),
        format(x@ie_ci_lower, digits = digits), ", ",
        format(x@ie_ci_upper, digits = digits), "]\n"
      )
    }
  }

  cat("\n")
  cat("Inference:", x@method, "\n")
  .print_evaluator(x)
  if (length(x@diagnostics$pmed)) {
    cat("Interval status (P_med / IE):", x@diagnostics$pmed$status,
        "/", x@diagnostics$ie$status, "\n")
    if (isTRUE(x@diagnostics$pmed$certified) && !isTRUE(x@diagnostics$pmed$verified)) {
      cat("P_med interval not reported: ", x@diagnostics$pmed$reason, ". A bootstrap method can give one.\n", sep = "")
    }
    if (.unsearched_limits(x)) {
      cat("Note: with several mediators these limits can be too narrow in small samples with",
          "strongly correlated mediators (GitHub #248).\n")
    }
    if (isTRUE(x@diagnostics$pmed$near_double_null)) {
      cat("Note: neither path is individually significant",
          if (interaction) "(near a = theta_M(h) = 0);" else "(near a = b = 0);",
          "the MBCO interval may be conservative here (in additive-model simulations\n",
          "at the double null, coverage approached 1 - alpha^2).\n")
    }
  }
  .print_parallel_diagnostics(x@diagnostics$parallel)
  if (!is.na(x@n_boot)) {
    cat("Bootstrap samples:", x@n_boot, "\n")
  }
  dg <- x@diagnostics
  if ("refit_verified" %in% names(dg) && is.na(dg$refit_verified)) {
    cat("Refit check: not run (", dg$refit_reason, "); ",
        if (isTRUE(dg$refit_recorded)) "medfit recorded no offset and no weights other than 1" else "weights and offsets were not checked",
        ".\n", sep = "")
  }
  if (identical(dg$point_method, "plugin")) {
    cat("Point estimates use the original plug-in fit.\n")
  }
  if (!is.null(dg$n_valid) && !is.null(dg$n_requested) &&
      (dg$n_valid < dg$n_requested || identical(dg$interval_status, "bootstrap_incomplete"))) {
    cat("Valid bootstrap draws:", dg$n_valid, "of", dg$n_requested,
        if (identical(dg$interval_status, "bootstrap_incomplete"))
          "(incomplete: interval not reported)" else "", "\n")
    f <- dg$failures[dg$failures > 0]
    if (length(f)) {
      cat("Failed draws:", paste0(names(f), " = ", f, collapse = ", "), "\n")
    }
  }

  cat("\nTreatment contrast: X =", x@x_value, "vs. X* =", x@x_ref, "\n")
  cat("\nInterpretation:\n")
  if (interaction) {
    cat(
      "  Compare Y(", held, ", M(", x@x_value, ")) with Y(",
      held, ", M(", x@x_ref, ")).\n",
      "  The outcome-model treatment level is X = ", held, " (outcome_treatment = \"",
      x@diagnostics$outcome_treatment, "\"), where the mediator slope is b + d * X.\n",
      "  P_med = P(first outcome is higher) + 0.5 * P(tie).\n\n",
      sep = ""
    )
  } else {
    cat(
      "  Compare Y(", x@x_value, ", M(", x@x_value, ")) with Y(",
      x@x_value, ", M(", x@x_ref, ")).\n",
      "  P_med = P(first outcome is higher) + 0.5 * P(tie).\n\n",
      sep = ""
    )
  }

  invisible(x)
}

#' Summary Method
#'
#' @name summary-PmedResult
S7::method(summary, PmedResult) <- function(object, ...) {
  print(object, ...)

  if (length(object@boot_estimates) > 0) {
    cat("Bootstrap Distribution:\n")
    print(summary(object@boot_estimates))
    cat("\nStandard Error:", stats::sd(object@boot_estimates, na.rm = TRUE), "\n")
  }

  cat("\nSource:", object@source_extract@source_package, "\n")
  cat("Sample size:", object@source_extract@n_obs, "\n")

  invisible(object)
}

#' Why a result has no bootstrap distribution
#'
#' Two reasons need different advice: no bootstrap was run (name the methods
#' that run one; a parallel model has no `"model_bootstrap"`), or one ran and
#' every draw failed, which only `"model_bootstrap"` can return.
#' @param x A [PmedResult] without a finite bootstrap draw.
#' @return The message, one string.
#' @keywords internal
.no_draws_message <- function(x) {
  n_draws <- length(x@boot_estimates)
  if (n_draws > 0L) {
    return(paste0(
      "No bootstrap distribution: none of the ", n_draws, " draws gave a finite P_med. ",
      "See `@diagnostics$failures` for the reasons and `@diagnostics$n_valid` for the ",
      "number of usable draws."
    ))
  }
  parallel <- S7::S7_inherits(x@source_extract, medfit::ParallelMediationData)
  methods <- c("parametric_bootstrap", "nonparametric_bootstrap",
               if (!parallel) "model_bootstrap")
  paste0(
    "No bootstrap distribution: method = \"", x@method, "\" draws no bootstrap samples. ",
    "Use `pmed()` with method = ", paste0("\"", methods, "\"", collapse = " or "), ". ",
    "They need observed mediators, and only \"parametric_bootstrap\" runs without stored data."
  )
}

#' Plot Bootstrap Distribution
#'
#' @name plot-PmedResult
S7::method(plot, PmedResult) <- function(x, ...) {
  if (!any(is.finite(x@boot_estimates))) {
    stop(.no_draws_message(x), call. = FALSE)
  }

  graphics::hist(
    x@boot_estimates,
    main = "Bootstrap Distribution of P_med",
    xlab = "P_med",
    col = "skyblue",
    border = "white",
    xlim = c(0, 1),
    ...
  )

  graphics::abline(v = x@estimate, col = "red", lwd = 2, lty = 2)
  has_ci <- is.finite(x@ci_lower) && is.finite(x@ci_upper)
  if (has_ci) {
    graphics::abline(v = c(x@ci_lower, x@ci_upper), col = "blue", lwd = 2, lty = 2)
  }

  graphics::legend(
    "topright",
    legend = c("Point Estimate", if (has_ci) paste0(x@ci_level * 100, "% CI")),
    col = c("red", if (has_ci) "blue"),
    lty = 2,
    lwd = 2
  )

  invisible(x)
}
