# Sensitivity analysis for the tie-adjusted probability of mediated shift.
# Spec: SPEC-pmed-probability-sensitivity-2026-12-11.md (revision 4), kept in the research repository.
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
#'   `in_grid`, `crosses`). `in_grid` means the root lies inside the evaluated
#'   `rho` range (Method 1) or inside the range of the supplied `rho_y`
#'   values (Method 2). Method 2 roots are solved at the supplied `rho_m`
#'   values only.
#' @param range_attainable,range_evaluated Lists with `lower`, `upper` and
#'   endpoint-inclusion flags.
#' @param range_class_a For `gaussian_cross_world`, a list with `lower`, `upper`,
#'   `lower_closed`, `upper_closed`, `class = "A"` and `log_width` (natural
#'   logarithm of the interval width). Empty for
#'   `residual_correlation`. An open endpoint cannot be attained.
#' @param diagnostics Method-specific notes and flags. For Gaussian scenarios,
#'   `shift_underflow` flags a nonzero shift stored as zero and
#'   `gaussian_log_width` gives the log width of the Gaussian range
#'   (`-Inf` for a single point).
#' @param method Character: `"residual_correlation"` or `"gaussian_cross_world"`.
#' @param held_arm Integer: `1L` holds treatment at `x_value`, `0L` at `x_ref`.
#' @param outcome_order Character: `"higher"` or `"lower"` is favorable.
#' @param call Call object: original call.
#'
#' @export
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
    call = S7::new_property(S7::class_any, default = NULL),
    range_class_a = S7::new_property(S7::class_list, default = list())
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
    errors <- c(errors, .pps_validate_slots(self))
    if (length(errors)) errors else NULL
  }
)

#' Structural checks of the stored results (used by the S7 validator)
#' @keywords internal
.pps_validate_slots <- function(self) {
  m1 <- identical(self@method, "residual_correlation")
  need_sc <- if (m1) c("rho", "p_med") else c("rho_m", "rho_y", "p_med")
  need_cr <- c(if (m1) "rho" else c("rho_m", "rho_y"), "in_grid", "crosses")
  rng <- c("lower", "upper", "lower_closed", "upper_closed")
  errors <- character(0)
  if (!all(need_sc %in% names(self@scenarios)) || nrow(self@scenarios) < 1L) {
    errors <- c(errors, paste0("scenarios must have at least one row and columns ",
                               paste(need_sc, collapse = ", ")))
  }
  if (!all(need_cr %in% names(self@crossings))) {
    errors <- c(errors, paste0("crossings must have columns ",
                               paste(need_cr, collapse = ", ")))
  }
  if (!is.numeric(self@reference$closed_form) ||
        length(self@reference$closed_form) != 1L) {
    errors <- c(errors, "reference$closed_form must be a single number")
  }
  if (!all(c("Delta", "mu", "held_value") %in% names(self@contrast))) {
    errors <- c(errors, "contrast must contain Delta, mu and held_value")
  }
  if (!all(rng %in% names(self@range_attainable)) ||
        !all(rng %in% names(self@range_evaluated))) {
    errors <- c(errors, paste0("range_attainable and range_evaluated must contain ",
                               paste(rng, collapse = ", ")))
  }
  flag_ok <- function(r) {
    all(vapply(c("lower_closed", "upper_closed"), function(k) {
      is.logical(r[[k]]) && is.null(dim(r[[k]])) && length(r[[k]]) == 1L && !is.na(r[[k]])
    }, logical(1)))
  }
  if (all(rng %in% names(self@range_attainable)) &&
        all(rng %in% names(self@range_evaluated)) &&
        !(flag_ok(self@range_attainable) && flag_ok(self@range_evaluated))) {
    errors <- c(errors, paste0("lower_closed and upper_closed in range_attainable ",
                               "and range_evaluated must be TRUE or FALSE"))
  }
  a <- self@range_class_a
  g <- self@range_attainable
  probability <- function(x) {
    is.numeric(x) && length(x) == 1L && is.null(dim(x)) && is.finite(x) && x >= 0 && x <= 1
  }
  if (m1 && length(a)) {
    errors <- c(errors, "range_class_a must be empty for residual_correlation")
  } else if (!m1 && (!identical(a[["class"]], "A") || !flag_ok(a) ||
                       !probability(a[["lower"]]) || !probability(a[["upper"]]) ||
                       !probability(g[["lower"]]) || !probability(g[["upper"]]) ||
                       g$lower > g$upper || !.pps_contains_gaussian(a, g, self))) {
    errors <- c(errors, "range_class_a must be a valid class A interval containing the Gaussian range")
  }
  if (!all(c("a", "b", "sM", "s") %in% names(self@diagnostics$params))) {
    errors <- c(errors, "diagnostics$params must contain a, b, sM and s")
  }
  errors
}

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

#' Default Method 2 scenario grid: 21 x 21 points on `[-1, 1]^2`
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
    if (!is.numeric(rho) || !is.null(dim(rho)) || length(rho) < 1L || anyNA(rho) ||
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
        is.null(dim(scenarios$rho_m)) && is.null(dim(scenarios$rho_y)) &&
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

#' Does the extract reproduce an unweighted OLS fit of its stored data?
#'
#' medfit's `lm` extractor does not record case weights, so they are detected
#' by refitting both equations without weights on `extract@data` and comparing
#' `a`, `b` and both residual SDs. With `strict = TRUE` (the interaction path)
#' every coefficient, the covariance block of each equation and a zero
#' cross-equation block must match too. This is a consistency check of the
#' numbers `pmed()` uses, not a record of how the model was fitted. Returns
#' `TRUE` (reproduced), `FALSE` (does not, or the refit itself picked up weights
#' or an offset from a column named `(weights)` or `(offset)`) or `NA` (cannot
#' be checked: no stored data, variables that are not columns of it, or
#' predictor names that are not formula terms).
#' @param extract A `medfit::MediationData`.
#' @param strict Compare every coefficient and the covariance matrix as well.
#' @keywords internal
.pps_unweighted_check <- function(extract, strict = FALSE) {
  dat <- extract@data
  if (!is.data.frame(dat)) return(NA)
  mp <- setdiff(extract@mediator_predictors, "(Intercept)")
  op <- setdiff(extract@outcome_predictors, "(Intercept)")
  ## predictors may be term labels such as `I(C^2)`; check the variables they use
  vars <- try(all.vars(stats::reformulate(c(mp, op), response = extract@outcome)),
              silent = TRUE)
  if (inherits(vars, "try-error")) return(NA)
  if (!all(unique(c(extract@mediator, vars)) %in% names(dat))) return(NA)
  fm <- try(stats::lm(stats::reformulate(mp, response = extract@mediator),
                      data = dat), silent = TRUE)
  fy <- try(stats::lm(stats::reformulate(op, response = extract@outcome),
                      data = dat), silent = TRUE)
  if (inherits(fm, "try-error") || inherits(fy, "try-error")) return(NA)
  # A formula term named `(weights)` or `(offset)` makes lm() reuse it as case
  # weights or an offset, so the refit would reproduce a weighted fit.
  if (!is.null(fm$weights) || !is.null(fy$weights) ||
      !is.null(fm$offset) || !is.null(fy$offset)) {
    return(FALSE)
  }
  a <- unname(stats::coef(fm)[extract@treatment])
  b <- unname(stats::coef(fy)[extract@mediator])
  got <- c(a, b, stats::sigma(fm), stats::sigma(fy))
  want <- c(extract@a_path, extract@b_path, extract@sigma_m, extract@sigma_y)
  if (anyNA(got) || anyNA(want)) return(NA)
  if (!isTRUE(all(abs(got - want) <= 1e-6 * pmax(1, abs(want))))) return(FALSE)
  if (!isTRUE(strict)) return(TRUE)
  # Every coefficient and the covariance block of each equation must match too:
  # an offset on X*M, or weights in one treatment arm, can move the interaction
  # coefficient while a, b and both SDs are unchanged.
  same_eq <- function(fit, prefix) {
    cf <- stats::coef(fit)
    nm <- paste0(prefix, names(cf))
    if (anyNA(cf) || !all(nm %in% names(extract@estimates))) return(NA)
    if (!isTRUE(all(abs(cf - extract@estimates[nm]) <= 1e-6 * pmax(1, abs(cf))))) {
      return(FALSE)
    }
    V <- extract@vcov
    if (is.null(rownames(V)) || !all(nm %in% rownames(V))) return(NA)
    vf <- stats::vcov(fit)
    isTRUE(all(abs(vf - V[nm, nm, drop = FALSE]) <= 1e-6 * max(abs(vf))))
  }
  m_ok <- same_eq(fm, "m_")
  y_ok <- same_eq(fy, "y_")
  if (isFALSE(m_ok) || isFALSE(y_ok)) return(FALSE)
  if (is.na(m_ok) || is.na(y_ok)) return(NA)
  # Two separate least-squares fits have no cross-equation covariance.
  mn <- paste0("m_", names(stats::coef(fm)))
  yn <- paste0("y_", names(stats::coef(fy)))
  cross <- extract@vcov[mn, yn, drop = FALSE]
  isTRUE(all(abs(cross) <= 1e-6 * max(abs(stats::vcov(fm)), abs(stats::vcov(fy)))))
}

#' The V1 stop for a treatment-by-mediator interaction
#' @keywords internal
.pps_interaction_stop <- function() {
  stop("Treatment-by-mediator interactions are not supported in V1: ",
       "pmed_probability_sensitivity() needs an additive model.", call. = FALSE)
}

#' Eligibility checks (spec "Eligibility"); errors before any computation
#' @keywords internal
.pps_check_eligible <- function(extract) {
  # pmed() accepts X:M for Gaussian models; a marked extract (or a result built
  # from one) is not additive, so stop before any property is read.
  if (!is.null(attr(extract, "probmed_xm", exact = TRUE))) .pps_interaction_stop()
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
  if (isFALSE(.pps_unweighted_check(extract))) {
    stop("pmed_probability_sensitivity() supports unweighted fits only: the ",
         "extract does not reproduce an unweighted least-squares fit of its ",
         "stored data (case weights, a `subset`, or a modified model?).",
         call. = FALSE)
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
    .pps_interaction_stop()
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
       mu = a * b * Delta, extract = extract,
       unweighted_verified = .pps_unweighted_check(extract))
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
  big <- 1e50
  if (max(abs(c(a, b, Delta))) > big || max(sM, s) > big || min(sM, s) < 1 / big) {
    stop("Parameters beyond 1e50 in magnitude (or residual SDs below 1e-50) ",
         "overflow the closed forms; rescale the variables.", call. = FALSE)
  }
  invisible(TRUE)
}

#' Method 1 z-score on the `u = rho / sqrt(1 - rho^2)` scale
#' @keywords internal
.pps_m1_zu <- function(u, a, b, sM, s, Delta) {
  beta <- b * sM
  L <- max(abs(beta), s)
  bh <- beta / L
  w <- u * (s / L)
  Q <- bh^2 + (s / L)^2 - 2 * bh * w + 2 * w^2
  a * Delta * (bh - w) / (sM * sqrt(2 * Q))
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

#' Independence reference `P0` (`lower = TRUE` returns `1 - P0` without cancellation)
#' @keywords internal
.pps_m1_p0 <- function(a, b, sM, s, Delta, lower = FALSE) {
  .pps_check_params(a, b, sM, s, Delta)
  z <- a * b * Delta / sqrt(2 * (b^2 * sM^2 + s^2))
  if (lower) stats::pnorm(-z) else stats::pnorm(z)
}

#' Roots of `P(rho) = t` (data frame with `rho`, `crosses`)
#'
#' Level 0.5 (`z_t` exactly 0) uses only the closed-form `rho*`. Other levels
#' solve the squared equation, a quadratic in `u`, with the sign filter, the
#' linear fallback for `A = 0`, a discriminant tolerance, and verification of
#' every candidate on the z scale at the reported `rho`. Roots whose correlation
#' rounds to +/-1 are omitted. A tangent root (discriminant zero to rounding
#' error) is reported once with `crosses = FALSE`; two distinct roots, however
#' close, are both reported with `crosses = TRUE`. `lower = TRUE` targets
#' `1 - P = t`, using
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
    rs <- beta / sqrt(beta^2 + s^2)
    ## |rho*| rounds to 1 when s is tiny relative to |beta|: not representable
    if (abs(rs) >= 1) return(empty)
    return(data.frame(rho = rs, crosses = TRUE))
  }
  # Work in w = u * s / L with L = max(|beta|, s) so every coefficient is O(1)
  # whatever the ratio of s to |beta| (quadratic in w, from the squared equation).
  L <- max(abs(beta), s)
  bh <- beta / L
  sh <- s / L
  A <- c1^2 - 4 * zt^2 * sM^2
  B <- -2 * bh * (c1^2 - 2 * zt^2 * sM^2)
  C <- c1^2 * bh^2 - 2 * zt^2 * sM^2 * (bh^2 + sh^2)
  S <- max(abs(c(A, B, C)))
  tangent <- FALSE
  w <- if (abs(A) <= 1e-12 * max(c1^2, 4 * zt^2 * sM^2)) {
    if (abs(B) <= 1e-12 * S) numeric(0) else -C / B
  } else {
    d <- B^2 - 4 * A * C
    if (d < -1e-12 * S^2) {
      numeric(0)
    } else {
      ## a double root: the discriminant is zero to rounding error only
      tangent <- abs(d) <= 1e-13 * S^2
      sq <- sqrt(max(d, 0))
      q <- -0.5 * (B + (if (B < 0) -1 else 1) * sq)
      if (tangent) q / A else c(q / A, if (q != 0) C / q else q / A)
    }
  }
  w <- w[is.finite(w)]
  w <- w[sign(c1 * (bh - w)) == sign(zt)]
  if (!length(w)) return(empty)
  u <- w / sh
  rho <- w / sqrt(sh^2 + w^2)
  ## Verify the rho that is reported, not the pre-conversion u: a candidate stays
  ## if it reproduces the level to 1e-9 or if the level lies between its
  ## neighbouring representable correlations (|rho| near 1 loses digits).
  zr <- function(r) .pps_m1_zu(r / sqrt(1 - r^2), a, b, sM, s, Delta) - zt
  tol <- 1e-9 * max(1, abs(zt))
  keep <- abs(rho) < 1 & vapply(seq_along(rho), function(i) {
    r <- rho[i]
    if (!(abs(r) < 1)) return(FALSE)
    if (abs(zr(r)) <= tol) return(TRUE)
    st <- 2 * .Machine$double.eps
    lo <- max(r - st, -1 + .Machine$double.eps / 2)
    hi <- min(r + st, 1 - .Machine$double.eps / 2)
    zr(lo) * zr(hi) <= 0
  }, logical(1))
  u <- u[keep]
  rho <- rho[keep]
  if (!length(u)) return(empty)
  o <- order(rho)
  u <- u[o]
  rho <- rho[o]
  data.frame(rho = rho, crosses = rep(!tangent, length(rho)))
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
    z_lo <- -lim
    z_hi <- lim
    lo_closed <- FALSE
    hi_closed <- FALSE
  } else {
    E <- sign(c1 * beta) * abs(c1) * sqrt((beta^2 + s^2) / (beta^2 + 2 * s^2)) /
      (sqrt(2) * sM)
    L <- -sign(E) * lim
    if (E > 0) {
      z_lo <- L
      z_hi <- E
      lo_closed <- FALSE
      hi_closed <- TRUE
    } else {
      z_lo <- E
      z_hi <- L
      lo_closed <- TRUE
      hi_closed <- FALSE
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
  2 * (b * sM)^2 * (1 - rho_m) + 2 * s^2 * (1 - rho_y)
}

#' Where is the Method 2 variance exactly zero?
#' @keywords internal
.pps_m2_degenerate <- function(rho_m, rho_y, b, sM, s) {
  r <- .pps_m2_check_rho(rho_m, rho_y)
  r$rho_y == 1 & (r$rho_m == 1 | b == 0)
}

#' Method 2 probability over paired `(rho_m, rho_y)` (`lower = TRUE`: `1 - P`)
#' @keywords internal
.pps_m2_p <- function(rho_m, rho_y, a, b, sM, s, Delta, lower = FALSE) {
  .pps_check_params(a, b, sM, s, Delta)
  r <- .pps_m2_check_rho(rho_m, rho_y)
  direction <- .pps_direction(a, b, Delta, FALSE)
  if (direction == 0) return(rep(0.5, length(r$rho_m)))
  z <- numeric(length(r$rho_m))
  # At perfect outcome correlation, cancel b before squaring it.
  perfect <- r$rho_y == 1
  corner <- perfect & r$rho_m == 1
  z[corner] <- direction * Inf
  edge <- perfect & !corner
  z[edge] <- a * sign(b) * Delta / (sM * sqrt(2 * (1 - r$rho_m[edge])))
  v <- .pps_m2_v(r$rho_m[!perfect], r$rho_y[!perfect], b, sM, s)
  z[!perfect] <- a * b * Delta / sqrt(v)
  # At maximum variance use the reported endpoint exactly. Enforce the
  # bound after pnorm(), which can reverse adjacent floating-point inputs.
  p <- if (lower) stats::pnorm(-z) else stats::pnorm(z)
  bounds <- .pps_m2_range(a, b, sM, s, Delta, lower)
  endpoint <- if (.pps_direction(a, b, Delta, lower) < 0) bounds$upper else bounds$lower
  p[r$rho_m == -1 & r$rho_y == -1] <- endpoint
  pmin(pmax(p, bounds$lower), bounds$upper)
}

#' Attainable range of Method 2 on the probability scale
#'
#' `mu > 0`: `[Phi(mu / (2 sqrt(b^2 sM^2 + s^2))), 1]`; `mu < 0` the mirror
#' image; `mu = 0` flat at 0.5. Both ends are attained (the upper end at the
#' degenerate corner under the tie rule), so both flags are `TRUE`.
#' For `lower = TRUE`, evaluate the opposite normal tail directly.
#' @keywords internal
.pps_m2_range <- function(a, b, sM, s, Delta, lower = FALSE) {
  .pps_check_params(a, b, sM, s, Delta)
  direction <- .pps_direction(a, b, Delta, lower)
  edge <- stats::pnorm(direction * .pps_edge(a, b, sM, s, Delta))
  list(lower = if (direction < 0) 0 else edge, upper = if (direction > 0) 1 else edge,
       lower_closed = TRUE, upper_closed = TRUE)
}

.pps_contains_gaussian <- function(a, g, self) {
  lw <- a[["log_width"]]
  if (!is.numeric(lw) || length(lw) != 1L || !is.finite(lw) || lw > 0) return(FALSE)
  if (a$lower > g$lower || a$upper < g$upper) return(FALSE)
  width_ok <- abs((a$upper - a$lower) - exp(lw)) <= 8 * .Machine$double.eps
  if (width_ok && (a$lower_closed || a$lower < g$lower) &&
        (a$upper_closed || a$upper > g$upper) && lw >= log(5e-5)) return(TRUE)

  # Recompute for narrow ranges, apparent ties or discrepant tail rounding.
  # Endpoint subtraction alone loses precision near saturation.
  p <- self@diagnostics$params
  delta <- self@contrast$Delta
  lower <- identical(self@outcome_order, "lower")
  tryCatch({
    expected <- .pps_class_a_range(p$a, p$b, p$sM, p$s, delta, lower)
    gaussian <- .pps_m2_range(p$a, p$b, p$sM, p$s, delta, lower)
    identical(a, expected) && identical(g, gaussian) &&
      (a$lower_closed || a$upper_closed)
  }, error = function(e) FALSE)
}

.pps_direction <- function(a, b, Delta, lower) {
  if (a == 0 || b == 0) return(0)
  sign(a) * sign(b) * sign(Delta) * if (lower) -1 else 1
}

.pps_edge <- function(a, b, sigma_m, s, Delta) {
  tau <- sqrt((b * sigma_m)^2 + s^2)
  scaled <- abs(a) / (2 * tau)
  product <- scaled * abs(b)
  x <- product * abs(Delta)
  if (min(scaled, product) < .Machine$double.xmin && a != 0 && b != 0) {
    x <- exp(log(abs(a)) + log(abs(b)) + log(abs(Delta)) - log(2 * tau))
  }
  x
}

.pps_class_a_range <- function(a, b, sigma_m, s, Delta, lower = FALSE) {
  .pps_check_params(a, b, sigma_m, s, Delta)
  direction <- .pps_direction(a, b, Delta, lower)
  x <- .pps_edge(a, b, sigma_m, s, Delta)
  # Avoid losing the small endpoint when squaring x underflows.
  left <- if (x < 1e-150) sqrt(2 / pi) * x else stats::pchisq(x^2, df = 1)
  list(lower = if (direction > 0) left else 0,
       upper = if (direction < 0) stats::pchisq(x^2, df = 1, lower.tail = FALSE) else 1,
       lower_closed = direction < 0, upper_closed = direction > 0, class = "A",
       log_width = log(2) + stats::pnorm(-x, log.p = TRUE))
}

#' Level-`t` curve of Method 2: `rho_y` as a function of `rho_m`
#'
#' Requires `mu != 0` and `sign(mu) = sign(z_t)` with `z_t = qnorm(t)`
#' (`-qnorm(t)` for `lower`; never `1 - t`); then `v = (mu / z_t)^2` is solved
#' for `rho_y` along each `rho_m`. The sign condition comes first because
#' `v = (mu / z_t)^2` alone also solves level `1 - t`. Solutions outside
#' `[-1, 1]` by more than rounding (1e-12) are `NA`; the rest are clamped and each reported point is verified on the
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
  direction <- .pps_direction(a, b, Delta, FALSE)
  if (direction == 0) {
    return(list(status = if (zt == 0) "whole_domain" else "empty", curve = curve))
  }
  if (direction != sign(zt)) return(list(status = "empty", curve = curve))
  v_star <- (mu / zt)^2
  ry <- 1 - (v_star - 2 * (b * sM)^2 * (1 - r$rho_m)) / (2 * s^2)
  ## a root within rounding of +/-1 is the boundary root: clamp it, then verify
  edge <- 1e-12
  inside <- ry >= -1 - edge & ry <= 1 + edge
  ry[inside] <- pmin(pmax(ry[inside], -1), 1)
  v <- .pps_m2_v(r$rho_m, ry, b, sM, s)
  ok <- inside & v > 0
  ok[ok] <- abs(mu / sqrt(v[ok]) - zt) <= 1e-9 * max(1, abs(zt))
  curve$rho_y[ok] <- ry[ok]
  list(status = "curve", curve = curve)
}

# ==============================================================================
# Exported function, result assembly, print
# ==============================================================================

#' Sensitivity of the Probability of Mediated Shift
#'
#' @description
#' Scenario analysis for the tie-adjusted probability of mediated shift
#' \eqn{P_{med}} (Definition 1) in an additive Gaussian single-mediator model.
#' Two methods reproduce the sensitivity analyses of the manuscript:
#' `"residual_correlation"` (confounding trace) and `"gaussian_cross_world"`
#' (A5 coupling). The existing [pmed_sensitivity()] for the indirect-to-total
#' effect ratio is unchanged.
#'
#' @details
#' Write `a`, `b` for the fitted treatment-to-mediator and mediator-to-outcome
#' coefficients, `sM` and `s` for the mediator and outcome residual SDs,
#' `Delta = x_value - x_ref` and `mu = a * b * Delta`.
#'
#' **`"residual_correlation"`** indexes unmeasured mediator-outcome confounding
#' by the correlation `rho` between the unobserved structural errors of the
#' mediator and outcome equations (Imai, Keele and Yamamoto). The observed
#' data alone do not identify `rho`. Correlating fitted residuals cannot
#' estimate it. With the same observations and covariates, ordinary least
#' squares makes the outcome residuals orthogonal to the mediator and its
#' predictors, hence also to the mediator residuals.
#' The structural parameters are recovered from the
#' ordinary least squares fit as `tau = s / sqrt(1 - rho^2)` and
#' `b_s = b - rho * tau / sM`. The two-draw probability is **evaluated under
#' A5** (independent draws in the two worlds and between the mediator and
#' outcome errors): `rho` changes the structural marginals only. It is not a
#' complete joint specification when confounding and cross-world dependence vary
#' together. `rho` must lie strictly inside `(-1, 1)`.
#'
#' **`"gaussian_cross_world"`** keeps the fitted marginals and relaxes A5 within
#' a Gaussian dependence family: `rho_m` couples the pair of potential mediators
#' and `rho_y` the pair of outcome errors. The result is \eqn{P_{med}} under that
#' coupling, with `v = 2 b^2 sM^2 (1 - rho_m) + 2 s^2 (1 - rho_y)`. Both
#' correlations range over the closed square `[-1, 1]^2`; at `v = 0` the
#' shift is the constant `mu` and the tie rule gives 1, 0 or 0.5. Because
#' `P - 0.5` keeps the sign of `mu`, the 0.5 level set is empty unless `mu = 0`;
#' use `threshold` for other levels.
#'
#' For `gaussian_cross_world`, class A relaxes both A5 restrictions. It fixes
#' the fitted mediator and outcome margins. Given covariates, each controlled
#' outcome at a fixed mediator value is independent of the two potential
#' mediators jointly (joint A2). Given both mediators and covariates, each
#' nested outcome follows the fitted conditional outcome distribution at its
#' own mediator value and the held treatment.
#'
#' `range_class_a` is the range of the cross-world probability over all
#' couplings of the two nested outcome distributions, the Makarov (1982)
#' bounds for the probability that one outcome exceeds the other.
#' Compare it with `range_attainable`, which covers the
#' Gaussian dependence family, and `range_evaluated`, which covers the grid.
#' Parentheses mark unattained endpoints. Crossings refer to the Gaussian
#' family only. For very narrow ranges the numeric endpoints can round to
#' the same value. Use `range_class_a$log_width` or
#' `diagnostics$gaussian_log_width` to compare widths in that case.
#'
#' Both are **scenario analyses, not identified estimates**. The ranges they
#' report are sensitivity ranges, not sampling uncertainty (no confidence
#' interval is computed).
#'
#' @param fit A [PmedResult] (its `x_ref`, `x_value` and source model are used) or
#'   a `medfit::MediationData` from an `lm`/`glm` fit with Gaussian mediator and
#'   outcome, no case weights, and no treatment-by-mediator interaction. medfit
#'   does not record `lm` case weights, so they are detected by refitting both
#'   equations unweighted on the stored data and comparing `a`, `b` and the
#'   residual SDs; with no stored data the check is skipped (see
#'   `diagnostics$unweighted_verified`). Magnitudes beyond 1e50 are rejected.
#' @param method `"residual_correlation"` or `"gaussian_cross_world"`.
#' @param held_arm `1L` holds treatment at `x_value`, `0L` at `x_ref`. For the
#'   additive Gaussian model the value does not change the numbers; it is
#'   validated and recorded.
#' @param outcome_order `"higher"` (default) or `"lower"`: which direction of the
#'   outcome is favorable. `"lower"` reports `1 - P`.
#' @param rho Numeric vector in `(-1, 1)` for `method = "residual_correlation"`
#'   only. Default `seq(-0.6, 0.6, by = 0.01)`.
#' @param scenarios Data frame with numeric columns `rho_m` and `rho_y` in
#'   `[-1, 1]` for `method = "gaussian_cross_world"` only. Default: a 21 by 21
#'   grid on `[-1, 1]^2`.
#' @param threshold A single number in `(0, 1)`: the probability level for
#'   crossings and plots, on the reported scale. Default 0.5.
#' @param ... `x_ref` and `x_value` (treatment contrast; defaults 0 and 1) when
#'   `fit` is a `MediationData`. Not allowed with a `PmedResult`.
#'
#' @return A [PmedProbabilitySensitivity] object with the scenario table,
#'   reference value, threshold, contrast, closed-form crossings, attainable and
#'   evaluated ranges, the class A range for `gaussian_cross_world`, and diagnostics.
#'
#' @examples
#' set.seed(1)
#' n <- 400
#' X <- rbinom(n, 1, 0.5)
#' M <- 0.5 * X + rnorm(n)
#' Y <- 0.3 * X + 0.6 * M + rnorm(n)
#' d <- data.frame(X, M, Y)
#' fit <- extract_mediation(
#'   lm(M ~ X, data = d), treatment = "X", mediator = "M",
#'   model_y = lm(Y ~ X + M, data = d), data = d
#' )
#' # Confounding trace: rho at which P_med reaches 0.5
#' s1 <- pmed_probability_sensitivity(fit)
#' s1@crossings
#' # A5 coupling: P_med under cross-world dependence
#' s2 <- pmed_probability_sensitivity(fit, method = "gaussian_cross_world")
#' s2@range_class_a
#' s2@range_attainable
#' @family sensitivity analyses
#' @export
pmed_probability_sensitivity <- function(fit,
                                         method = c("residual_correlation",
                                                    "gaussian_cross_world"),
                                         held_arm = 1L,
                                         outcome_order = c("higher", "lower"),
                                         rho = seq(-0.6, 0.6, by = 0.01),
                                         scenarios = NULL,
                                         threshold = 0.5,
                                         ...) {
  cl <- match.call()
  rho_arg <- if (missing(rho)) NULL else rho
  args <- .pps_validate_args(method, held_arm, outcome_order, rho_arg,
                             scenarios, threshold)
  dots <- list(...)
  if (length(dots)) {
    nm <- names(dots)
    if (is.null(nm) || any(!nzchar(nm))) {
      stop("Extra arguments must be named `x_ref` or `x_value`.", call. = FALSE)
    }
    bad <- setdiff(nm, c("x_ref", "x_value"))
    if (length(bad)) {
      own <- setdiff(names(formals(pmed_probability_sensitivity)), "...")
      stop("Unused argument(s): ", paste0("`", bad, "`", collapse = ", "),
           ". Accepted arguments: ", paste0("`", own, "`", collapse = ", "),
           ", and `x_ref` and `x_value` when `fit` is not a `PmedResult`.",
           call. = FALSE)
    }
    if (S7::S7_inherits(fit, PmedResult)) {
      stop("`x_ref` and `x_value` come from the PmedResult; do not supply them.",
           call. = FALSE)
    }
  }
  p <- do.call(.pps_prepare, c(list(fit), dots))
  lower <- identical(args$outcome_order, "lower")
  res <- if (args$method == "residual_correlation") {
    .pps_assemble_m1(p, args, lower)
  } else {
    .pps_assemble_m2(p, args, lower)
  }
  fit_estimate <- if (S7::S7_inherits(fit, PmedResult)) {
    list(estimate = if (lower) 1 - fit@estimate else fit@estimate,
         method = fit@method)
  }
  res$reference <- list(
    closed_form = .pps_m1_p0(p$a, p$b, p$sM, p$s, p$Delta, lower = lower),
    fit_estimate = fit_estimate
  )
  res$diagnostics$params <- list(a = p$a, b = p$b, sM = p$sM, s = p$s)
  res$diagnostics$unweighted_verified <- isTRUE(p$unweighted_verified)
  PmedProbabilitySensitivity(
    scenarios = res$scenarios, reference = res$reference,
    threshold = args$threshold,
    contrast = list(Delta = p$Delta, mu = p$mu, x_ref = p$x_ref,
                    x_value = p$x_value,
                    held_value = .pps_held_value(p, args$held_arm)),
    crossings = res$crossings,
    range_attainable = res$range_attainable,
    range_class_a = if (args$method == "gaussian_cross_world") res$range_class_a else list(),
    range_evaluated = res$range_evaluated,
    diagnostics = res$diagnostics,
    method = args$method, held_arm = args$held_arm,
    outcome_order = args$outcome_order, call = cl
  )
}

#' Assemble Method 1 results
#' @keywords internal
.pps_assemble_m1 <- function(p, args, lower) {
  rho <- args$rho
  p_med <- .pps_m1_p(rho, p$a, p$b, p$sM, p$s, p$Delta, lower = lower)
  roots <- .pps_m1_roots(args$threshold, p$a, p$b, p$sM, p$s, p$Delta, lower = lower)
  list(
    scenarios = data.frame(rho = rho, p_med = p_med,
                           degenerate = rep(FALSE, length(rho))),
    crossings = data.frame(
      rho = roots$rho,
      in_grid = roots$rho >= min(rho) & roots$rho <= max(rho),
      crosses = roots$crosses
    ),
    range_attainable = .pps_m1_range(p$a, p$b, p$sM, p$s, p$Delta, lower = lower),
    range_evaluated = list(lower = min(p_med), upper = max(p_med),
                           lower_closed = TRUE, upper_closed = TRUE),
    diagnostics = list(
      identically_at_threshold = p$a * p$Delta == 0 && args$threshold == 0.5,
      assumption = "A5 held: independent draws; rho changes the structural marginals only"
    )
  )
}

#' Assemble Method 2 results
#' @keywords internal
.pps_assemble_m2 <- function(p, args, lower) {
  sc <- args$scenarios
  p_med <- .pps_m2_p(sc$rho_m, sc$rho_y, p$a, p$b, p$sM, p$s, p$Delta, lower = lower)
  deg <- .pps_m2_degenerate(sc$rho_m, sc$rho_y, p$b, p$sM, p$s)
  cv <- .pps_m2_curve(args$threshold, sort(unique(sc$rho_m)), p$a, p$b, p$sM,
                      p$s, p$Delta, lower = lower)
  keep <- !is.na(cv$curve$rho_y)
  a_range <- .pps_class_a_range(p$a, p$b, p$sM, p$s, p$Delta, lower)
  nonzero <- p$a != 0 && p$b != 0
  cr <- cv$curve[keep, , drop = FALSE]
  list(
    scenarios = data.frame(rho_m = sc$rho_m, rho_y = sc$rho_y, p_med = p_med,
                           degenerate = deg),
    crossings = data.frame(
      rho_m = cr$rho_m, rho_y = cr$rho_y,
      in_grid = cr$rho_y >= min(sc$rho_y) & cr$rho_y <= max(sc$rho_y),
      crosses = rep(TRUE, nrow(cr))
    ),
    range_class_a = a_range,
    range_attainable = .pps_m2_range(p$a, p$b, p$sM, p$s, p$Delta, lower = lower),
    range_evaluated = list(lower = min(p_med), upper = max(p_med),
                           lower_closed = TRUE, upper_closed = TRUE),
    diagnostics = list(
      identically_at_threshold = identical(cv$status, "whole_domain"),
      level_set_status = cv$status,
      shift_underflow = nonzero && p$mu == 0,
      gaussian_log_width = if (nonzero) a_range$log_width - log(2) else -Inf,
      assumption = "A5 relaxed within a Gaussian dependence family; fitted marginals fixed"
    )
  )
}

#' Format an interval with endpoint-inclusion brackets
#' @keywords internal
.pps_fmt_range <- function(r) {
  fmt <- function(x) {
    if (x > 0 && x < 5e-5) return(sprintf("%.5g", x))
    if (x < 1 && x > 1 - 5e-5) return(sprintf("1 - %.5g", 1 - x))
    sprintf("%.4f", x)
  }
  lo <- fmt(r$lower)
  hi <- fmt(r$upper)
  lw <- r$log_width
  if (length(lw) && is.finite(lw) && lw < log(5e-5)) {
    width <- if (lw < log(.Machine$double.xmin)) sprintf("exp(%.8g)", lw) else sprintf("%.5g", exp(lw))
    if (r$upper == 1) lo <- paste("1 -", width) else hi <- width
  }
  paste0(if (r$lower_closed) "[" else "(", lo, ", ", hi, if (r$upper_closed) "]" else ")")
}

#' @export
S7::method(print, PmedProbabilitySensitivity) <- function(x, ...) {
  m1 <- identical(x@method, "residual_correlation")
  title <- if (m1) {
    "P_med sensitivity: unmeasured mediator-outcome confounding indexed by residual correlation rho"
  } else {
    "P_med sensitivity: Gaussian cross-world coupling (A5 relaxed)"
  }
  cat(title, "\n", sep = "")
  cat("  ", .sens_header(x), "\n", sep = "")
  if (m1) {
    cat("  The two-draw probability is evaluated under A5 (independent draws);\n",
        "  rho changes the structural marginals only. This is not a complete joint\n",
        "  specification when confounding and cross-world dependence vary together.\n",
        sep = "")
  } else {
    cat("  A5 is relaxed within a Gaussian dependence family: rho_m couples the\n",
        "  potential mediators and rho_y the outcome errors; fitted marginals are fixed.\n",
        "  Values are P_med under that cross-world coupling.\n", sep = "")
  }
  cat(sprintf("  Favorable outcome: %s | held arm %d (treatment = %s) | contrast Delta = %s\n",
              x@outcome_order, x@held_arm, format(x@contrast$held_value),
              format(x@contrast$Delta)))
  cat(sprintf("  Reference at independence: %.4f\n", x@reference$closed_form))
  cat(sprintf("  Evaluated range over %d scenarios: %s\n", nrow(x@scenarios),
              .pps_fmt_range(x@range_evaluated)))
  if (m1) {
    cat(sprintf("  Attainable range: %s\n", .pps_fmt_range(x@range_attainable)))
  } else {
    a <- x@range_class_a
    if (length(a)) {
      cat("  Attainable range (class A, joint A2 retained and both A5 restrictions relaxed): ",
          .pps_fmt_range(a), "\n", sep = "")
      cat("  Open endpoints are unattained. Crossings refer to the Gaussian family.\n")
    }
    gaussian <- x@range_attainable
    gaussian$log_width <- x@diagnostics$gaussian_log_width
    cat("  Attainable range (Gaussian dependence family): ",
        .pps_fmt_range(gaussian), "\n", sep = "")
    if (isTRUE(x@diagnostics$shift_underflow)) {
      cat("  The shift is nonzero but rounds to zero. Scenario probabilities can round to 0.5.\n")
    }
    if (length(a) && !a$lower_closed && !a$upper_closed) {
      cat("  The Gaussian family gives 0.5 throughout. Class A permits values on either side of 0.5.\n")
    } else if (length(a) && a$lower < 0.5 && a$upper > 0.5) {
      cat("  Class A permits a reversal across 0.5.\n")
    }
  }
  cr <- x@crossings
  if (isTRUE(x@diagnostics$identically_at_threshold)) {
    cat(sprintf("  P equals %.3f over the whole domain (no crossing to report).\n",
                x@threshold))
  } else if (!nrow(cr) && !m1 &&
               !identical(x@diagnostics$level_set_status, "empty")) {
    cat(sprintf("  Level %.3f is not reached on the supplied rho_m values.\n",
                x@threshold))
  } else if (!nrow(cr)) {
    domain <- if (m1) "domain" else "Gaussian family"
    cat(sprintf("  No scenario in the %s reaches %.3f.\n", domain, x@threshold))
  } else if (m1) {
    cat(sprintf("  Crossing of %.3f at rho = %s\n", x@threshold,
                paste0(sprintf("%.4f", cr$rho),
                       ifelse(cr$in_grid, "", " (outside the evaluated grid)"),
                       ifelse(cr$crosses, "", " (tangent)"), collapse = "; ")))
  } else {
    cat(sprintf("  Level %.3f is reached along a curve: %d point(s) on the rho_m grid.\n",
                x@threshold, nrow(cr)))
  }
  cat("  Scenario analysis, not identified estimates. Ranges are sensitivity\n",
      "  ranges, not sampling uncertainty.\n", sep = "")
  invisible(x)
}

# ==============================================================================
# plot(): base graphics, driven by a testable plot specification
# ==============================================================================

.pps_plot_types <- c("trace", "contour", "range")

#' Complete rectangular grid of Method 2 scenarios for `contour`
#' @keywords internal
.pps_regular_grid <- function(sc) {
  xs <- sort(unique(sc$rho_m))
  ys <- sort(unique(sc$rho_y))
  n <- length(xs) * length(ys)
  ok <- length(xs) >= 2L && length(ys) >= 2L && nrow(sc) == n &&
    nrow(unique(sc[c("rho_m", "rho_y")])) == n
  if (!ok) {
    stop("`type = \"contour\"` needs a regular grid: every `rho_m` x `rho_y` ",
         "combination (at least two values each) must appear exactly once in ",
         "`scenarios`.", call. = FALSE)
  }
  z <- matrix(NA_real_, length(xs), length(ys))
  z[cbind(match(sc$rho_m, xs), match(sc$rho_y, ys))] <- sc$p_med
  list(x = xs, y = ys, z = z)
}

#' Padded y or x limits that never collapse to a point
#' @keywords internal
.pps_limits <- function(v) {
  r <- range(v, finite = TRUE)
  w <- diff(r)
  if (w < 1e-8) return(r + c(-0.05, 0.05))
  r + c(-0.05, 0.05) * w
}

#' Plot specification: everything `plot()` draws, as data
#'
#' The drawing code only renders this list, so the tests can check the
#' threshold, ranges, curves and markers without inspecting pixels.
#' @keywords internal
.pps_plot_spec <- function(x, type = c("trace", "contour", "range")) {
  type <- .pps_choice(type, .pps_plot_types, "type")
  m1 <- identical(x@method, "residual_correlation")
  if (type == "contour" && m1) {
    stop("`type = \"contour\"` needs method = \"gaussian_cross_world\" ",
         "(two correlations).", call. = FALSE)
  }
  lower <- identical(x@outcome_order, "lower")
  prm <- x@diagnostics$params
  sc <- x@scenarios
  cr <- x@crossings
  levels <- list(threshold = x@threshold, neutral = 0.5,
                 reference = x@reference$closed_form)
  spec <- list(
    type = type,
    title = if (m1) "P_med under A5 vs residual correlation"
    else "P_med with A5 relaxed (Gaussian cross-world coupling)",
    subtitle = if (m1) "Held: A5 (independent draws). Varied: rho."
    else "Relaxed: A5. Fitted marginals fixed.",
    footer = "Sensitivity range of a scenario analysis; no sampling uncertainty is shown.",
    levels = levels,
    ylab = sprintf("P_med (%s outcome favorable)", x@outcome_order),
    notes = character(0)
  )
  if (isTRUE(x@diagnostics$identically_at_threshold)) {
    spec$notes <- c(spec$notes, sprintf("P equals %.3f over the whole domain.", x@threshold))
  } else if (!m1 && identical(x@diagnostics$level_set_status, "empty")) {
    spec$notes <- c(spec$notes,
                    sprintf("Level %.3f is not reached anywhere in the domain.", x@threshold))
  }
  if (type == "trace") {
    if (m1) {
      spec$xlab <- "residual correlation rho"
      o <- order(sc$rho)
      spec$curves <- list(list(label = "P_med", x = sc$rho[o], y = sc$p_med[o]))
      spec$reference <- if (min(sc$rho) <= 0 && max(sc$rho) >= 0) {
        list(x = 0, y = levels$reference)
      }
      inside <- cr$in_grid
      spec$crossing_points <- data.frame(x = cr$rho[inside],
                                         y = rep(x@threshold, sum(inside)))
      if (any(!inside)) {
        outside <- paste(sprintf("%.3f", cr$rho[!inside]), collapse = ", ")
        spec$notes <- c(
          spec$notes,
          sprintf("Crossing at rho = %s is outside the plotted range.", outside)
        )
      }
      spec$xlim <- range(sc$rho)
    } else {
      xs <- c(seq(-1, 0, length.out = 101L), seq(0, 1, length.out = 101L)[-1L])
      spec$xlab <- "cross-world correlation (the other held at 0)"
      spec$curves <- list(
        list(label = "rho_m varies (rho_y = 0)", x = xs,
             y = .pps_m2_p(xs, 0, prm$a, prm$b, prm$sM, prm$s, x@contrast$Delta,
                           lower = lower)),
        list(label = "rho_y varies (rho_m = 0)", x = xs,
             y = .pps_m2_p(0, xs, prm$a, prm$b, prm$sM, prm$s, x@contrast$Delta,
                           lower = lower))
      )
      spec$reference <- list(x = 0, y = levels$reference)
      pts <- lapply(spec$curves, function(cv) {
        g <- cv$y - levels$threshold
        i <- which(g[-length(g)] * g[-1L] < 0)
        z <- which(g == 0)  # a crossing or touch that lands exactly on a sample
        x <- c(cv$x[i] + (cv$x[i + 1L] - cv$x[i]) * g[i] / (g[i] - g[i + 1L]), cv$x[z])
        data.frame(x = x, y = rep(levels$threshold, length(x)))
      })
      spec$crossing_points <- do.call(rbind, pts)
      spec$xlim <- c(-1, 1)
    }
    allv <- c(unlist(lapply(spec$curves, `[[`, "y")), levels$threshold, 0.5,
              levels$reference)
    spec$ylim <- .pps_limits(allv)
  } else if (type == "range") {
    spec$xlab <- "P_med"
    spec$ranges <- list(attainable = x@range_attainable, evaluated = x@range_evaluated)
    mk <- function(closed) if (isTRUE(closed)) 16L else 1L
    if (!m1 && length(x@range_class_a)) {
      spec$ranges$class_a <- x@range_class_a
      spec$title <- "P_med under cross-world dependence"
      spec$subtitle <- "Class A retains joint A2 and relaxes both A5 restrictions."
      spec$notes <- if (x@range_class_a$log_width < log(5e-5)) {
        "Endpoints overlap at plot precision. Print the result for the interval widths."
      } else {
        "Open endpoints are unattained. The evaluated grid uses Gaussian dependence."
      }
    }
    spec$markers <- lapply(spec$ranges, function(r) {
      list(lower = mk(r$lower_closed), upper = mk(r$upper_closed))
    })
    spec$xlim <- if (m1) {
      .pps_limits(c(x@range_attainable$lower, x@range_attainable$upper,
                    x@range_evaluated$lower, x@range_evaluated$upper,
                    levels$threshold, 0.5, levels$reference))
    } else {
      c(0, 1)
    }
  } else {
    g <- .pps_regular_grid(sc)
    spec$x <- g$x
    spec$y <- g$y
    spec$z <- g$z
    spec$xlab <- "rho_m (potential mediators)"
    spec$ylab <- "rho_y (outcome errors)"
    spec$curve <- data.frame(rho_m = cr$rho_m, rho_y = cr$rho_y)
    spec$reference <- if (min(g$x) <= 0 && max(g$x) >= 0 && min(g$y) <= 0 && max(g$y) >= 0) {
      list(x = 0, y = 0)
    }
  }
  spec
}

#' Draw a plot specification with base graphics
#' @keywords internal
.pps_draw <- function(spec) {
  lv <- spec$levels
  thr_col <- "firebrick"
  op <- graphics::par(mar = c(6.2, if (spec$type == "range") 7 else 4.4, 4.4, 1.2))
  on.exit(graphics::par(op), add = TRUE)
  frame <- function() {
    graphics::mtext(spec$subtitle, side = 3, line = 0.3, cex = 0.8)
    graphics::mtext(paste(spec$notes, collapse = " "), side = 1, line = 4, cex = 0.75)
    graphics::mtext(spec$footer, side = 1, line = 5, cex = 0.75, col = "gray30")
  }
  if (spec$type == "trace") {
    graphics::plot(NA, xlim = spec$xlim, ylim = spec$ylim, xlab = spec$xlab,
                   ylab = spec$ylab, main = spec$title)
    graphics::abline(h = lv$threshold, col = thr_col, lty = 2, lwd = 2)
    if (lv$threshold != lv$neutral) graphics::abline(h = lv$neutral, col = "gray50", lty = 3)
    cols <- c("black", "steelblue")
    for (i in seq_along(spec$curves)) {
      graphics::lines(spec$curves[[i]]$x, spec$curves[[i]]$y, lwd = 2, col = cols[i])
    }
    if (!is.null(spec$reference)) {
      graphics::points(spec$reference$x, spec$reference$y, pch = 23, bg = "white", cex = 1.3)
    }
    if (nrow(spec$crossing_points)) {
      graphics::points(spec$crossing_points$x, spec$crossing_points$y, pch = 19,
                       col = thr_col, cex = 1.2)
    }
    labs <- vapply(spec$curves, `[[`, "", "label")
    neutral <- lv$threshold != lv$neutral
    nl <- length(labs)
    graphics::legend(
      "topright",
      legend = c(labs, sprintf("level %.3f", lv$threshold),
                 if (neutral) "neutral 0.5", "independence reference"),
      col = c(cols[seq_len(nl)], thr_col, if (neutral) "gray50", "black"),
      lty = c(rep(1, nl), 2, if (neutral) 3, NA),
      lwd = c(rep(2, nl), 2, if (neutral) 1, NA),
      pch = c(rep(NA, nl), NA, if (neutral) NA, 23),
      bg = "white", box.lty = 0, cex = 0.8
    )
    frame()
  } else if (spec$type == "range") {
    labels <- if (is.null(spec$ranges$class_a)) c("attainable", "evaluated") else
      c("Gaussian", "evaluated", "class A")
    rows <- stats::setNames(seq_along(labels), names(spec$ranges))
    graphics::plot(NA, xlim = spec$xlim, ylim = c(0.4, length(rows) + 1.2), yaxt = "n", xlab = spec$xlab,
                   ylab = "", main = spec$title)
    graphics::axis(2, at = rows, labels = labels, las = 1)
    graphics::abline(v = lv$threshold, col = thr_col, lty = 2, lwd = 2)
    if (lv$threshold != lv$neutral) graphics::abline(v = lv$neutral, col = "gray50", lty = 3)
    graphics::abline(v = lv$reference, col = "steelblue", lty = 3)
    for (nm in names(rows)) {
      r <- spec$ranges[[nm]]
      graphics::segments(r$lower, rows[[nm]], r$upper, rows[[nm]], lwd = 3)
      marks <- unlist(spec$markers[[nm]])
      graphics::points(c(r$lower, r$upper), rep(rows[[nm]], 2),
                       pch = ifelse(marks == 1L, 21L, marks), bg = "white", cex = 1.3)
    }
    neutral <- lv$threshold != lv$neutral
    graphics::legend(
      "topright",
      legend = c(sprintf("level %.3f", lv$threshold), if (neutral) "neutral 0.5",
                 "independence reference"),
      col = c(thr_col, if (neutral) "gray50", "steelblue"),
      lty = c(2, if (neutral) 3, 3), lwd = c(2, if (neutral) 1, 1),
      bg = "white", box.lty = 0, cex = 0.8
    )
    frame()
  } else {
    m <- max(abs(spec$z - 0.5), 0.01)
    graphics::image(spec$x, spec$y, spec$z, zlim = c(0.5 - m, 0.5 + m),
                    col = grDevices::hcl.colors(64, "Blue-Red 3"), xlab = spec$xlab,
                    ylab = spec$ylab, main = spec$title)
    zr <- range(spec$z)
    guide <- setdiff(pretty(zr, n = 6), c(lv$threshold, lv$neutral))
    guide <- guide[guide > zr[1] & guide < zr[2]]
    if (length(guide)) {
      graphics::contour(spec$x, spec$y, spec$z, levels = guide, add = TRUE,
                        lwd = 0.6, col = "gray35", labcex = 0.7)
    }
    if (lv$threshold > zr[1] && lv$threshold < zr[2]) {
      graphics::contour(spec$x, spec$y, spec$z, levels = lv$threshold, add = TRUE,
                        drawlabels = FALSE, lwd = 2, col = "black")
    }
    if (lv$threshold != lv$neutral && lv$neutral > zr[1] && lv$neutral < zr[2]) {
      graphics::contour(spec$x, spec$y, spec$z, levels = lv$neutral, add = TRUE,
                        drawlabels = FALSE, lwd = 1, lty = 3, col = "gray30")
    }
    if (nrow(spec$curve)) {
      graphics::lines(spec$curve$rho_m, spec$curve$rho_y, col = thr_col, lwd = 2, lty = 2)
    }
    if (!is.null(spec$reference)) {
      graphics::points(spec$reference$x, spec$reference$y, pch = 23, bg = "white", cex = 1.3)
    }
    frame()
  }
  invisible(NULL)
}

#' Plot a probability-sensitivity result
#'
#' @description
#' Base-graphics plots of a [PmedProbabilitySensitivity] object. `"trace"` shows
#' `P_med` against `rho` (Method 1) or against each cross-world correlation with
#' the other held at 0 (Method 2); `"contour"` shows the `rho_m` by `rho_y`
#' surface (Method 2, complete rectangular grid); `"range"` compares the
#' attainable and evaluated ranges, including class A for Method 2. Open
#' markers denote unattained endpoints. Every plot marks the stored threshold, the
#' neutral probability 0.5 and the independence reference, and states that the
#' ranges are sensitivity ranges, not sampling uncertainty. A Method 2 trace
#' draws the two axis slices (one correlation varied, the other 0) whatever
#' `scenarios` were supplied, and marks where those curves cross the threshold.
#'
#' @param x A [PmedProbabilitySensitivity] object.
#' @param type One of `"trace"` (default), `"contour"`, `"range"`.
#' @param ... Unused.
#' @return `x`, invisibly.
#' @name plot-PmedProbabilitySensitivity
#' @export
S7::method(plot, PmedProbabilitySensitivity) <- function(x, type = c("trace", "contour", "range"), ...) {
  .pps_draw(.pps_plot_spec(x, type))
  invisible(x)
}
