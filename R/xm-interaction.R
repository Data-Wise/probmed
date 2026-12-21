#' Treatment-by-mediator interaction (`X:M`) support
#'
#' A Gaussian outcome model `E[Y | X, M] = i + c'X + bM + dXM` has the mediator
#' slope `theta_M(h) = b + d * h` at treatment level `h`. P_med holds the
#' treatment at `h` (the treated value by default, `hold_at = "x_value"`, or the
#' control value, `"x_ref"`) for both potential outcomes, so only the mediator
#' input varies and the direct effect still cancels.
#'
#' `medfit::InteractionMediationData` cannot reach the compute paths as is
#' (it has no family slots and its estimates carry derived entries), so
#' `.xm_as_mediation()` turns it into an ordinary `medfit::MediationData` with
#' the raw coefficients and a marker attribute, `probmed_xm`. The marker holds
#' the interaction label and the hold rule but no numeric level: the level is
#' resolved at every compute call from the contrast, so an extract reused with a
#' different `x_value` cannot carry a stale level.
#'
#' @name xm-interaction
#' @keywords internal
NULL

#' Effective mediator slope at the held level
#'
#' Arithmetic only: `slope + inter * h`, or `slope` when `h` is `NA` (an
#' additive model). `slope` and `inter` are numbers, or vectors of draws, that
#' the caller has already looked up.
#' @keywords internal
.b_eff <- function(slope, inter, h) {
  if (length(h) != 1L || is.na(h)) return(slope)
  slope + inter * h
}

#' Held treatment level of a marked extract (`NA` when unmarked)
#' @keywords internal
.xm_hold <- function(extract, x_ref, x_value) {
  marker <- attr(extract, "probmed_xm", exact = TRUE)
  if (is.null(marker)) return(NA_real_)
  if (identical(marker$hold_at, "x_ref")) x_ref else x_value
}

#' Interaction coefficient of a marked extract (0 when unmarked)
#' @keywords internal
.xm_inter <- function(extract) {
  marker <- attr(extract, "probmed_xm", exact = TRUE)
  if (is.null(marker)) return(0)
  .named_or(extract@estimates, paste0("y_", marker$label), default = NA_real_)
}

#' Name of the interaction coefficient in `@estimates` (`NULL` when unmarked)
#'
#' Follows the marker's label, so both `X:M` and `M:X` orders work.
#' @keywords internal
.xm_coef_name <- function(extract) {
  marker <- attr(extract, "probmed_xm", exact = TRUE)
  if (is.null(marker)) return(NULL)
  nm <- paste0("y_", marker$label)
  if (!nm %in% names(extract@estimates)) {
    stop("pmed() could not find the interaction coefficient `", nm,
         "` in the extract.", call. = FALSE)
  }
  nm
}

#' Check one `hold_at` value
#' @keywords internal
.check_hold_at <- function(hold_at) {
  if (!is.character(hold_at) || length(hold_at) != 1L ||
      !hold_at %in% c("x_value", "x_ref")) {
    stop("`hold_at` must be \"x_value\" or \"x_ref\".", call. = FALSE)
  }
  invisible(hold_at)
}

#' Resolve a `family` argument the way `stats::glm()` does
#'
#' A function (`binomial`), a string (`"binomial"`) or a family object all
#' work. Returns `NULL` when the argument cannot be resolved, so that `glm()`
#' reports it.
#' @keywords internal
.resolve_family <- function(family) {
  if (is.character(family) && length(family) == 1L) {
    family <- tryCatch(get(family, mode = "function"), error = function(e) NULL)
  }
  if (is.function(family)) {
    family <- tryCatch(family(), error = function(e) NULL)
  }
  if (is.list(family) && !is.null(family$family) && !is.null(family$link)) family else NULL
}

#' Stop when `X:M` meets a family other than gaussian(identity)
#' @keywords internal
.check_xm_families <- function(family_y, family_m, label) {
  fam_y <- .resolve_family(family_y)
  fam_m <- .resolve_family(family_m)
  gaussian_id <- function(f) {
    !is.null(f) && identical(f$family, "gaussian") && identical(f$link, "identity")
  }
  if ((!is.null(fam_y) && !gaussian_id(fam_y)) ||
      (!is.null(fam_m) && !gaussian_id(fam_m))) {
    stop(
      "pmed() supports a treatment-by-mediator interaction (`", label,
      "`) only for a gaussian(identity) mediator and outcome; got ",
      .family_label(fam_m), " for the mediator and ", .family_label(fam_y),
      " for the outcome. Binary and other families with an interaction are ",
      "not implemented (GitHub #192).",
      call. = FALSE
    )
  }
  invisible(TRUE)
}

#' Convert a `medfit::InteractionMediationData` into a held-level extract
#'
#' Keeps the raw coefficients (including the mediator slope `y_M` and the
#' interaction coefficient), drops the derived entries and their `vcov` rows,
#' sets Gaussian families and attaches the `probmed_xm` marker. It does not set
#' `probmed_design`: a bare extract rebuilds its design from the data.
#' @keywords internal
.xm_as_mediation <- function(ix, hold_at = "x_value") {
  .check_hold_at(hold_at)
  trt <- ix@treatment
  med <- ix@mediator
  vars <- c(trt, med)
  y_terms <- setdiff(ix@outcome_predictors, "(Intercept)")
  inter <- intersect(y_terms, c(paste0(trt, ":", med), paste0(med, ":", trt)))
  bad <- unique(c(
    .offending_terms(ix@mediator_predictors, vars),
    setdiff(.offending_terms(y_terms, vars), inter)
  ))
  if (length(inter) != 1L || length(bad)) {
    stop(
      "pmed() supports exactly one treatment-by-mediator term (`", trt, ":",
      med, "`) on the outcome side and no other term involving `", trt,
      "` or `", med, "` beyond their main effects.",
      if (length(bad)) paste0(" Unsupported term(s): ",
                              paste0("`", bad, "`", collapse = ", "), "."),
      call. = FALSE
    )
  }
  est <- ix@estimates
  names_model <- grep("^(m|y)_", names(est), value = TRUE)
  needed <- c(paste0("m_", trt), paste0("y_", med), paste0("y_", trt),
              paste0("y_", inter))
  if (!all(needed %in% names_model) || is.null(rownames(ix@vcov)) ||
      !all(names_model %in% rownames(ix@vcov))) {
    stop("pmed() could not read the model coefficients of the interaction ",
         "extract (missing: ",
         paste0("`", setdiff(needed, names_model), "`", collapse = ", "), ").",
         call. = FALSE)
  }
  ex <- medfit::MediationData(
    a_path = unname(est[[paste0("m_", trt)]]),
    b_path = unname(est[[paste0("y_", med)]]),
    c_prime = unname(est[[paste0("y_", trt)]]),
    estimates = est[names_model],
    vcov = ix@vcov[names_model, names_model, drop = FALSE],
    sigma_m = ix@sigma_m,
    sigma_y = ix@sigma_y,
    family_m = stats::gaussian(),
    family_y = stats::gaussian(),
    treatment = trt,
    mediator = med,
    outcome = ix@outcome,
    mediator_predictors = ix@mediator_predictors,
    outcome_predictors = ix@outcome_predictors,
    data = ix@data,
    n_obs = ix@n_obs,
    converged = ix@converged,
    source_package = ix@source_package
  )
  # medfit sets the weights attribute from the mediator model only, so an
  # outcome-only weighted fit is caught by refitting both equations unweighted.
  if (!is.null(attr(ix@data, "medfit_weights")) ||
      isFALSE(.pps_unweighted_check(ex))) {
    stop("pmed() does not support weighted fits with a treatment-by-mediator ",
         "interaction in v1.", call. = FALSE)
  }
  attr(ex, "probmed_xm") <- list(label = inter, hold_at = hold_at)
  ex
}

#' Stop when a method that does not handle `X:M` yet meets a marked extract
#' @keywords internal
.xm_check_method <- function(extract, method) {
  if (!is.null(attr(extract, "probmed_xm", exact = TRUE)) &&
      !method %in% c("plugin", "parametric_bootstrap", "nonparametric_bootstrap")) {
    stop("X:M is not yet supported for method = \"", method, "\". ",
         "Use method = \"plugin\", \"parametric_bootstrap\" or ",
         "\"nonparametric_bootstrap\" for a treatment-by-mediator interaction ",
         "(GitHub #192).",
         call. = FALSE)
  }
  invisible(TRUE)
}
