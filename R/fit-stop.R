#' Condition number of a design, each column scaled to length 1
#'
#' The columns are not centered: an intercept beside a predictor with a mean far from 0 is what makes some fits
#' wrong, and centering would hide it.
#' @keywords internal
.design_condition <- function(X) {
  d <- svd(sweep(X, 2L, .column_length(X), "/"), nu = 0L, nv = 0L)$d
  if (d[1L] == 0) 1 else d[1L] / d[length(d)]
}

#' Length of each column, without overflow; 1 for a column of zeros
#' @param w Weights of the rows.
#' @keywords internal
.column_length <- function(X, w = 1) {
  top <- apply(abs(X), 2L, max)
  top[top == 0] <- 1
  size <- top * sqrt(colSums(w * sweep(X, 2L, top, "/")^2))
  size[size == 0] <- 1
  size
}

#' The design of every equation of an extract, without columns that have no coefficient
#'
#' @param contrast Distance between the two treatment levels.
#' @param r Correlation matrix of the residuals of several mediators, or `NULL`.
#' @return A list named by equation, as a message calls it, of lists with the design `X`, its coefficients `beta`,
#'   the residual standard deviation `sigma` (1 for a binary equation), and what
#'   `.rounding_harmless()` needs; empty when the designs cannot be rebuilt.
#' @keywords internal
.equation_designs <- function(extract, contrast = 1, r = NULL) {
  if (!is.data.frame(extract@data)) return(list())
  parallel <- S7::S7_inherits(extract, medfit::ParallelMediationData)
  # A parallel lavaan extract names its coefficients in lavaan's way and has no views; lavaan fits covariances.
  # A hand-built one may lack names; the refit check reports that.
  if (parallel && !any(startsWith(as.character(names(extract@estimates)), "m1_"))) return(list())
  views <- if (parallel) {
    lapply(seq_along(extract@mediators), function(j) tryCatch(.parallel_view(extract, j), error = function(e) NULL))
  } else {
    list(extract)
  }
  out <- list()
  views <- Filter(Negate(is.null), views)
  spread <- .outcome_spread(views, r)
  for (view in views) {
    of <- list(m = list(family = view@family_m, sigma = view@sigma_m,
                        label = if (parallel) paste0("model of mediator `", view@mediator, "`") else "mediator model"),
               y = list(family = view@family_y, sigma = view@sigma_y, label = "outcome model"))
    for (eq in names(of)) {
      # poly() terms and the like cannot be rebuilt from a bare extract; the refit check says so where it matters.
      X <- tryCatch(.refit_design(view, eq)[[eq]], error = function(e) NULL)
      if (is.null(X)) next
      response <- extract@data[[if (eq == "m") view@mediator else view@outcome]]
      X <- X[stats::complete.cases(X) & (if (is.null(response)) TRUE else !is.na(response)), , drop = FALSE]
      beta <- view@estimates[paste0(eq, "_", colnames(X))]
      # NA is a column that lm() left out; a name that is missing is the intercept of an SEM fit, which has none.
      kept <- !(names(beta) %in% names(view@estimates) & is.na(beta))
      columns <- colnames(X)[kept]
      out[[of[[eq]]$label]] <- c(
        list(X = X[, kept, drop = FALSE], beta = unname(beta[kept]),
             sigma = if (.is_gaussian(of[[eq]]$family)) of[[eq]]$sigma else 1),
        if (anyNA(vapply(views, function(v) v@b_path, 0))) {
          # A mediator without a coefficient has its own message later.
          list(missing = TRUE)
        } else if (is.na(spread)) {
          # Not known for binary models, which have no residual standard deviation.
          list(spread = NA_real_)
        } else if (eq == "m") {
          b <- .path_size(view, "b")
          list(path = match(view@treatment, columns), weight = b * contrast, fitted = b, spread = spread)
        } else {
          a <- vapply(views, .path_size, 0, path = "a")
          list(path = match(vapply(views, function(v) v@mediator, ""), columns),
               weight = a * contrast + vapply(views, function(v) v@sigma_m, 0), fitted = 1, spread = spread)
        }
      )
    }
  }
  out
}

#' Size that a path can have: its estimate and three standard errors
#' @param view An extract with one mediator.
#' @param path `"a"` or `"b"`.
#' @keywords internal
.path_size <- function(view, path) {
  name <- if (path == "a") paste0("m_", view@treatment) else paste0("y_", view@mediator)
  variance <- if (all(name %in% rownames(view@vcov))) view@vcov[name, name] else NA_real_
  abs(if (path == "a") view@a_path else view@b_path) + 3 * sqrt(max(variance, 0))
}

#' Standard deviation of the outcome given treatment, the scale on which P_med compares `a * b`
#' @param views The extract, or one view per mediator.
#' @param r Correlation matrix of the mediator residuals: with paths that cancel, the spread is smaller than without.
#' @return `NA` where it is not worked out: binary models, `X:M`, or a missing coefficient.
#' @keywords internal
.outcome_spread <- function(views, r = NULL) {
  plain <- vapply(views, function(v) {
    .is_gaussian(v@family_m) && .is_gaussian(v@family_y) && is.null(attr(v, "probmed_xm", exact = TRUE)) &&
      length(v@sigma_m) == 1L && length(v@sigma_y) == 1L
  }, NA)
  if (!length(views) || !all(plain)) return(NA_real_)
  through <- vapply(views, function(v) v@b_path * v@sigma_m, 0)
  if (length(through) != NROW(r)) r <- diag(length(through))
  sqrt(min(sum(through^2), max(0, sum(through * (r %*% through)))) + views[[1L]]@sigma_y^2)
}

#' Rounding error of the fitted values, relative to the standard error of their mean
#'
#' The largest term of the linear predictor is rounded at about 2e-16 of its size. That reaches the coefficients
#' when a term is very large next to the residual standard deviation, as with an outcome whose mean is 1e15.
#' @keywords internal
.fit_rounding <- function(X, beta, sigma) {
  if (length(sigma) != 1L || !is.finite(sigma) || sigma < 0) return(0)
  lost <- .Machine$double.eps * max(0, abs(beta) * .column_length(X), na.rm = TRUE)
  # A residual standard deviation of exactly 0 is the worst case: rounding removed all of it.
  if (lost == 0) 0 else lost / sigma
}

#' Is the rounding error too small to reach P_med?
#'
#' In a perfect fit the residual standard deviation is near 0, so `.fit_rounding()` is large although the path is
#' right. The error is harmless when what it does to the outcome is small next to `spread`: below 1e-8 through the
#' fitted values, and below 1e-6 through each path of the equation, that is, through `a * b` times the contrast and
#' through the mediator's part of the spread. How much a predictor that nearly repeats the path's column magnifies
#' the error is counted.
#' @param eq An element of `.equation_designs()`.
#' @keywords internal
.rounding_harmless <- function(eq) {
  if (isTRUE(eq$missing)) return(TRUE)
  if (!isTRUE(is.finite(eq$spread) && eq$spread > 0) || anyNA(eq$path)) return(FALSE)
  size <- .column_length(eq$X)
  lost <- .Machine$double.eps * max(abs(eq$beta) * size, na.rm = TRUE)
  R <- .design_factor(sweep(eq$X, 2L, size, "/"), 1)
  # The length of the path's row of R^-1.
  gain <- sqrt(rowSums(backsolve(R, diag(ncol(R)))^2)) / size
  isTRUE(lost * eq$fitted <= 1e-8 * eq$spread && all(lost * gain[eq$path] * eq$weight <= 1e-6 * eq$spread))
}

#' Stop when an equation's coefficients are not accurate
#'
#' With a condition number up to 1e14 and a rounding error up to 0.1, converged fits were within 0.015 standard
#' errors of the exact solution; beyond, they can be off by one or more
#' (tasks/SPEC-dependent-predictors-2026-12-29.md).
#' @param x_ref,x_value The treatment levels that are compared.
#' @param r Correlation matrix of the residuals of several mediators, or `NULL`.
#' @keywords internal
.inaccurate_fit_stop <- function(extract, x_ref = 0, x_value = 1, r = NULL) {
  equations <- .equation_designs(extract, abs(.contrast(x_ref, x_value)), r)
  for (label in names(equations)) {
    eq <- equations[[label]]
    if (!ncol(eq$X) || !nrow(eq$X)) next
    if (.design_condition(eq$X) <= 1e14 &&
          (.fit_rounding(eq$X, eq$beta, eq$sigma) <= 0.1 || .rounding_harmless(eq))) next
    stop(structure(class = c("probmed_error_inaccurate_fit", "error", "condition"), list(
      message = paste0(
        "pmed() stopped: the variables of the ", label, " are so nearly dependent, or so far from 0, that its ",
        "coefficients are not accurate. Center them, or remove a predictor that repeats another."
      ),
      call = NULL
    )))
  }
  invisible(NULL)
}

#' Stop when a binary model did not converge
#'
#' Its coefficients can be wrong. `converged` is what the fit itself recorded, so a user's own `maxit` counts.
#' Separation is the more common cause and has its own message, so it is checked first.
#' @keywords internal
.not_converged_stop <- function(extract) {
  if (.is_gaussian(extract@family_m) && .is_gaussian(extract@family_y)) return(invisible(NULL))
  if (!isFALSE(extract@converged)) return(invisible(NULL))
  status <- tryCatch(.extract_separation(extract), error = function(e) character(0))
  if (any(status == "separated")) .check_original_separation(extract)
  stop(structure(class = c("probmed_error_not_converged", "error", "condition"), list(
    message = paste0(
      "pmed() stopped: a model of this fit did not converge, so its coefficients can be wrong. If a predictor has ",
      "a mean far from 0 compared with its spread, center it. Otherwise fit the model with more iterations ",
      "(`glm(control = list(maxit = 100))`) and pass it through `extract_mediation(..., data = )`."
    ),
    call = NULL
  )))
}
