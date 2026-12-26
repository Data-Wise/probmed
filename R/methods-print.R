# Parallel-mediation diagnostics: silent when the residual-correlation check ran and the
# independent kernel agrees with the full-covariance probability within 0.01.
.print_parallel_diagnostics <- function(pd) {
  if (is.null(pd)) return(invisible(NULL))
  if (isFALSE(pd$residual_correlation_checked)) {
    cat("Mediator residual correlation not checked:", pd$reason, "\n")
  } else if (abs(pd$estimate_with_residual_correlation - pd$estimate_independent_residuals) > 0.01) {
    cat(sprintf(paste0("Mediator residual correlation: largest |r| = %.2f; P_med with it = %.3f ",
                       "(independent residuals assumed: %.3f).\n"),
                pd$max_abs_residual_correlation, pd$estimate_with_residual_correlation,
                pd$estimate_independent_residuals))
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
  if (!is.na(x@ie_estimate)) {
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
  if (length(x@diagnostics$pmed)) {
    cat("Interval status (P_med / IE):", x@diagnostics$pmed$status,
        "/", x@diagnostics$ie$status, "\n")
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
