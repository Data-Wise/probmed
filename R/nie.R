#' Natural indirect effect on the response scale for binary models (#191)
#'
#' `E[Y(x, M(x))] - E[Y(x, M(x*))]`, averaged over the covariate rows that P_med uses, with the
#' treatment held at x in both terms. Computed exactly from the coefficients (no random numbers), so
#' for a binary outcome it is `2 * P_med - 1` of the exact P_med and not of a simulated one. The arguments are those of `.pmed_core_simple()`:
#' `lp_m0` and `lp_y0`, when given, already contain the intercepts and replace them.
#'
#' @return One number; `NA` when it is not finite (overflow).
#' @name nie-binary
#' @keywords internal
.nie_binary <- function(a, b, c_prime, x_ref, x_value, sigma_m, family_y, family_m,
                        i_y = 0, i_m = 0, lp_m0 = NULL, lp_y0 = NULL) {
  link_m <- .nie_link(family_m)
  link_y <- .nie_link(family_y)
  if (!is.null(lp_m0)) {
    i_m <- lp_m0
    i_y <- lp_y0
  }
  # Double, because a product of two integers overflows beyond 2^31 - 1.
  x_ref <- x_ref + 0
  x_value <- x_value + 0
  m_t <- unname(i_m + a * x_value)
  m_c <- unname(i_m + a * x_ref)
  u <- unname(i_y + c_prime * x_value)
  b <- unname(b)
  rows <- if (link_m == "identity") {
    # The mediator's residual is averaged out inside the risk.
    s <- abs(b * sigma_m)
    .nie_risk(u + b * m_t, s, link_y) - .nie_risk(u + b * m_c, s, link_y)
  } else {
    # Exact sum over the two mediator values.
    shift <- if (link_y == "identity") b else .nie_inverse(u + b, link_y) - .nie_inverse(u, link_y)
    (.nie_inverse(m_t, link_m) - .nie_inverse(m_c, link_m)) * shift
  }
  .nie_finite(mean(rows))
}

#' @rdname nie-binary
#' @param family A family object, or `NULL` for Gaussian.
#' @keywords internal
.nie_link <- function(family) {
  if (.is_gaussian(family)) return("identity")
  if (!identical(family$family, "binomial") || !family$link %in% c("logit", "probit")) {
    stop("The natural indirect effect needs Gaussian models, or binomial models with a logit or probit ",
         "link; this one is ", family$family, "(\"", family$link, "\").", call. = FALSE)
  }
  family$link
}

#' @rdname nie-binary
#' @keywords internal
.nie_inverse <- function(v, link) if (link == "probit") stats::pnorm(v) else stats::plogis(v)

#' @rdname nie-binary
#' @param x Numeric.
#' @keywords internal
.nie_finite <- function(x) {
  x[!is.finite(x)] <- NA_real_
  # `+ 0` turns -0 into 0.
  x + 0
}

#' Risk averaged over a normal mediator residual
#'
#' `E[g(v + s * Z)]` with Z standard normal, for each `v`. Probit: exact. Logit: the trapezoid rule on
#' `[-8.5, 8.5]` up to s = 300 (error below 2e-9), and above it the expansion of the logistic variable
#' around a steep normal one (error at most 1.3e-10).
#' @param v Linear predictor at the mean of the mediator, one value per row.
#' @param s Residual SD on the linear predictor's scale, one number >= 0.
#' @param link `"logit"` or `"probit"`.
#' @keywords internal
.nie_risk <- function(v, s, link) {
  if (!is.finite(s)) return(rep(NA_real_, length(v)))
  if (s == 0) return(.nie_inverse(v, link))
  if (link == "probit") {
    # From 1e10 on, sqrt(1 + s^2) equals s, and s^2 could overflow.
    return(stats::pnorm(v / if (s > 1e10) s else sqrt(1 + s^2)))
  }
  if (s > 300) {
    mu <- v / s
    return(stats::pnorm(mu) - pi^2 / (6 * s^2) * mu * stats::dnorm(mu))
  }
  n <- .nie_panels(s)
  z <- seq(-8.5, 8.5, length.out = n + 1)
  w <- stats::dnorm(z) * 17 / n
  w[c(1, n + 1)] <- w[c(1, n + 1)] / 2
  # Blocks of rows: at most about 1e6 values at a time.
  block <- max(1, floor(1e6 / (n + 1)))
  out <- numeric(length(v))
  # One exp() per row and per node instead of one per pair, about five times faster. Not where exp() could overflow.
  small <- max(abs(v)) + 8.5 * s < 700
  for (from in seq(1, length(v), by = block)) {
    i <- from:min(from + block - 1, length(v))
    p <- if (small %in% TRUE) 1 / (1 + outer(exp(-v[i]), exp(-s * z))) else stats::plogis(outer(v[i], s * z, "+"))
    out[i] <- p %*% w
  }
  out
}

#' @rdname dot-nie_risk
#' @keywords internal
.nie_panels <- function(s) max(170, ceiling(17 * s))

#' Read an NIE property of a result
#'
#' Results saved by versions before 0.8.0 lack the `nie_*` properties: give the default (#191).
#' @param x A [PmedResult].
#' @param name Name of the property.
#' @keywords internal
.nie <- function(x, name) {
  if (S7::prop_exists(x, name)) return(S7::prop(x, name))
  if (name == "nie_boot_estimates") numeric(0) else NA_real_
}

#' @rdname dot-nie
#' @keywords internal
.is_parallel_result <- function(x) S7::S7_inherits(x@source_extract, medfit::ParallelMediationData)

# Parallel MBCO results of 0.11.1 and earlier: their search could miss, so their limits can be too narrow (#248).
.unsearched_limits <- function(x) {
  x@method == "mbco" && .is_parallel_result(x) && !isTRUE(x@diagnostics$pmed$certified)
}

#' @rdname dot-nie
#' @param which `"family_m"` or `"family_y"`; a parallel extract has neither and is Gaussian.
#' @keywords internal
.result_gaussian <- function(x, which) {
  ex <- x@source_extract
  !S7::S7_inherits(ex) || !S7::prop_exists(ex, which) || .is_gaussian(S7::prop(ex, which))
}

#' Attach the natural indirect effect to a finished result (#191)
#'
#' Called once, where `.pmed_compute()` and `.pmed_compute_parallel()` return, so after every stop.
#' Draws no random numbers and changes no other property. Gaussian models: the stored indirect
#' effect (estimate, draws and bounds) times the contrast. Binary models: from the draws in
#' `nie_boot_estimates` and the formula at the fit. `diagnostics$nie` records why an interval is missing.
#' @param res A [PmedResult] of this call.
#' @param extract The extract it was computed from.
#' @param x_ref,x_value The contrast.
#' @keywords internal
.attach_nie <- function(res, extract, x_ref, x_value) {
  dg <- res@diagnostics
  delta <- .contrast(x_ref, x_value)
  incomplete <- identical(dg$interval_status, "bootstrap_incomplete")
  none <- c(NA_real_, NA_real_)
  if (.result_gaussian(res, "family_m") && .result_gaussian(res, "family_y")) {
    raw <- unname(c(res@ie_estimate, res@ie_ci_lower, res@ie_ci_upper))
    value <- .nie_finite(raw * delta)
    draws <- .nie_finite(unname(res@ie_boot_estimates) * delta)
    estimate <- value[1]
    ci <- if (delta < 0) value[3:2] else value[2:3]
    bad_value <- anyNA(value[!is.na(raw)])
    bad_draw <- anyNA(draws[is.finite(res@boot_estimates)])
    # The mean of the other draws could be biased.
    if (bad_draw) estimate <- .nie_fit(extract, x_ref, x_value)
  } else {
    draws <- .nie_finite(res@nie_boot_estimates)
    valid <- draws[is.finite(res@boot_estimates)]
    bad_draw <- anyNA(valid)
    usable <- length(valid) > 0L && !bad_draw && !incomplete
    estimate <- if (usable && res@method != "model_bootstrap") mean(valid) else .nie_fit(extract, x_ref, x_value)
    ci <- if (usable) {
      alpha <- 1 - res@ci_level
      stats::quantile(valid, c(alpha / 2, 1 - alpha / 2), names = FALSE)
    } else none
    bad_value <- is.na(estimate)
  }

  # The first case that applies counts.
  info <- if (incomplete) {
    c("bootstrap_incomplete", "fewer than 99% valid draws")
  } else if (bad_draw || bad_value) {
    ci <- none
    c("nonfinite", if (bad_draw) "the NIE of a draw is not finite" else "the NIE is not finite")
  } else if (res@method == "mbco") {
    reason <- dg$ie$reason %||% NA_character_
    if (is.na(reason) && !isTRUE(dg$ie$verified)) reason <- "the limits were not verified"
    c(dg$ie$status, reason)
  } else {
    c(if (res@method == "plugin") "none" else "ok", NA_character_)
  }
  dg$nie <- list(status = info[1], reason = info[2])
  S7::props(res) <- list(
    diagnostics = dg, nie_estimate = estimate, nie_ci_lower = ci[1], nie_ci_upper = ci[2], nie_boot_estimates = draws
  )
  res
}

#' @rdname dot-attach_nie
#' @keywords internal
.nie_fit <- function(extract, x_ref, x_value) {
  if (S7::S7_inherits(extract, medfit::ParallelMediationData)) {
    return(.nie_finite(sum((extract@a_paths + 0) * extract@b_paths) * .contrast(x_ref, x_value)))
  }
  b <- .b_eff(extract@b_path, .xm_inter(extract), .xm_level(extract, x_ref, x_value))
  if (.is_gaussian(extract@family_m) && .is_gaussian(extract@family_y)) {
    return(.nie_finite(unname((extract@a_path + 0) * b) * .contrast(x_ref, x_value)))
  }
  # Rebuilding the design may evaluate a term that draws random numbers.
  std <- .with_preserved_rng(.std_for(extract, extract@estimates))
  .nie_binary(
    extract@a_path, b, extract@c_prime, x_ref, x_value, extract@sigma_m, extract@family_y, extract@family_m,
    i_y = .named_or(extract@estimates, "y_(Intercept)"), i_m = .named_or(extract@estimates, "m_(Intercept)"),
    lp_m0 = std$m, lp_y0 = std$y
  )
}
