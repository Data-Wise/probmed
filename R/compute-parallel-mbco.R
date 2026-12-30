#' Build design matrices and free-fit summaries for the parallel MBCO fit.
#'
#' Generalizes `.mbco_prep` to k parallel mediators. `Dm_list[[j]]` is the
#' design for mediator j (intercept + its covariates) with the treatment
#' term removed; `Dy` is the outcome design (intercept + treatment + outcome
#' covariates) with all mediator terms removed. The b-paths multiply the columns
#' of `M` (n x k).
#'
#' @keywords internal
.mbco_prep_parallel <- function(extract, x_ref, x_value) {
  # Also checked in .pmed_compute_parallel(); kept here because tests call this directly.
  .pmed_parallel_require_gaussian(extract)
  if (x_value == x_ref) {
    stop("method = \"mbco\" requires x_ref != x_value (a non-degenerate ",
      "treatment contrast).",
      call. = FALSE
    )
  }
  data <- extract@data
  if (is.null(data)) {
    stop("method = \"mbco\" needs the source data to refit constrained models, ",
      "but extract@data is NULL.",
      call. = FALSE
    )
  }

  tx <- extract@treatment
  meds <- extract@mediators
  out <- extract@outcome
  k <- length(meds)
  cov_y <- setdiff(extract@outcome_predictors, c("(Intercept)", tx, meds))

  cov_m_list <- lapply(seq_len(k), function(j) {
    setdiff(extract@mediator_predictors[[j]], c("(Intercept)", tx))
  })
  Dm_list <- lapply(cov_m_list, function(cm) {
    stats::model.matrix(.label_formula(cm, data = data), data)
  })
  Dy <- stats::model.matrix(.label_formula(c(tx, cov_y), data = data), data)

  fm_list <- lapply(seq_len(k), function(j) {
    stats::lm(.label_formula(c(tx, cov_m_list[[j]]), meds[j], data), data)
  })
  fy <- stats::lm(.label_formula(c(tx, meds, cov_y), out, data), data)

  cy <- stats::coef(fy)
  a_hat <- vapply(fm_list, function(fm) unname(stats::coef(fm)[tx]), numeric(1))
  b_hat <- vapply(meds, function(m) unname(cy[m]), numeric(1))
  Vm_hat <- vapply(fm_list, function(fm) stats::sigma(fm)^2, numeric(1))
  Vy_hat <- stats::sigma(fy)^2
  ll_free <- sum(vapply(
    fm_list, function(fm) as.numeric(stats::logLik(fm)), numeric(1)
  )) + as.numeric(stats::logLik(fy))

  # Delta-method SD of S = sum(a_j b_j), for the IE inversion search scale only
  # (independence approximation; the scale need not be exact).
  se_a <- vapply(seq_len(k), function(j) {
    summary(fm_list[[j]])$coefficients[tx, "Std. Error"]
  }, numeric(1))
  sy_co <- summary(fy)$coefficients
  se_b <- vapply(meds, function(m) sy_co[m, "Std. Error"], numeric(1))
  sd_ie <- sqrt(sum(b_hat^2 * se_a^2 + a_hat^2 * se_b^2))

  list(
    M = as.matrix(data[, meds, drop = FALSE]),
    Y = data[[out]], X = data[[tx]],
    Dm_list = Dm_list, Dy = Dy, n = nrow(data), k = k,
    # Precomputed QR of the FIXED design matrices: the constrained optimizers
    # only change the response (Y - M b, M_j - a_j X), never the design, so
    # decomposing once and reusing qr.resid avoids re-factorizing every nll call.
    qr_Dy = qr(Dy), qr_Dm_list = lapply(Dm_list, qr),
    delta = .contrast(x_ref, x_value),
    a_hat = a_hat, b_hat = b_hat, Vm_hat = Vm_hat, Vy_hat = Vy_hat,
    ll_free = ll_free, sd_ie = sd_ie, a_se = se_a, b_se = se_b
  )
}

#' Residual sum of squares against a precomputed QR decomposition.
#' @keywords internal
.qr_sse <- function(qr_obj, y) {
  sum(qr.resid(qr_obj, y)^2) # qr.resid is base, not stats
}

#' Joint Gaussian log-likelihood for the parallel free model at given params.
#'
#' Each mediator residual `M[,j] - a_j X` is OLS-profiled on `Dm_list[[j]]`;
#' the outcome residual `Y - M b` is OLS-profiled on `Dy`. Returns the summed
#' maximized log-likelihood for the supplied `(a, Vm, b, Vy)`.
#'
#' @keywords internal
.mbco_parallel_ll <- function(prep, a, Vm, b, Vy) {
  n <- prep$n
  ll <- 0
  for (j in seq_len(prep$k)) {
    sse_mj <- .qr_sse(prep$qr_Dm_list[[j]], prep$M[, j] - a[j] * prep$X)
    ll <- ll + .mbco_gll(sse_mj, Vm[j], n)
  }
  sse_y <- .qr_sse(prep$qr_Dy, prep$Y - as.numeric(prep$M %*% b))
  ll + .mbco_gll(sse_y, Vy, n)
}

#' MBCO confidence interval for parallel joint P_med (Gaussian).
#'
#' Likelihood-ratio inversion (Tofighi & Kelley, 2020) for the joint parallel estimand and for the total indirect
#' effect `sum(a*b)`. Each limit comes from a search that rules out every accepted value beyond it, or is withheld
#' (`.pl_limits()`, #248). The estimates use the residual variances of `lm()`, the limits those of maximum
#' likelihood. Gaussian outcome and mediators only.
#'
#' @keywords internal
.pmed_parallel_mbco <- function(extract, x_ref, x_value, ci_level = 0.95, ...) {
  if (!requireNamespace("nloptr", quietly = TRUE)) {
    stop("MBCO requires the nloptr package. Install nloptr before fitting.", call. = FALSE)
  }
  prep <- .mbco_prep_parallel(extract, x_ref, x_value)
  a <- prep$a_hat
  b <- prep$b_hat
  limits <- function(contrast = NULL) {
    .pl_limits(prep$X, prep$M, prep$Y, prep$Dm_list, prep$Dy, contrast = contrast, level = ci_level)
  }
  p <- limits(prep$delta)
  ie <- limits()

  PmedResult(
    estimate = .pmed_parallel_closed(a, b, sqrt(prep$Vm_hat), sqrt(prep$Vy_hat), prep$delta),
    ci_lower = p$bounds[["lower"]],
    ci_upper = p$bounds[["upper"]],
    ci_level = ci_level,
    method = "mbco",
    n_boot = NA_integer_,
    boot_estimates = numeric(0),
    ie_estimate = sum(a * b),
    ie_ci_lower = ie$bounds[["lower"]],
    ie_ci_upper = ie$bounds[["upper"]],
    ie_boot_estimates = numeric(0),
    x_ref = x_ref,
    x_value = x_value,
    source_extract = extract,
    # converged tracks the P_med interval only; the IE interval is reported
    # separately and may be missing alone.
    converged = p$verified,
    diagnostics = list(pmed = .pl_public(p), ie = .pl_public(ie))
  )
}
