# Sensitivity analysis for the tie-adjusted probability of mediated shift.
# Spec: docs/specs/SPEC-pmed-probability-sensitivity-2026-12-11.md (revision 4).
# T1: result class, argument validation, eligibility and parameter extraction.
# The Method 1 / Method 2 math, the result assembly and plots come in later tasks.

#' Result class for probability-of-mediated-shift sensitivity
#'
#' @description
#' S7 class returned by `pmed_probability_sensitivity()`. It holds the scenario
#' grid, the reference value, the stored threshold and contrast, closed-form
#' crossings, attainable and evaluated ranges, and diagnostics. Results are
#' scenario analyses, not identified estimates.
#'
#' @param scenarios Data frame of evaluated scenarios (`rho` or `rho_m`, `rho_y`;
#'   `p_med`; `degenerate`).
#' @param reference List: `closed_form` (value at independence) and
#'   `fit_estimate` (informational).
#' @param threshold Numeric: probability level used for crossings and plots.
#' @param contrast List: `Delta` (treatment contrast) and `mu` (`a * b * Delta`).
#' @param crossings Data frame of verified roots (`rho` or `rho_m`/`rho_y`,
#'   `in_grid`, `crosses`).
#' @param range_attainable,range_evaluated Lists with `lower`, `upper` and
#'   endpoint-inclusion flags.
#' @param diagnostics List: method-specific notes and flags.
#' @param method Character: `"residual_correlation"` or `"gaussian_cross_world"`.
#' @param held_arm Integer: `1L` holds treatment at `x_value`, `0L` at `x_ref`.
#' @param outcome_order Character: `"higher"` or `"lower"` is favorable.
#' @param call Call object: original call.
#'
#' @keywords internal
PmedProbabilitySensitivity <- S7::new_class(
  "PmedProbabilitySensitivity",
  package = "probmed",
  properties = list(
    scenarios = S7::new_property(S7::class_data.frame, default = quote(data.frame())),
    reference = S7::new_property(S7::class_list, default = list()),
    threshold = S7::new_property(S7::class_numeric, default = 0.5),
    contrast = S7::new_property(S7::class_list, default = list()),
    crossings = S7::new_property(S7::class_data.frame, default = quote(data.frame())),
    range_attainable = S7::new_property(S7::class_list, default = list()),
    range_evaluated = S7::new_property(S7::class_list, default = list()),
    diagnostics = S7::new_property(S7::class_list, default = list()),
    method = S7::class_character,
    held_arm = S7::class_integer,
    outcome_order = S7::class_character,
    call = S7::new_property(S7::class_any, default = NULL)
  ),
  validator = function(self) {
    errors <- character(0)
    if (length(self@method) != 1L ||
        !self@method %in% c("residual_correlation", "gaussian_cross_world")) {
      errors <- c(errors, "method must be 'residual_correlation' or 'gaussian_cross_world'")
    }
    if (length(self@held_arm) != 1L || !self@held_arm %in% c(0L, 1L)) {
      errors <- c(errors, "held_arm must be 0L or 1L")
    }
    if (length(self@outcome_order) != 1L ||
        !self@outcome_order %in% c("higher", "lower")) {
      errors <- c(errors, "outcome_order must be 'higher' or 'lower'")
    }
    if (length(self@threshold) != 1L || !is.finite(self@threshold) ||
        self@threshold <= 0 || self@threshold >= 1) {
      errors <- c(errors, "threshold must be a single number in (0, 1)")
    }
    if (length(errors)) errors else NULL
  }
)

.pps_methods <- c("residual_correlation", "gaussian_cross_world")
.pps_orders <- c("higher", "lower")

#' Resolve a choice argument whose default is the full choice vector
#' @keywords internal
.pps_choice <- function(x, choices, name) {
  if (identical(x, choices)) return(choices[1L])
  if (!is.character(x) || length(x) != 1L || !x %in% choices) {
    stop("`", name, "` must be one of ",
         paste0("\"", choices, "\"", collapse = ", "), ".", call. = FALSE)
  }
  x
}

#' Default Method 2 scenario grid: 21 x 21 points on [-1, 1]^2
#' @keywords internal
.pps_default_scenarios <- function() {
  g <- seq(-1, 1, length.out = 21L)
  expand.grid(rho_m = g, rho_y = g)
}

#' Validate the user-facing controls of `pmed_probability_sensitivity()`
#'
#' `rho` and `scenarios` are `NULL` when not supplied. `rho` belongs to
#' Method 1 and `scenarios` to Method 2; the other method's argument is an error.
#' @keywords internal
.pps_validate_args <- function(method, held_arm = 1L, outcome_order = "higher",
                               rho = NULL, scenarios = NULL, threshold = 0.5) {
  method <- .pps_choice(method, .pps_methods, "method")
  outcome_order <- .pps_choice(outcome_order, .pps_orders, "outcome_order")
  if (!is.numeric(held_arm) || length(held_arm) != 1L ||
      !isTRUE(held_arm %in% c(0, 1))) {
    stop("`held_arm` must be 0L or 1L.", call. = FALSE)
  }
  if (!is.numeric(threshold) || length(threshold) != 1L ||
      !is.finite(threshold) || threshold <= 0 || threshold >= 1) {
    stop("`threshold` must be a single number strictly between 0 and 1.",
         call. = FALSE)
  }
  if (method == "residual_correlation") {
    if (!is.null(scenarios)) {
      stop("`scenarios` is for method = \"gaussian_cross_world\"; ",
           "use `rho` with method = \"residual_correlation\".", call. = FALSE)
    }
    if (is.null(rho)) rho <- seq(-0.6, 0.6, by = 0.01)
    if (!is.numeric(rho) || length(rho) < 1L || anyNA(rho) ||
        any(!is.finite(rho)) || any(abs(rho) >= 1)) {
      stop("`rho` must be a non-empty numeric vector of finite values ",
           "strictly inside (-1, 1).", call. = FALSE)
    }
  } else {
    if (!is.null(rho)) {
      stop("`rho` is for method = \"residual_correlation\"; ",
           "use `scenarios` with method = \"gaussian_cross_world\".", call. = FALSE)
    }
    if (is.null(scenarios)) {
      scenarios <- .pps_default_scenarios()
    } else {
      if (!is.data.frame(scenarios)) {
        stop("`scenarios` must be a data frame with columns `rho_m` and `rho_y`.",
             call. = FALSE)
      }
      miss <- setdiff(c("rho_m", "rho_y"), names(scenarios))
      if (length(miss)) {
        stop("`scenarios` is missing column(s): ",
             paste0("`", miss, "`", collapse = ", "), ".", call. = FALSE)
      }
      scenarios <- scenarios[c("rho_m", "rho_y")]
      ok <- nrow(scenarios) >= 1L &&
        is.numeric(scenarios$rho_m) && is.numeric(scenarios$rho_y) &&
        all(is.finite(scenarios$rho_m)) && all(is.finite(scenarios$rho_y)) &&
        all(abs(scenarios$rho_m) <= 1) && all(abs(scenarios$rho_y) <= 1)
      if (!ok) {
        stop("`scenarios` needs at least one row of finite numeric `rho_m` and ",
             "`rho_y` values in [-1, 1].", call. = FALSE)
      }
    }
  }
  list(method = method, held_arm = as.integer(held_arm),
       outcome_order = outcome_order, threshold = threshold,
       rho = rho, scenarios = scenarios)
}

#' Is a family absent, empty or Gaussian with identity link?
#' @keywords internal
.pps_gaussian_identity <- function(family) {
  if (is.null(family) || length(family) == 0L) return(TRUE)
  identical(family$family, "gaussian") && identical(family$link, "identity")
}

#' Eligibility checks (spec "Eligibility"); errors before any computation
#' @keywords internal
.pps_check_eligible <- function(extract) {
  pkg <- extract@source_package
  if (!is.character(pkg) || length(pkg) != 1L || !startsWith(pkg, "stats")) {
    stop("pmed_probability_sensitivity() supports lm/glm extracts only ",
         "(source_package \"stats\", \"stats::lm\" or \"stats::glm\"); got \"", pkg, "\".", call. = FALSE)
  }
  if (!.pps_gaussian_identity(extract@family_m) ||
      !.pps_gaussian_identity(extract@family_y)) {
    stop("pmed_probability_sensitivity() needs a Gaussian (identity-link) ",
         "mediator and outcome; binary and other families are not supported in V1.",
         call. = FALSE)
  }
  .check_supported_extract(extract, method = "plugin")
  if (!is.null(attr(extract@data, "medfit_weights"))) {
    stop("pmed_probability_sensitivity() supports unweighted fits only; the ",
         "extract carries case weights.", call. = FALSE)
  }
  mp <- setdiff(extract@mediator_predictors, "(Intercept)")
  op <- setdiff(extract@outcome_predictors, "(Intercept)")
  lost <- setdiff(mp, op)
  if (length(lost) || !extract@treatment %in% op) {
    stop("The outcome equation must contain the treatment, the mediator and ",
         "every covariate of the mediator equation. Missing covariate(s): ",
         paste0("`", unique(c(lost, setdiff(extract@treatment, op))), "`",
                collapse = ", "), ".", call. = FALSE)
  }
  scalar_pos <- function(x) {
    is.numeric(x) && length(x) == 1L && is.finite(x) && x > 0
  }
  if (!scalar_pos(extract@sigma_m)) {
    stop("sigma_m (mediator residual SD) must be positive and finite.",
         call. = FALSE)
  }
  if (!scalar_pos(extract@sigma_y)) {
    stop("sigma_y (outcome residual SD) must be positive and finite.",
         call. = FALSE)
  }
  invisible(TRUE)
}

#' Fitted parameters and contrast for the sensitivity analysis
#'
#' `fit` is a `PmedResult` (uses its own `x_ref`, `x_value`) or a
#' `medfit::MediationData` (uses `x_ref`, `x_value`, default 0 and 1 as in
#' `pmed()`). Returns `a`, `b`, `sM` (mediator residual SD), `s` (outcome
#' residual SD), the contrast `Delta` and `mu = a * b * Delta`.
#' @keywords internal
.pps_prepare <- function(fit, x_ref = 0, x_value = 1) {
  if (S7::S7_inherits(fit, PmedResult)) {
    extract <- fit@source_extract
    x_ref <- fit@x_ref
    x_value <- fit@x_value
  } else if (S7::S7_inherits(fit, medfit::MediationData)) {
    extract <- fit
  } else if (S7::S7_inherits(fit, medfit::InteractionMediationData)) {
    stop("Treatment-by-mediator interactions are not supported in V1: ",
         "pmed_probability_sensitivity() needs an additive model.", call. = FALSE)
  } else {
    stop("`fit` must be a probmed `PmedResult` or a `medfit::MediationData`.",
         call. = FALSE)
  }
  scalar_num <- function(x) is.numeric(x) && length(x) == 1L && is.finite(x)
  if (!scalar_num(x_ref)) stop("`x_ref` must be a single finite number.", call. = FALSE)
  if (!scalar_num(x_value)) stop("`x_value` must be a single finite number.", call. = FALSE)
  if (x_ref == x_value) {
    stop("`x_ref` and `x_value` must differ.", call. = FALSE)
  }
  .pps_check_eligible(extract)
  a <- extract@a_path
  b <- extract@b_path
  Delta <- x_value - x_ref
  list(a = a, b = b, sM = extract@sigma_m, s = extract@sigma_y,
       x_ref = x_ref, x_value = x_value, Delta = Delta,
       mu = a * b * Delta, extract = extract)
}

#' Treatment value held fixed under `held_arm`
#' @keywords internal
.pps_held_value <- function(prepared, held_arm) {
  if (identical(as.integer(held_arm), 1L)) prepared$x_value else prepared$x_ref
}

# ==============================================================================
# Method 1: residual_correlation (manuscript eq. `rho-sens`)
# ==============================================================================
# P(rho) = Phi( a Delta b_s(rho) / sqrt(2 (b_s(rho)^2 sM^2 + tau(rho)^2)) ) with
# tau = s / sqrt(1 - rho^2), b_s = b - rho tau / sM, evaluated under A5
# (independent draws). With u = rho / sqrt(1 - rho^2) and beta = b sM:
#   z(u) = a Delta (beta - u s) / (sM sqrt(2 Q(u))),
#   Q(u) = beta^2 + s^2 - 2 beta s u + 2 s^2 u^2.

#' Validate the fitted parameters used by the Method 1 / 2 formulas
#' @keywords internal
.pps_check_params <- function(a, b, sM, s, Delta) {
  fin <- function(x) is.numeric(x) && length(x) == 1L && is.finite(x)
  if (!fin(a) || !fin(b)) stop("`a` and `b` must be single finite numbers.", call. = FALSE)
  if (!fin(Delta)) stop("`Delta` must be a single finite number.", call. = FALSE)
  if (!fin(sM) || sM <= 0) stop("`sM` must be a single positive finite number.", call. = FALSE)
  if (!fin(s) || s <= 0) stop("`s` must be a single positive finite number.", call. = FALSE)
  invisible(TRUE)
}

#' Method 1 z-score on the `u = rho / sqrt(1 - rho^2)` scale
#' @keywords internal
.pps_m1_zu <- function(u, a, b, sM, s, Delta) {
  beta <- b * sM
  Q <- beta^2 + s^2 - 2 * beta * s * u + 2 * s^2 * u^2
  a * Delta * (beta - u * s) / (sM * sqrt(2 * Q))
}

#' Method 1 z-score as a function of `rho` in (-1, 1)
#' @keywords internal
.pps_m1_z <- function(rho, a, b, sM, s, Delta) {
  .pps_check_params(a, b, sM, s, Delta)
  if (!is.numeric(rho) || anyNA(rho) || any(!is.finite(rho)) || any(abs(rho) >= 1)) {
    stop("`rho` must be finite and strictly inside (-1, 1).", call. = FALSE)
  }
  .pps_m1_zu(rho / sqrt(1 - rho^2), a, b, sM, s, Delta)
}

#' Method 1 probability `P(rho)` (`lower = TRUE` returns `1 - P`)
#' @keywords internal
.pps_m1_p <- function(rho, a, b, sM, s, Delta, lower = FALSE) {
  z <- .pps_m1_z(rho, a, b, sM, s, Delta)
  if (lower) stats::pnorm(-z) else stats::pnorm(z)
}

#' Independence reference `P0` (higher order)
#' @keywords internal
.pps_m1_p0 <- function(a, b, sM, s, Delta) {
  .pps_check_params(a, b, sM, s, Delta)
  stats::pnorm(a * b * Delta / sqrt(2 * (b^2 * sM^2 + s^2)))
}

#' Roots of `P(rho) = t` (data frame with `rho`, `crosses`)
#'
#' Level 0.5 (`z_t` exactly 0) uses only the closed-form `rho*`. Other levels
#' solve the squared equation, a quadratic in `u`, with the sign filter, the
#' linear fallback for `A = 0`, a discriminant tolerance, and verification of
#' every candidate on the z scale. `lower = TRUE` targets `1 - P = t`, using
#' `z_t = -qnorm(t)` (never `1 - t`). `crosses` is `FALSE` for tangent roots.
#' @keywords internal
.pps_m1_roots <- function(t, a, b, sM, s, Delta, lower = FALSE) {
  .pps_check_params(a, b, sM, s, Delta)
  if (!is.numeric(t) || length(t) != 1L || !is.finite(t) || t <= 0 || t >= 1) {
    stop("`t` must be a single number strictly between 0 and 1.", call. = FALSE)
  }
  empty <- data.frame(rho = numeric(0), crosses = logical(0))
  zt <- if (lower) -stats::qnorm(t) else stats::qnorm(t)
  c1 <- a * Delta
  if (c1 == 0) return(empty)
  beta <- b * sM
  if (zt == 0) {
    return(data.frame(rho = beta / sqrt(beta^2 + s^2), crosses = TRUE))
  }
  A <- c1^2 * s^2 - 4 * zt^2 * sM^2 * s^2
  B <- -2 * c1^2 * beta * s + 4 * zt^2 * sM^2 * beta * s
  C <- c1^2 * beta^2 - 2 * zt^2 * sM^2 * (beta^2 + s^2)
  S <- max(abs(c(A, B, C)))
  u <- if (abs(A) <= 1e-12 * S) {
    if (abs(B) <= 1e-12 * S) numeric(0) else -C / B
  } else {
    d <- B^2 - 4 * A * C
    if (d < -1e-12 * S^2) {
      numeric(0)
    } else {
      sq <- sqrt(max(d, 0))
      c((-B + sq) / (2 * A), (-B - sq) / (2 * A))
    }
  }
  u <- u[is.finite(u)]
  u <- u[sign(c1 * (beta - u * s)) == sign(zt)]
  if (!length(u)) return(empty)
  rho <- u / sqrt(1 + u^2)
  keep <- abs(rho) < 1 &
    abs(.pps_m1_zu(u, a, b, sM, s, Delta) - zt) <= 1e-9 * max(1, abs(zt))
  u <- u[keep]
  rho <- rho[keep]
  if (!length(u)) return(empty)
  o <- order(rho)
  u <- u[o]
  rho <- rho[o]
  first <- !duplicated(round(rho, 10))
  u <- u[first]
  rho <- rho[first]
  delta <- 1e-6 * (1 + abs(u))
  g_lo <- .pps_m1_zu(u - delta, a, b, sM, s, Delta) - zt
  g_hi <- .pps_m1_zu(u + delta, a, b, sM, s, Delta) - zt
  data.frame(rho = rho, crosses = g_lo * g_hi < 0)
}

#' Attainable range of Method 1 on the probability scale
#'
#' `z(u)` has one attained extremum `E` (at `u = -s / beta`) and two
#' non-attained limits `+/- |a Delta| / (2 sM)` as `|u| -> Inf`; for
#' `beta = 0` both ends are open limits. `a Delta = 0` is flat at 0.5.
#' Returns `lower`, `upper` and endpoint-inclusion flags; `lower = TRUE` maps
#' the range through `1 - P` and swaps the flags.
#' @keywords internal
.pps_m1_range <- function(a, b, sM, s, Delta, lower = FALSE) {
  .pps_check_params(a, b, sM, s, Delta)
  c1 <- a * Delta
  if (c1 == 0) {
    return(list(lower = 0.5, upper = 0.5, lower_closed = TRUE, upper_closed = TRUE))
  }
  beta <- b * sM
  lim <- abs(c1) / (2 * sM)
  if (beta == 0) {
    z_lo <- -lim; z_hi <- lim; lo_closed <- FALSE; hi_closed <- FALSE
  } else {
    E <- sign(c1 * beta) * abs(c1) * sqrt((beta^2 + s^2) / (beta^2 + 2 * s^2)) /
      (sqrt(2) * sM)
    L <- -sign(E) * lim
    if (E > 0) {
      z_lo <- L; z_hi <- E; lo_closed <- FALSE; hi_closed <- TRUE
    } else {
      z_lo <- E; z_hi <- L; lo_closed <- TRUE; hi_closed <- FALSE
    }
  }
  if (lower) {
    list(lower = stats::pnorm(-z_hi), upper = stats::pnorm(-z_lo),
         lower_closed = hi_closed, upper_closed = lo_closed)
  } else {
    list(lower = stats::pnorm(z_lo), upper = stats::pnorm(z_hi),
         lower_closed = lo_closed, upper_closed = hi_closed)
  }
}

# ==============================================================================
# Method 2: gaussian_cross_world (manuscript eq. `a5-var`)
# ==============================================================================
# Fitted marginals fixed; corr(e_M, e_M') = rho_m, corr(e_Y, e_Y') = rho_y; all
# other error pairs independent.
#   v = 2 b^2 sM^2 (1 - rho_m) + 2 s^2 (1 - rho_y),  P = Phi(mu / sqrt(v)),
# with mu = a b Delta. At v = 0, D = mu exactly and P = 1 / 0 / 0.5 by sign(mu).

#' Validate and recycle a pair of Method 2 correlation vectors
#' @keywords internal
.pps_m2_check_rho <- function(rho_m, rho_y) {
  chk <- function(x, nm) {
    if (!is.numeric(x) || length(x) < 1L || anyNA(x) || any(!is.finite(x)) ||
        any(abs(x) > 1)) {
      stop("`", nm, "` must be numeric, finite and inside [-1, 1] (rho).", call. = FALSE)
    }
  }
  chk(rho_m, "rho_m")
  chk(rho_y, "rho_y")
  n <- max(length(rho_m), length(rho_y))
  if (!length(rho_m) %in% c(1L, n) || !length(rho_y) %in% c(1L, n)) {
    stop("`rho_m` and `rho_y` must have the same length (or length 1).", call. = FALSE)
  }
  list(rho_m = rep_len(rho_m, n), rho_y = rep_len(rho_y, n))
}

#' Variance of the mediated shift under Method 2
#' @keywords internal
.pps_m2_v <- function(rho_m, rho_y, b, sM, s) {
  2 * b^2 * sM^2 * (1 - rho_m) + 2 * s^2 * (1 - rho_y)
}

#' Where is the Method 2 variance exactly zero?
#' @keywords internal
.pps_m2_degenerate <- function(rho_m, rho_y, b, sM, s) {
  r <- .pps_m2_check_rho(rho_m, rho_y)
  .pps_m2_v(r$rho_m, r$rho_y, b, sM, s) == 0
}

#' Method 2 probability over paired `(rho_m, rho_y)` (`lower = TRUE`: `1 - P`)
#' @keywords internal
.pps_m2_p <- function(rho_m, rho_y, a, b, sM, s, Delta, lower = FALSE) {
  .pps_check_params(a, b, sM, s, Delta)
  r <- .pps_m2_check_rho(rho_m, rho_y)
  mu <- a * b * Delta
  v <- .pps_m2_v(r$rho_m, r$rho_y, b, sM, s)
  z <- numeric(length(v))
  pos <- v > 0
  z[pos] <- mu / sqrt(v[pos])
  p <- if (lower) stats::pnorm(-z) else stats::pnorm(z)
  deg <- !pos
  if (any(deg)) {
    hi <- if (mu > 0) 1 else if (mu < 0) 0 else 0.5
    p[deg] <- if (lower) 1 - hi else hi
  }
  p
}

#' Attainable range of Method 2 on the probability scale
#'
#' `mu > 0`: `[Phi(mu / (2 sqrt(b^2 sM^2 + s^2))), 1]`; `mu < 0` the mirror
#' image; `mu = 0` flat at 0.5. Both ends are attained (the upper end at the
#' degenerate corner under the tie rule), so both flags are `TRUE`.
#' `lower = TRUE` maps through `1 - P`.
#' @keywords internal
.pps_m2_range <- function(a, b, sM, s, Delta, lower = FALSE) {
  .pps_check_params(a, b, sM, s, Delta)
  mu <- a * b * Delta
  edge <- stats::pnorm(mu / (2 * sqrt(b^2 * sM^2 + s^2)))
  lo_hi <- if (mu > 0) c(edge, 1) else if (mu < 0) c(0, edge) else c(0.5, 0.5)
  if (lower) lo_hi <- 1 - rev(lo_hi)
  list(lower = lo_hi[1], upper = lo_hi[2], lower_closed = TRUE, upper_closed = TRUE)
}

#' Level-`t` curve of Method 2: `rho_y` as a function of `rho_m`
#'
#' Requires `mu != 0` and `sign(mu) = sign(z_t)` with `z_t = qnorm(t)`
#' (`-qnorm(t)` for `lower`; never `1 - t`); then `v = (mu / z_t)^2` is solved
#' for `rho_y` along each `rho_m`. The sign condition comes first because
#' `v = (mu / z_t)^2` alone also solves level `1 - t`. Solutions outside
#' `[-1, 1]` are `NA` (never clipped) and each reported point is verified on the
#' z scale. Returns `list(status, curve)` with `status` one of `"curve"`,
#' `"empty"` (no level set) or `"whole_domain"` (`mu = 0` at level 0.5).
#' @keywords internal
.pps_m2_curve <- function(t, rho_m, a, b, sM, s, Delta, lower = FALSE) {
  .pps_check_params(a, b, sM, s, Delta)
  if (!is.numeric(t) || length(t) != 1L || !is.finite(t) || t <= 0 || t >= 1) {
    stop("`t` must be a single number strictly between 0 and 1.", call. = FALSE)
  }
  r <- .pps_m2_check_rho(rho_m, 0)
  zt <- if (lower) -stats::qnorm(t) else stats::qnorm(t)
  mu <- a * b * Delta
  curve <- data.frame(rho_m = r$rho_m, rho_y = rep(NA_real_, length(r$rho_m)))
  if (mu == 0) {
    return(list(status = if (zt == 0) "whole_domain" else "empty", curve = curve))
  }
  if (sign(mu) != sign(zt)) return(list(status = "empty", curve = curve))
  v_star <- (mu / zt)^2
  ry <- 1 - (v_star - 2 * b^2 * sM^2 * (1 - r$rho_m)) / (2 * s^2)
  inside <- ry >= -1 & ry <= 1
  v <- .pps_m2_v(r$rho_m, ry, b, sM, s)
  ok <- inside & v > 0
  ok[ok] <- abs(mu / sqrt(v[ok]) - zt) <= 1e-9 * max(1, abs(zt))
  curve$rho_y[ok] <- ry[ok]
  list(status = "curve", curve = curve)
}
