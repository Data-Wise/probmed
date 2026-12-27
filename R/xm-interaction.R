#' Treatment-by-mediator interaction (`X:M`) support
#'
#' A Gaussian outcome model `E[Y | X, M] = i + c'X + bM + dXM` has the mediator
#' slope `theta_M(h) = b + d * h` at treatment level `h`. P_med holds the
#' treatment at `h` (the treated value by default, `outcome_treatment = "x_value"`, or the
#' control value, `"x_ref"`) for both potential outcomes, so only the mediator
#' input varies and the direct effect still cancels. Every `pmed()` method
#' supports the interaction; MBCO centers the interaction column at `h`, so its
#' outcome M coefficient is `theta_M(h)`.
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
  slope + inter * (h + 0)
}

#' Outcome-model treatment level of a marked extract (`NA` when unmarked)
#' @keywords internal
.xm_level <- function(extract, x_ref, x_value) {
  marker <- attr(extract, "probmed_xm", exact = TRUE)
  if (is.null(marker)) return(NA_real_)
  if (identical(marker$outcome_treatment, "x_ref")) x_ref else x_value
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

#' Check one `outcome_treatment` value
#' @keywords internal
.check_outcome_treatment <- function(outcome_treatment) {
  if (!is.character(outcome_treatment) || length(outcome_treatment) != 1L ||
      !outcome_treatment %in% c("x_value", "x_ref")) {
    stop("`outcome_treatment` must be \"x_value\" or \"x_ref\".", call. = FALSE)
  }
  invisible(outcome_treatment)
}

#' Stop on the pre-release argument name `hold_at`
#'
#' `hold_at` was renamed `outcome_treatment` before release 0.7.0. Passed
#' through `...` it would otherwise be ignored without notice.
#' @param dot_names `...names()` of the caller.
#' @keywords internal
.stop_renamed_hold_at <- function(dot_names) {
  if ("hold_at" %in% dot_names) {
    stop("`hold_at` was renamed `outcome_treatment` before release 0.7.0; ",
         "use `outcome_treatment = \"x_value\"` or `\"x_ref\"`.", call. = FALSE)
  }
  invisible(NULL)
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

#' Stop when the mediator or outcome is not a continuous Gaussian variable
#'
#' `medfit::extract_mediation()` already rejects a non-Gaussian or non-identity
#' family with an interaction, but a hand-built or modified
#' `InteractionMediationData` carries no family slot. This is probmed's own
#' check on the data: the mediator and outcome columns must be numeric with
#' more than two distinct non-missing values, and both residual scales must be
#' finite and positive. A linear-probability fit of a binary mediator or outcome
#' with an interaction passes medfit but is not a Gaussian model, so it stops
#' here (GitHub #192).
#' @keywords internal
.xm_check_continuous <- function(ix) {
  msg <- function(what) {
    stop("pmed() supports a treatment-by-mediator interaction only for a ",
         "continuous Gaussian mediator and outcome: ", what, ". A ",
         "linear-probability fit of a binary mediator or outcome with an ",
         "interaction is not supported (GitHub #192).", call. = FALSE)
  }
  data <- ix@data
  for (role in c("mediator", "outcome")) {
    col <- S7::prop(ix, role)
    # Plugin and parametric paths need no data, so a fit without stored data
    # skips the column check; the residual-SD check below still runs.
    if (is.null(data) || !col %in% names(data)) next
    v <- data[[col]]
    if (!is.numeric(v)) {
      msg(paste0("the ", role, " `", col, "` is ", class(v)[1L], ", not numeric"))
    }
    if (length(unique(v[!is.na(v)])) <= 2L) {
      msg(paste0("the ", role, " `", col, "` has at most two distinct values"))
    }
  }
  for (nm in c("sigma_m", "sigma_y")) {
    v <- S7::prop(ix, nm)
    if (length(v) != 1L || !is.numeric(v) || !is.finite(v) || v <= 0) {
      stop("pmed() needs a finite, positive residual standard deviation for ",
           "the mediator and the outcome (`", nm, "` is ",
           paste(format(v), collapse = ", "), "). A linear-probability fit of ",
           "a binary mediator or outcome with an interaction is not supported ",
           "(GitHub #192).", call. = FALSE)
    }
  }
  invisible(TRUE)
}

#' Check a marked `X:M` extract before computing (#211, #216)
#'
#' Every extract carrying the `probmed_xm` marker reaches computation through
#' `.pmed_compute()`, which calls this once: the marker itself is not trusted.
#' Both models must be Gaussian with an identity link and pass
#' `.xm_check_continuous()`, and an unweighted refit of both equations (on the
#' saved design when there is one) must reproduce every coefficient, both
#' residual SDs and both covariance blocks, with a zero cross-equation block.
#' A mismatch or a check that cannot run stops.
#' @param extract A marked `medfit::MediationData`.
#' @return The list from `.refit_agreement()` (status `TRUE`).
#' @keywords internal
.xm_refit_stop <- function(extract) {
  ident <- function(f) inherits(f, "family") && identical(f$family, "gaussian") &&
    identical(f$link, "identity")
  if (!ident(extract@family_m) || !ident(extract@family_y)) {
    stop("pmed() supports a treatment-by-mediator interaction only for a ",
         "continuous Gaussian mediator and outcome: this extract has a ",
         "non-Gaussian or non-identity family (GitHub #192).", call. = FALSE)
  }
  .xm_check_continuous(extract)
  chk <- .refit_agreement(extract, strict = TRUE)
  if (isFALSE(chk$status)) {
    stop("pmed() does not support weighted fits with a treatment-by-mediator ",
         "interaction in v1: an unweighted refit of both equations from the ",
         "stored data does not reproduce this extract (", chk$reason, "). ",
         "Possible causes: non-unit weights, an offset, a robust covariance ",
         "matrix, a model without an intercept or a function such as log() ",
         "redefined when the model was fitted. Use the formula interface of ",
         "pmed().", .refit_name_hint(extract, chk$reason), call. = FALSE)
  }
  if (is.na(chk$status)) {
    # `.check_supported_extract()` runs later, so name aliased coefficients here.
    .stop_aliased(extract)
    # A result of the formula interface holds a saved design; that advice is spent.
    saved <- !is.null(attr(extract, "probmed_design", exact = TRUE))
    stop("pmed() cannot check this treatment-by-mediator extract ",
         if (.recorded_fit(extract)$plain) "against its stored data" else "for weights or an offset",
         ": an unweighted refit from the stored data could not be ",
         "run: ", chk$reason, ".",
         if (!saved) " Use the formula interface of pmed().", call. = FALSE)
  }
  chk
}

#' Convert a `medfit::InteractionMediationData` into a marked extract
#'
#' Keeps the raw coefficients (including the mediator slope `y_M` and the
#' interaction coefficient), drops the derived entries and their `vcov` rows,
#' sets Gaussian families and attaches the `probmed_xm` marker. It does not set
#' `probmed_design`: a bare extract rebuilds its design from the data.
#' @param ix A `medfit::InteractionMediationData`.
#' @param outcome_treatment `"x_value"` or `"x_ref"`.
#' @keywords internal
.xm_as_mediation <- function(ix, outcome_treatment = "x_value") {
  .check_outcome_treatment(outcome_treatment)
  # lavaan names its interaction coefficients differently, so none would be found below (#219).
  if (identical(ix@source_package, "lavaan")) {
    stop("lavaan extracts with a treatment-by-mediator interaction are not supported; ",
         "for a continuous mediator and outcome, use the formula interface, `pmed(",
         ix@outcome, " ~ ", ix@treatment, " * ", ix@mediator,
         " + ..., formula_m = ...)` (GitHub #219).", call. = FALSE)
  }
  .xm_check_continuous(ix)
  # On the original: the converted object may have no place for medfit's record.
  .recorded_fit_stop(ix)
  trt <- ix@treatment
  med <- ix@mediator
  y_terms <- setdiff(ix@outcome_predictors, "(Intercept)")
  inter <- intersect(y_terms, c(paste0(trt, ":", med), paste0(med, ":", trt)))
  bad <- unique(c(
    .with_preserved_rng(.offending_columns(ix, ix@mediator_predictors)),
    setdiff(.with_preserved_rng(.offending_columns(ix, y_terms)), inter)
  ))
  if (length(inter) != 1L || length(bad)) {
    stop(
      "pmed() supports exactly one treatment-by-mediator term (`", trt, ":",
      med, "`) on the outcome side and no other term involving `", trt,
      "` or `", med, "` beyond their main effects.",
      if (length(bad)) paste0(" Unsupported term(s): ",
                              paste0("`", bad, "`", collapse = ", "), ".", .unsupported_advice),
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
  # A saved extract may come from another medfit version, whose record the new object cannot hold (no
  # property, or refused by the validator). The record then travels as an attribute, for `.equation_record()`.
  record <- if (S7::prop_exists(ix, "equations")) ix@equations
  if (!is.null(record)) {
    stored <- S7::prop_exists(ex, "equations") && tryCatch({
      ex@equations <- record
      TRUE
    }, error = function(e) FALSE)
    if (!stored) attr(ex, "probmed_equations") <- record
  }
  # medfit sets the weights attribute from the mediator model only, in every version. An
  # outcome-only weighted fit or an outcome offset is caught by medfit's record,
  # or by the strict refit check; .pmed_compute() uses both on a marked extract (#216).
  weights_m <- attr(ix@data, "medfit_weights", exact = TRUE)
  if (!is.null(weights_m) && !.all_near(weights_m, 1, 1e-8)) {
    stop("pmed() does not support weighted fits with a treatment-by-mediator ",
         "interaction in v1.", call. = FALSE)
  }
  attr(ex, "probmed_xm") <- list(label = inter, outcome_treatment = outcome_treatment)
  ex
}
