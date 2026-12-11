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
