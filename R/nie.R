#' Natural indirect effect on the response scale for binary models (#191)
#'
#' `E[Y(x, M(x))] - E[Y(x, M(x*))]`, averaged over the covariate rows that P_med uses, with the
#' treatment held at x in both terms. Computed exactly from the coefficients (no random numbers), so
#' it is not `2 * P_med - 1` of the simulated P_med. The arguments are those of `.pmed_core_simple()`:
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
  for (from in seq(1, length(v), by = block)) {
    i <- from:min(from + block - 1, length(v))
    out[i] <- stats::plogis(outer(v[i], s * z, "+")) %*% w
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

#' @rdname dot-nie
#' @param which `"family_m"` or `"family_y"`; a parallel extract has neither and is Gaussian.
#' @keywords internal
.result_gaussian <- function(x, which) {
  ex <- x@source_extract
  is.null(ex) || !S7::prop_exists(ex, which) || .is_gaussian(S7::prop(ex, which))
}
