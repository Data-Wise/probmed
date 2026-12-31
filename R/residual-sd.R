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
#' @param extract A `medfit::MediationData`.
#' @return `.residual_sd_plan()`: a list with an entry `m` and `y` for each Gaussian equation, with `sigma`, `df`,
#'   `status` (`"drawn"` or `"fixed"`) and `reason`: why an SD that may be uncertain stays fixed, else `NULL`.
#' @name residual-sd
#' @keywords internal
.residual_sd_plan <- function(extract) {
  sigmas <- list(m = if (.is_gaussian(extract@family_m)) extract@sigma_m,
                 y = if (.is_gaussian(extract@family_y)) extract@sigma_y)
  sigmas <- sigmas[!vapply(sigmas, is.null, NA)]
  sem <- extract@source_package %in% c("lavaan", "medfit")
  Map(function(eq, sigma) {
    df <- if (sem) NA_real_ else .residual_df(extract, eq)
    plan <- list(sigma = sigma, df = df, status = "fixed", reason = NULL)
    # An SD of 0 stays 0 in every draw.
    if (sigma == 0 || sem) return(plan)
    if (is.na(df)) {
      plan$reason <- "the extract does not show how many rows this model was fitted to"
    } else if (df < 1) {
      plan$reason <- "this model has no residual degrees of freedom"
    } else {
      plan$status <- "drawn"
    }
    plan
  }, names(sigmas), sigmas)
}

#' @rdname residual-sd
#' @param eq `"m"` or `"y"`.
#' @return `.residual_df()`: the degrees of freedom of an `lm()` or `glm()` equation, or `NA`.
#' @keywords internal
.residual_df <- function(extract, eq) {
  # Without the columns that lm() left out.
  p <- sum(!is.na(extract@estimates[startsWith(names(extract@estimates), paste0(eq, "_"))]))
  rows <- .equation_record(extract)[[eq]]$rows
  if (is.na(rows)) {
    d <- extract@data
    n <- extract@n_obs
    complete <- is.data.frame(d) && all(c(extract@mediator, extract@outcome) %in% names(d)) && !anyNA(d) &&
      length(n) == 1L && n %in% nrow(d)
    if (complete) rows <- nrow(d)
  }
  if (p == 0L) NA_real_ else as.numeric(rows - p)
}

#' @rdname residual-sd
#' @param plan From `.residual_sd_plan()`.
#' @param n Number of draws.
#' @return `.draw_residual_sds()`: a list with a vector of `n` residual SDs for each entry of `plan`.
#' @keywords internal
.draw_residual_sds <- function(plan, n) {
  lapply(plan, function(p) {
    if (p$status == "fixed") return(rep(p$sigma, n))
    p$sigma * sqrt(stats::rchisq(n, p$df) / p$df)
  })
}

#' @rdname residual-sd
#' @return `.fixed_residual_sd_warning()`: `NULL`, after one warning of the class `probmed_fixed_residual_sd` when an SD
#'   that may be uncertain was not drawn.
#' @keywords internal
.fixed_residual_sd_warning <- function(plan) {
  plan <- plan[!vapply(plan, function(p) is.null(p$reason), NA)]
  if (!length(plan)) return(invisible(NULL))
  label <- c(m = "the mediator", y = "the outcome")[names(plan)]
  why <- vapply(plan, function(p) p$reason, "")
  warning(structure(class = c("probmed_fixed_residual_sd", "warning", "condition"), list(message = paste0(
    "The residual SD of ", paste0(label, " was held constant in the bootstrap (", why, ")", collapse = ", and that of "),
    ". The P_med interval can be too narrow, above all for strong effects. Fit both models to complete rows and pass ",
    "that data to `extract_mediation(..., data = )`."
  ), call = NULL)))
}
