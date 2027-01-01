#' Residual SDs of a one-mediator model in the default method
#'
#' `"parametric_bootstrap"` draws the residual variances too, because P_med depends on them:
#' `sigma^2 * chi^2(df) / df` for each Gaussian equation. With fixed SDs its intervals are too narrow for strong
#' effects. Why and with which evidence: tasks/SPEC-residual-sd-draws-2026-12-30.md and
#' docs/decisions/ADR-006-sem-residual-variances.md.
#'
#' `df` is the number of fitted rows of the equation minus its coefficients. The rows come from medfit's record of
#' the fit (`row_names`). `n_obs` can be the rows of the other equation, so it counts only when the stored data are
#' complete, have that many rows, and hold both the mediator and the outcome.
#'
#' For an SEM fit (lavaan, `medfit::fit_sem()`) the coefficient draws contain the variances already, with the fit's own
#' standard errors. `df = 2 (est / se)^2` gives a chi-square with the same mean and variance, and the drawn normal value
#' becomes the chi-square value at the same quantile, so that it stays positive. The variance must have its name, `M~~M`,
#' and the value of the stored SD. It is never searched by its value: a covariate path or `X~~X` can have the same one.
#' A label (`M ~~ v*M`) replaces the name, and a variance that the model fixes is not stored; the extract does not tell
#' these two apart, so both stay fixed.
#' @param extract A `medfit::MediationData`, or a `medfit::ParallelMediationData` with a stated covariance of 0
#'   (`m1`, `m2`, ... instead of `m`).
#' @param df_sem For an SEM fit with several mediators and a stated covariance of 0: the degrees of freedom from
#'   `.stated_covariance()`, one for each mediator and the outcome. `NA` keeps the SD fixed.
#' @return `.residual_sd_plan()`: a list with an entry `m` and `y` for each Gaussian equation, with `sigma`, `df`,
#'   `status` (`"drawn"` or `"fixed"`) and `reason`: why an SD that may be uncertain stays fixed, else `NULL`. For an SEM
#'   fit also `at`, the position of the variance among the estimates, `est` and `se`.
#' @name residual-sd
#' @keywords internal
.residual_sd_plan <- function(extract, df_sem = NULL) {
  parallel <- S7::S7_inherits(extract, medfit::ParallelMediationData)
  sigmas <- if (parallel) {
    stats::setNames(as.list(c(extract@sigma_mediators, extract@sigma_y)), c(paste0("m", seq_along(extract@mediators)), "y"))
  } else {
    list(m = if (.is_gaussian(extract@family_m)) extract@sigma_m, y = if (.is_gaussian(extract@family_y)) extract@sigma_y)
  }
  sigmas <- sigmas[!vapply(sigmas, is.null, NA)]
  sem <- !parallel && .is_sem_extract(extract)
  Map(function(eq, sigma, df_given) {
    if (sem) return(.sem_variance_plan(extract, if (eq == "m") extract@mediator else extract@outcome, sigma))
    # In an SEM a name such as `m1_X` is a label of the user, which `.residual_df()` would count.
    df <- if (is.null(df_sem)) .residual_df(extract, eq) else df_given
    plan <- list(sigma = sigma, df = df, status = "fixed", reason = NULL)
    # An SD of 0 stays 0 in every draw.
    if (sigma == 0) return(plan)
    if (is.na(df)) {
      plan$reason <- if (is.null(df_sem)) {
        "the extract does not show how many rows this model was fitted to"
      } else {
        "least squares on the data does not reproduce this SEM fit"
      }
    } else if (df < 1) {
      plan$reason <- "this model has no residual degrees of freedom"
    } else {
      plan$status <- "drawn"
    }
    plan
  }, names(sigmas), sigmas, if (is.null(df_sem)) NA_real_ else df_sem)
}

#' @rdname residual-sd
#' @return `.is_sem_extract()`: `TRUE` for a fit by lavaan or `medfit::fit_sem()`.
#' @keywords internal
.is_sem_extract <- function(extract) extract@source_package %in% c("lavaan", "medfit")

#' @rdname residual-sd
#' @param eq `"m"` (`"m1"`, `"m2"`, ... with several mediators) or `"y"`.
#' @return `.residual_df()`: the degrees of freedom of an `lm()` or `glm()` equation, or `NA`.
#' @keywords internal
.residual_df <- function(extract, eq) {
  # Without the columns that lm() left out.
  p <- sum(!is.na(extract@estimates[startsWith(as.character(names(extract@estimates)), paste0(eq, "_"))]))
  rows <- .equation_record(extract)[[eq]]$rows
  if (is.na(rows)) {
    d <- extract@data
    n <- extract@n_obs
    meds <- if (S7::S7_inherits(extract, medfit::ParallelMediationData)) extract@mediators else extract@mediator
    complete <- is.data.frame(d) && all(c(meds, extract@outcome) %in% names(d)) && !anyNA(d) &&
      length(n) == 1L && n %in% nrow(d)
    if (complete) rows <- nrow(d)
  }
  if (p == 0L) NA_real_ else as.numeric(rows - p)
}

#' @rdname residual-sd
#' @param variable Name of the mediator or the outcome.
#' @param sigma Its residual SD in the extract.
#' @return `.sem_variance_plan()`: an entry of the plan for an SEM fit.
#' @keywords internal
.sem_variance_plan <- function(extract, variable, sigma) {
  plan <- list(sigma = sigma, df = NA_real_, status = "fixed", reason = NULL)
  if (sigma == 0) return(plan)
  plan$reason <- "the extract does not show whether the SEM estimated or fixed this variance"
  at <- match(paste0(variable, "~~", variable), names(extract@estimates))
  if (is.na(at)) return(plan)
  est <- extract@estimates[[at]]
  # By position: the matrix can lack names.
  se <- sqrt(max(0, diag(.vcov_in_order(extract))[[at]]))
  if (!isTRUE(abs(est - sigma^2) <= 1e-6 * sigma^2) || !isTRUE(se > 0)) return(plan)
  df <- 2 * (est / se)^2
  # With so few, the chi-square value collapses toward 0.
  if (df <= 2) {
    plan$reason <- "its standard error is as large as the variance itself"
    return(plan)
  }
  list(sigma = sigma, df = df, status = "drawn", reason = NULL, at = at, est = est, se = se)
}

#' @rdname residual-sd
#' @param z Standard normal values.
#' @param df Degrees of freedom.
#' @return `.chisq_quantile()`: `chi^2(df) / df` at the quantiles of `z`, each half from its own tail, because `pnorm()`
#'   rounds to 1 far out.
#' @keywords internal
.chisq_quantile <- function(z, df) {
  up <- z > 0
  out <- numeric(length(z))
  out[!up] <- stats::qchisq(stats::pnorm(z[!up]), df)
  out[up] <- stats::qchisq(stats::pnorm(z[up], lower.tail = FALSE), df, lower.tail = FALSE)
  out / df
}

#' @rdname residual-sd
#' @param plan From `.residual_sd_plan()`.
#' @param n Number of draws.
#' @param theta The coefficient draws, one row each. Only SEM fits need them.
#' @return `.draw_residual_sds()`: a list with a vector of `n` residual SDs for each entry of `plan`.
#' @keywords internal
.draw_residual_sds <- function(plan, n, theta = NULL) {
  lapply(plan, function(p) {
    if (p$status == "fixed") return(rep(p$sigma, n))
    if (!is.null(p$at)) return(p$sigma * sqrt(.chisq_quantile((unname(theta[, p$at]) - p$est) / p$se, p$df)))
    p$sigma * sqrt(stats::rchisq(n, p$df) / p$df)
  })
}

#' @rdname residual-sd
#' @param sem Is it an SEM fit?
#' @return `.fixed_residual_sd_warning()`: `NULL`, after one warning of the class `probmed_fixed_residual_sd` when an SD
#'   that may be uncertain was not drawn.
#' @keywords internal
.fixed_residual_sd_warning <- function(plan, sem = FALSE) {
  plan <- plan[!vapply(plan, function(p) is.null(p$reason), NA)]
  if (!length(plan)) return(invisible(NULL))
  label <- sub("^m", "mediator ", names(plan))
  label[names(plan) == "m"] <- "the mediator"
  label[names(plan) == "y"] <- "the outcome"
  why <- vapply(plan, function(p) p$reason, "")
  warning(structure(class = c("probmed_fixed_residual_sd", "warning", "condition"), list(message = paste0(
    "The residual SD of ", paste0(label, " was held constant in the bootstrap (", why, ")", collapse = ", and that of "),
    ". ", if (sem) {
      paste0("That is right if the model fixes the variance. If the model estimates it, the P_med interval can be too ",
             "narrow, above all for strong effects.")
    } else {
      paste0("The P_med interval can be too narrow, above all for strong effects. Fit both models to complete rows ",
             "and pass that data to `extract_mediation(..., data = )`.")
    }
  ), call = NULL)))
}
