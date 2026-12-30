#' The `evaluator` argument of [pmed()]
#'
#' @param evaluator The argument as supplied.
#' @param supplied Was it supplied?
#' @param n_sim_supplied Was `n_sim` supplied?
#' @param simulates Can this method simulate P_med? `FALSE` for `"mbco"` and for several mediators.
#' @return `"exact"` or `"simulate"`. Gives one message when `n_sim` was supplied and no longer matters.
#' @keywords internal
.check_evaluator <- function(evaluator, supplied, n_sim_supplied = FALSE, simulates = TRUE) {
  if (!supplied) {
    if (n_sim_supplied && simulates) {
      message("`n_sim` is not used: P_med is now computed without simulation. Use evaluator = \"simulate\" to ",
              "simulate it as probmed 0.8.0 and earlier did.")
    }
    return("exact")
  }
  if (!is.character(evaluator) || length(evaluator) != 1L || !evaluator %in% c("exact", "simulate")) {
    stop("`evaluator` must be \"exact\" or \"simulate\".", call. = FALSE)
  }
  if (evaluator == "simulate" && !simulates) {
    stop("evaluator = \"simulate\" does not apply: method = \"mbco\" and models with several mediators compute P_med ",
         "from a formula, so this call never simulates P_med. Leave `evaluator` out.", call. = FALSE)
  }
  evaluator
}

#' Exact P_med of one set of coefficients
#'
#' The value that [.pmed_core_simple()] estimates by simulation (#190), and the natural indirect effect
#' (NIE) where it comes from the same calculation. Spec: `tasks/SPEC-190-exact-pmed-2026-12-26.md`.
#'
#' * Gaussian models: `.pmed_gaussian()`.
#' * Binary mediator, Gaussian outcome: the difference of the two outcomes is `N(b * k, 2 * sigma_y^2)` for
#'   a mediator difference `k` of -1, 0 or 1, so P_med is
#'   `1/2 + (pnorm(b / (sqrt(2) * sigma_y)) - 1/2) * mean(q1 - q0)`, with `q1` and `q0` each row's P(M = 1).
#' * Binary outcome: `(1 + NIE) / 2`.
#'
#' @param a,b,c_prime Path coefficients; `b` is the mediator slope at the held treatment level.
#' @param x_ref,x_value Treatment levels.
#' @param sigma_m Residual SD of a Gaussian mediator.
#' @param family_y,family_m Families; `NULL` is Gaussian.
#' @param i_y,i_m Intercepts, used where there are no rows.
#' @param lp_m0,lp_y0 Each row's linear predictors without the treatment and mediator terms, or `NULL`.
#' @param sigma_y Residual SD of a Gaussian outcome.
#' @return `c(pmed = , nie = )`, `NA` where a value is not finite. For Gaussian models `nie` is `NA`:
#'   `.attach_nie()` scales it from the indirect effect.
#' @keywords internal
.pmed_exact <- function(a, b, c_prime, x_ref, x_value, sigma_y = 1, sigma_m = 1, family_y = NULL, family_m = NULL,
                        i_y = 0, i_m = 0, lp_m0 = NULL, lp_y0 = NULL) {
  gaussian_m <- .is_gaussian(family_m)
  if (.is_gaussian(family_y)) {
    if (gaussian_m) {
      return(c(pmed = .pmed_gaussian(a, b, sigma_m, sigma_y, .contrast(x_ref, x_value)), nie = NA_real_))
    }
    x_ref <- x_ref + 0
    x_value <- x_value + 0
    if (!is.null(lp_m0)) i_m <- lp_m0
    link <- .nie_link(family_m)
    b <- unname(b)
    moved <- unname(.nie_inverse(i_m + a * x_value, link) - .nie_inverse(i_m + a * x_ref, link))
    up <- if (is.null(sigma_y) || is.na(sigma_y)) {
      NA_real_
    } else if (b %in% 0) 0.5 else stats::pnorm(b / (sqrt(2) * sigma_y))
    return(c(pmed = .pmed_in_range(0.5 + (up - 0.5) * mean(moved)), nie = .nie_finite(mean(moved * b))))
  }
  nie <- .nie_binary(a, b, c_prime, x_ref, x_value, sigma_m, family_y, family_m,
                     i_y = i_y, i_m = i_m, lp_m0 = lp_m0, lp_y0 = lp_y0)
  c(pmed = .pmed_in_range((1 + nie) / 2), nie = nie)
}

#' @rdname dot-pmed_exact
#' @param theta Mediator slope of the outcome at the held treatment level.
#' @param delta Treatment contrast.
#' @keywords internal
.pmed_gaussian <- function(a, theta, sigma_m, sigma_y, delta) {
  v <- as.double(c(a, theta, sigma_m, sigma_y, delta))
  if (length(v) != 5L || anyNA(v)) return(NA_real_)
  a <- v[1]
  theta <- v[2]
  delta <- v[5]
  if (a == 0 || theta == 0 || delta == 0) return(0.5)
  # Scaled first, so that the squares do not overflow.
  scale <- max(abs(theta) * v[3], v[4])
  if (scale == 0) return(if (sign(a) * sign(theta) * sign(delta) > 0) 1 else 0)
  .pmed_in_range(stats::pnorm(a * (theta / scale) * delta / sqrt(2 * ((theta * v[3] / scale)^2 + (v[4] / scale)^2))))
}

#' @rdname dot-pmed_exact
#' @param p A computed probability. The numerical integration can leave `[0, 1]` by a rounding error.
#' @keywords internal
.pmed_in_range <- function(p) {
  if (!is.finite(p) || p < -1e-8 || p > 1 + 1e-8) return(NA_real_)
  min(max(p, 0), 1)
}
