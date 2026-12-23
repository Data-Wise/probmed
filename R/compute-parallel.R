#' Closed-form joint P_med for parallel mediators (Gaussian).
#'
#' For k parallel mediators with treatment fixed at the treated level for both
#' potential outcomes, `Y_t - Y_c ~ N(delta * sum(a*b), 2*sum(b^2*Vm) + 2*Vy)`,
#' so the joint P_med is `Phi(delta*sum(a*b) / sqrt(2*sum(b^2*Vm) + 2*Vy))`.
#' Recovers the single-mediator formula at k = 1.
#'
#' @param a_vec,b_vec Length-k path vectors (X -> Mj, Mj -> Y).
#' @param sigma_m_vec Length-k mediator residual SDs.
#' @param sigma_y Outcome residual SD (scalar).
#' @param delta Treatment contrast `x_value - x_ref`.
#' @return Scalar joint P_med in `[0, 1]`.
#' @keywords internal
.pmed_parallel_closed <- function(a_vec, b_vec, sigma_m_vec, sigma_y, delta) {
  num <- delta * sum(a_vec * b_vec)
  den <- sqrt(2 * sum(b_vec^2 * sigma_m_vec^2) + 2 * sigma_y^2)
  as.numeric(stats::pnorm(num / den))
}

#' Require a Gaussian parallel extract (finite residual SDs present).
#'
#' `ParallelMediationData` carries no `family_*` slots, so the Gaussian
#' indicator is "all `sigma_mediators` and `sigma_y` present and finite". A
#' non-Gaussian GLM fit leaves these NA/empty. Caveat: a lavaan-sourced extract
#' computes a residual SD for any variable under normal theory, so a binary /
#' ordinal mediator fit that way could slip past this heuristic -- callers must
#' ensure mediators and outcome are genuinely continuous-Gaussian. The durable
#' fix is family slots on the medfit ParallelMediationData container.
#'
#' @keywords internal
.pmed_parallel_require_gaussian <- function(extract) {
  sm <- extract@sigma_mediators
  sy <- extract@sigma_y
  ok <- !is.null(sm) && length(sm) > 0 && all(is.finite(sm)) &&
    !is.null(sy) && length(sy) > 0 && all(is.finite(sy))
  if (!ok) {
    stop("Parallel P_med currently supports a Gaussian outcome and mediators ",
      "only. This `ParallelMediationData` lacks finite residual SDs ",
      "(`sigma_mediators` / `sigma_y`), which indicates a non-Gaussian fit. ",
      "Non-Gaussian parallel mediation is blocked pending family slots in ",
      "medfit's ParallelMediationData.",
      call. = FALSE
    )
  }
  invisible(NULL)
}

#' Dispatch parallel (joint) P_med by inference method.
#'
#' @keywords internal
.pmed_compute_parallel <- function(extract, x_ref, x_value, method,
                                   n_boot, ci_level, seed, ...) {
  # One Gaussian-only check for every method, ahead of the reproducibility check (which reads
  # the residual SDs): a non-Gaussian fit must get the Gaussian-only message, not a refit error.
  .pmed_parallel_require_gaussian(extract)
  # A hand-built X*M covariate, before the checks that can stop or warn for another reason (#219).
  .product_column_stop(extract)
  # Checks that rebuild a design do not move the random-number stream (#223).
  if (method %in% c("nonparametric_bootstrap", "mbco")) {
    .with_preserved_rng(.pmed_parallel_require_reproducible(extract, method))
  }
  # Every method: the plug-in and the parametric bootstrap read stored coefficients, so a
  # weighted fit would otherwise pass unseen (#218).
  refit <- .parallel_refit_stop(.with_preserved_rng(.parallel_refit_agreement(extract)), extract)
  res <- switch(method,
    plugin = .pmed_parallel_plugin(
      extract, x_ref, x_value, ...
    ),
    parametric_bootstrap = .pmed_parallel_parametric_boot(
      extract, x_ref, x_value, n_boot, ci_level, seed, ...
    ),
    nonparametric_bootstrap = .pmed_parallel_nonparametric_boot(
      extract, x_ref, x_value, n_boot, ci_level, seed, ...
    ),
    # Deterministic, but it rebuilds the designs.
    mbco = .with_preserved_rng(.pmed_parallel_mbco(
      extract, x_ref, x_value, ci_level = ci_level, ...
    ))
  )
  res <- .with_preserved_rng(.pmed_parallel_residual_check(res, extract, x_ref, x_value))
  .parallel_refit_warn(refit)
  res@diagnostics <- c(res@diagnostics, list(
    refit_verified = refit$status, refit_reason = refit$reason
  ))
  res
}

#' Refit agreement check for parallel extracts (#218)
#'
#' A parallel extract is k single-mediator extracts that share one outcome equation, so each
#' mediator's view goes through `.refit_agreement()` (#209). A mismatch in any view outranks an
#' unverifiable one. The parametric bootstrap draws from the aliases `a{j}` and `b{j}`, so these
#' and their covariance block must equal the structural coefficients they copy.
#'
#' @param extract A `medfit::ParallelMediationData`.
#' @return A list with `status` (`TRUE` agrees, `FALSE` does not, `NA` cannot be checked) and
#'   `reason`.
#' @name parallel-refit-check
#' @keywords internal
.parallel_refit_agreement <- function(extract) {
  pkg <- extract@source_package
  if (!is.character(pkg) || length(pkg) != 1L || !startsWith(pkg, "stats") %in% TRUE) {
    return(list(status = NA, reason = paste0("extracts from \"", paste(pkg, collapse = ""),
                                             "\" are not checked")))
  }
  if (!is.data.frame(extract@data) || nrow(extract@data) == 0L) {
    return(list(status = NA, reason = "the extract stores no data"))
  }
  k <- length(extract@mediators)
  alias <- .pmed_parallel_coef_names(extract)
  alias <- c(alias$a, alias$b)
  source <- c(paste0("m", seq_len(k), "_", extract@treatment), paste0("y_", extract@mediators))
  est <- extract@estimates
  V <- extract@vcov
  unnamed <- list(status = NA, reason = paste0("the extract does not store named coefficients and ",
                                               "covariances for every equation"))
  if (is.null(names(est))) return(unnamed)
  # Every equation has at least one predictor, so an empty list means it was left out.
  preds <- c(extract@mediator_predictors, list(extract@outcome_predictors))
  if (any(lengths(preds) == 0L) || !all(vapply(preds, is.character, logical(1)))) {
    return(list(status = NA, reason = "the extract does not store the predictors of every equation"))
  }
  cov_missing <- FALSE
  # A missing alias has its own stop in the parametric bootstrap.
  if (all(c(alias, source) %in% names(est))) {
    bad <- alias[!(unname(est[alias]) == unname(est[source])) %in% TRUE]
    if (length(bad)) {
      if (is.na(est[[bad[1L]]])) {
        return(list(status = FALSE, reason = paste0("the `", bad[1L],
          "` estimate is missing (collinear predictors?)")))
      }
      return(list(status = FALSE, reason = paste0("the `", bad[1L],
        "` estimate differs from the coefficient it copies")))
    }
  }
  if (all(c(alias, source) %in% rownames(V)) && all(c(alias, source) %in% colnames(V))) {
    v_alias <- unname(V[alias, alias, drop = FALSE])
    v_source <- unname(V[source, source, drop = FALSE])
    # Scale each element by its own SDs: one large-scale mediator must not hide the others.
    sds <- sqrt(abs(diag(v_source)))
    # An element missing from both copies cannot be compared; from one copy only, it is an edit.
    gap <- !is.finite(v_source)
    same <- abs(v_alias - v_source) <= 1e-8 * outer(sds, sds)
    cov_missing <- any(gap)
    if (!identical(gap, !is.finite(v_alias)) || !all(same, na.rm = TRUE)) {
      return(list(status = FALSE, reason = paste0("the covariance of the `a` and `b` estimates ",
        "differs from that of the coefficients they copy")))
    }
  }
  prefixes <- c(paste0("m", seq_len(k), "_"), "y_")
  has_equation <- vapply(prefixes, function(p) any(startsWith(names(est), p)), logical(1))
  if (!all(has_equation) || !all(names(est) %in% rownames(V)) || !all(names(est) %in% colnames(V))) {
    return(unnamed)
  }
  checks <- lapply(seq_len(k), function(j) {
    chk <- .refit_agreement(.parallel_view(extract, j))
    if (!isTRUE(chk$status) && startsWith(chk$reason, "the mediator ")) {
      chk$reason <- paste0(chk$reason, " (mediator `", extract@mediators[j], "`)")
    }
    chk
  })
  for (chk in checks) if (isFALSE(chk$status)) return(chk[c("status", "reason")])
  for (chk in checks) if (is.na(chk$status)) return(chk[c("status", "reason")])
  if (cov_missing) {
    return(list(status = NA, reason = "covariances of the `a` and `b` estimates are missing"))
  }
  list(status = TRUE, reason = NA_character_)
}

#' @rdname parallel-refit-check
#' @param j Index of the mediator.
#' @keywords internal
.parallel_view <- function(extract, j) {
  prefix <- paste0("m", j, "_")
  all_nm <- names(extract@estimates)
  nm_m <- all_nm[startsWith(all_nm, prefix)]
  keep <- c(nm_m, all_nm[startsWith(all_nm, "y_")])
  nm <- c(paste0("m_", substring(nm_m, nchar(prefix) + 1L)), keep[-seq_along(nm_m)])
  medfit::MediationData(
    a_path = extract@a_paths[j], b_path = extract@b_paths[j], c_prime = extract@c_prime,
    estimates = stats::setNames(extract@estimates[keep], nm),
    vcov = `dimnames<-`(extract@vcov[keep, keep, drop = FALSE], list(nm, nm)),
    sigma_m = extract@sigma_mediators[j], sigma_y = extract@sigma_y,
    family_m = stats::gaussian(), family_y = stats::gaussian(),
    treatment = extract@treatment, mediator = extract@mediators[j], outcome = extract@outcome,
    mediator_predictors = extract@mediator_predictors[[j]],
    outcome_predictors = extract@outcome_predictors,
    # The check reads neither `n_obs` nor `converged`, which a hand-built extract may lack.
    data = extract@data, n_obs = nrow(extract@data), converged = TRUE,
    source_package = extract@source_package
  )
}

#' @rdname parallel-refit-check
#' @param check The list from `.parallel_refit_agreement()`.
#' @keywords internal
.parallel_refit_stop <- function(check, extract) {
  if (isFALSE(check$status)) {
    stop("pmed() cannot use this parallel extract: ", check$reason, ". An unweighted refit of the ",
         "stored data does not reproduce it (weights, an offset, a `subset`, models fitted to ",
         "different rows, non-default contrasts, a transformed response such as log(Y), a function ",
         "such as log() redefined when the model was fitted, or an edited extract?). Weighted P_med ",
         "is not supported; refit every model with lm() without weights on the same complete rows, ",
         "with a transformed response stored as its own column of `data` (GitHub #218).",
         .refit_name_hint(extract, check$reason), call. = FALSE)
  }
  invisible(check)
}

#' @rdname parallel-refit-check
#' @keywords internal
.parallel_refit_warn <- function(check) {
  if (is.na(check$status)) {
    warning("pmed() could not check this parallel extract for weights or an offset: ",
            check$reason, ". The estimate assumes unweighted fits without offsets (GitHub #218).",
            call. = FALSE)
  }
  invisible(check)
}

#' Refit the parallel models from `extract@data` as the bootstrap and MBCO do.
#'
#' @return A list with `m` (mediator fits) and `y` (outcome fit), or an error string.
#' @keywords internal
.pmed_parallel_refit <- function(extract) {
  data <- extract@data
  meds <- extract@mediators
  k <- length(meds)
  tryCatch({
    m <- lapply(seq_len(k), function(j) {
      preds <- setdiff(extract@mediator_predictors[[j]], "(Intercept)")
      if (length(preds) == 0L) preds <- "1"
      stats::lm(stats::reformulate(preds, response = meds[j]), data)
    })
    preds_y <- setdiff(extract@outcome_predictors, "(Intercept)")
    if (length(preds_y) == 0L) preds_y <- "1"
    list(m = m, y = stats::lm(stats::reformulate(preds_y, response = extract@outcome), data))
  }, error = function(e) conditionMessage(e))
}

#' Require that refitting from `extract@data` reproduces the supplied fit.
#'
#' The nonparametric bootstrap and MBCO rebuild unweighted least-squares models with
#' intercepts from the data. A fit that used weights, no intercept, another estimator, or
#' predictors that cannot be rebuilt from the data would otherwise get intervals for a
#' different model. MBCO always puts the treatment in the outcome model, so it also needs
#' the treatment among the supplied outcome predictors.
#'
#' @keywords internal
.pmed_parallel_require_reproducible <- function(extract, method) {
  if (is.null(extract@data)) return(invisible(NULL))  # the caller reports missing data
  tx <- extract@treatment
  what <- if (method == "mbco") "MBCO" else "the nonparametric bootstrap"
  if (method == "mbco" && !tx %in% extract@outcome_predictors) {
    stop("MBCO fits the treatment in the outcome model, but the supplied outcome model has no ",
         "treatment term (`", tx, "`), so it would refit a different model. Use another method.",
         call. = FALSE)
  }
  fits <- .pmed_parallel_refit(extract)
  if (is.character(fits)) {
    stop("Cannot rebuild the parallel models from `extract@data` for ", what, " (", fits,
         "). The fit's predictors must be columns of the data.", call. = FALSE)
  }
  meds <- extract@mediators
  a_re <- vapply(fits$m, function(fm) unname(stats::coef(fm)[tx]), numeric(1))
  b_re <- vapply(meds, function(m) unname(stats::coef(fits$y)[m]), numeric(1))
  given <- c(extract@a_paths, extract@b_paths)
  refit <- c(a_re, b_re)
  # Per-path relative tolerance with a floor at 1e-3 of the path's natural scale (outcome
  # units per mediator unit for b, mediator units per treatment unit for a), so the check
  # does not depend on the measurement units of any variable.
  data <- extract@data
  sd_col <- function(v) stats::sd(data[[v]], na.rm = TRUE)
  scale <- c(vapply(meds, function(m) sd_col(m) / sd_col(tx), numeric(1)),
             vapply(meds, function(m) sd_col(extract@outcome) / sd_col(m), numeric(1)))
  tol <- 1e-4 * pmax(abs(given), abs(refit), 1e-3 * scale, na.rm = TRUE)
  # The residual SDs must match too: slopes alone do not fix the model, because a changed
  # outcome scale (or weights constant within treatment groups) leaves OLS slopes untouched
  # while changing the residual variance the estimand uses. Accept any variance in
  # [RSS / n, RSS / (n - p)] widened by a relative 1e-3, as the single-mediator MBCO refit does:
  # that covers the lm (n - p), lavaan ML (n) and lavaan Wishart and EQS (n - 1) conventions. A
  # lavaan GLS parallel fit (overidentified: the residual covariance is fixed at 0) can fall
  # outside it and stop.
  sigma_ok <- function(given_sd, fit) {
    .resid_sd_in_band(given_sd, stats::deviance(fit), stats::nobs(fit), length(stats::coef(fit)))
  }
  sigma_match <- all(vapply(seq_along(meds), function(j) sigma_ok(extract@sigma_mediators[j], fits$m[[j]]), logical(1))) &&
    sigma_ok(extract@sigma_y, fits$y)
  slopes_ok <- !anyNA(refit) && all(abs(refit - given) <= tol)
  if (!slopes_ok || !sigma_match) {
    # The slopes match but a residual SD does not: name the known cause of that pattern.
    hint <- if (slopes_ok) {
      paste0(" The a and b paths match but a residual SD lies outside the accepted band; this is the ",
             "pattern of a lavaan `estimator = \"GLS\"` parallel fit (its mediator residual variances ",
             "absorb the sample residual correlation) or of weights that are constant within treatment groups.")
    } else {
      ""
    }
    stop("Refitting unweighted least-squares models from `extract@data` does not reproduce the ",
         "supplied a and b paths and residual SDs, so ", what, " would give intervals for a different model ",
         "(for example the fit used weights, no intercept, another estimator or a function such as ",
         "log() redefined when the model was fitted).", hint, .refit_name_hint(extract),
         # Name the other methods only when they accept this fit (#218).
         if (!isFALSE(.parallel_refit_agreement(extract)$status)) {
           " Use method = \"plugin\" or \"parametric_bootstrap\" for this fit."
         }, call. = FALSE)
  }
  invisible(NULL)
}

#' Check the independence of the mediator residuals that the parallel kernel assumes.
#'
#' The closed form uses only the marginal mediator SDs, so correlated mediator residuals
#' make it describe a different joint distribution. When `extract@data` can be refit, the
#' residual correlation is measured, the full-covariance plugin probability is computed, and
#' a warning is raised if the two differ by more than 0.01. The result is recorded in
#' `@diagnostics$parallel`. Without data, or when the mediator models cannot be rebuilt from
#' the data (a factor covariate, `poly()`), the check cannot run: the diagnostics then say
#' `residual_correlation_checked = FALSE` with the reason. The same holds when the rebuilt
#' mediator models do not reproduce the extract's a paths (GitHub #210).
#'
#' @keywords internal
.pmed_parallel_residual_check <- function(res, extract, x_ref, x_value) {
  k <- length(extract@mediators)
  if (k < 2L) return(res)
  unchecked <- function(reason) {
    res@diagnostics <- c(res@diagnostics, list(parallel = list(
      residual_correlation_checked = FALSE, reason = reason
    )))
    res
  }
  if (is.null(extract@data)) return(unchecked("no data in the extract"))
  # Only the mediator models are rebuilt: the outcome model plays no part in the correlation,
  # and an outcome-only factor must not disable the check.
  fits <- tryCatch(
    lapply(seq_len(k), function(j) {
      preds <- setdiff(extract@mediator_predictors[[j]], "(Intercept)")
      if (length(preds) == 0L) preds <- "1"
      stats::lm(stats::reformulate(preds, response = extract@mediators[j]), extract@data)
    }),
    error = function(e) NULL
  )
  if (is.null(fits)) {
    return(unchecked("the mediator models could not be rebuilt from the data"))
  }
  # The rebuilt mediator models must be the fitted ones (GitHub #210: a function such as log()
  # redefined when the model was fitted gives a different design). Compare the a paths with the
  # tolerance of the reproducibility check; the residual SDs are not compared, so a lavaan GLS fit,
  # whose slopes match OLS, keeps the check.
  tx <- extract@treatment
  a_re <- vapply(fits, function(fm) unname(stats::coef(fm)[tx]), numeric(1))
  sd_col <- function(v) stats::sd(extract@data[[v]], na.rm = TRUE)
  scale_a <- vapply(extract@mediators, function(m) sd_col(m) / sd_col(tx), numeric(1))
  tol_a <- 1e-4 * pmax(abs(extract@a_paths), abs(a_re), 1e-3 * scale_a, na.rm = TRUE)
  if (anyNA(a_re) || any(abs(a_re - extract@a_paths) > tol_a)) {
    return(unchecked("the mediator models rebuilt from the data do not reproduce the extract's a paths"))
  }
  # Rows dropped by na.omit differ by model; align on the rows every model kept.
  resid_list <- lapply(fits, stats::residuals)
  rows <- Reduce(intersect, lapply(resid_list, names))
  if (length(rows) < 3L) return(unchecked("too few complete rows to correlate the mediator residuals"))
  resid_m <- vapply(resid_list, function(r) unname(r[rows]), numeric(length(rows)))
  r <- suppressWarnings(stats::cor(resid_m))
  max_r <- if (is.matrix(r)) max(abs(r[upper.tri(r)])) else NA_real_
  if (!is.finite(max_r)) return(unchecked("the mediator residual correlation is undefined"))
  a <- extract@a_paths
  b <- extract@b_paths
  sm <- extract@sigma_mediators
  sigma <- outer(sm, sm) * r
  delta <- x_value - x_ref
  p_full <- as.numeric(stats::pnorm(
    delta * sum(a * b) / sqrt(2 * as.numeric(t(b) %*% sigma %*% b) + 2 * extract@sigma_y^2)
  ))
  p_indep <- .pmed_parallel_closed(a, b, sm, extract@sigma_y, delta)
  res@diagnostics <- c(res@diagnostics, list(parallel = list(
    residual_correlation_checked = TRUE,
    max_abs_residual_correlation = max_r,
    estimate_with_residual_correlation = p_full,
    estimate_independent_residuals = p_indep
  )))
  if (is.finite(p_full) && abs(p_full - p_indep) > 0.01) {
    cond <- structure(
      class = c("probmed_parallel_correlated_residuals", "warning", "condition"),
      list(
        message = sprintf(paste0(
          "Mediator residuals are correlated (largest |r| = %.2f). The parallel estimate ",
          "assumes independent mediator residuals; with the observed correlation the plugin ",
          "P_med would be %.3f instead of %.3f. See `@diagnostics$parallel`."
        ), max_r, p_full, p_indep),
        call = NULL
      )
    )
    warning(cond)
  }
  res
}

#' Plugin (point estimate only) for parallel joint P_med.
#'
#' @keywords internal
.pmed_parallel_plugin <- function(extract, x_ref, x_value, ...) {
  a_vec <- extract@a_paths
  b_vec <- extract@b_paths
  delta <- x_value - x_ref
  est <- .pmed_parallel_closed(
    a_vec, b_vec, extract@sigma_mediators, extract@sigma_y, delta
  )
  ie_est <- sum(a_vec * b_vec)

  PmedResult(
    estimate = est,
    ci_lower = NA_real_,
    ci_upper = NA_real_,
    ci_level = NA_real_,
    method = "plugin",
    n_boot = NA_integer_,
    boot_estimates = numeric(0),
    ie_estimate = ie_est,
    ie_ci_lower = NA_real_,
    ie_ci_upper = NA_real_,
    ie_boot_estimates = numeric(0),
    x_ref = x_ref,
    x_value = x_value,
    source_extract = extract,
    converged = TRUE
  )
}

#' Names of the structural coefficients (a_j, b_j) in the parallel estimates
#' vector / vcov. Uses the structural aliases `a{j}` / `b{j}`, which BOTH the
#' lm/glm and lavaan medfit extractors expose (with full vcov rows) -- unlike the
#' source-specific `m{j}_<tx>` / `y_<mediator_j>` names, which exist only in the
#' lm/glm extractor and would break the parametric bootstrap on a lavaan extract.
#'
#' @keywords internal
.pmed_parallel_coef_names <- function(extract) {
  k <- length(extract@mediators)
  list(
    a = paste0("a", seq_len(k)),
    b = paste0("b", seq_len(k))
  )
}

#' Parametric bootstrap for parallel joint P_med.
#'
#' Draws the structural coefficient block `(a_1..a_k, b_1..b_k)` from
#' `N(estimates, vcov)` (residual SDs held fixed, as in the single-mediator
#' parametric bootstrap) and evaluates the closed-form kernel per draw.
#'
#' @keywords internal
.pmed_parallel_parametric_boot <- function(extract, x_ref, x_value,
                                           n_boot, ci_level, seed, ...) {
  if (!is.null(seed)) set.seed(seed)
  if (!requireNamespace("MASS", quietly = TRUE)) {
    stop("Package 'MASS' needed for parametric bootstrap. ",
      "Install with: install.packages('MASS')",
      call. = FALSE
    )
  }

  nm <- .pmed_parallel_coef_names(extract)
  all_nm <- c(nm$a, nm$b)
  missing <- setdiff(all_nm, rownames(extract@vcov))
  if (length(missing)) {
    stop("Parallel parametric bootstrap: structural coefficients not found in ",
      "the extract's vcov: ", paste(missing, collapse = ", "), ". ",
      "Use method = \"nonparametric_bootstrap\" or \"mbco\".",
      call. = FALSE
    )
  }
  mu <- extract@estimates[all_nm]
  Sigma <- extract@vcov[all_nm, all_nm, drop = FALSE]

  theta <- MASS::mvrnorm(n = n_boot, mu = mu, Sigma = Sigma)
  if (n_boot == 1L) {
    theta <- matrix(theta, nrow = 1L, dimnames = list(NULL, all_nm))
  }

  sm <- extract@sigma_mediators
  sy <- extract@sigma_y
  delta <- x_value - x_ref

  boot_estimates <- rep(NA_real_, n_boot)
  ie_boot_estimates <- rep(NA_real_, n_boot)
  reasons <- rep("ok", n_boot)
  for (i in seq_len(n_boot)) {
    a_vec <- theta[i, nm$a]
    b_vec <- theta[i, nm$b]
    est <- .pmed_parallel_closed(a_vec, b_vec, sm, sy, delta)
    ie <- sum(a_vec * b_vec)
    if (!is.finite(est) || !is.finite(ie)) {
      reasons[i] <- "nonfinite"
      next
    }
    boot_estimates[i] <- est
    ie_boot_estimates[i] <- ie
  }

  .pmed_parallel_boot_result(
    boot_estimates, ie_boot_estimates, reasons, ci_level, n_boot,
    "parametric_bootstrap", x_ref, x_value, extract
  )
}

#' Nonparametric bootstrap for parallel joint P_med.
#'
#' Resamples rows, refits the k mediator models and the outcome model, and
#' evaluates the closed-form kernel per resample.
#'
#' @keywords internal
.pmed_parallel_nonparametric_boot <- function(extract, x_ref, x_value,
                                              n_boot, ci_level, seed, ...) {
  if (!is.null(seed)) set.seed(seed)

  data <- extract@data
  if (is.null(data)) {
    stop("Data is required for nonparametric bootstrap.", call. = FALSE)
  }
  n <- nrow(data)
  tx <- extract@treatment
  meds <- extract@mediators
  out <- extract@outcome
  k <- length(meds)

  med_forms <- lapply(seq_len(k), function(j) {
    preds <- setdiff(extract@mediator_predictors[[j]], "(Intercept)")
    if (length(preds) == 0L) preds <- "1"
    stats::reformulate(preds, response = meds[j])
  })
  preds_y <- setdiff(extract@outcome_predictors, "(Intercept)")
  if (length(preds_y) == 0L) preds_y <- "1"
  form_y <- stats::reformulate(preds_y, response = out)

  delta <- x_value - x_ref
  boot_estimates <- rep(NA_real_, n_boot)
  ie_boot_estimates <- rep(NA_real_, n_boot)
  reasons <- rep("ok", n_boot)
  for (i in seq_len(n_boot)) {
    idx <- sample.int(n, n, replace = TRUE)
    bd <- data[idx, , drop = FALSE]
    fits <- tryCatch(
      list(m = lapply(med_forms, function(f) stats::lm(f, bd)),
           y = stats::lm(form_y, bd)),
      error = function(e) NULL
    )
    if (is.null(fits)) {
      reasons[i] <- "fit_error"
      next
    }
    cy <- stats::coef(fits$y)
    a_vec <- vapply(fits$m, function(fm) unname(stats::coef(fm)[tx]), numeric(1))
    b_vec <- vapply(meds, function(m) unname(cy[m]), numeric(1))
    # An aliased treatment or mediator coefficient is NA: the resample lost the
    # variation the estimand needs (for example, no treated row survived).
    # Any aliased coefficient (a collinear covariate too) means the resample no
    # longer identifies the requested adjustment model.
    if (anyNA(c(a_vec, b_vec)) ||
        anyNA(unlist(lapply(c(fits$m, list(fits$y)), stats::coef)))) {
      reasons[i] <- "rank_loss"
      next
    }
    sm_vec <- vapply(fits$m, function(fm) stats::sigma(fm), numeric(1))
    sy_b <- stats::sigma(fits$y)
    est <- .pmed_parallel_closed(a_vec, b_vec, sm_vec, sy_b, delta)
    ie <- sum(a_vec * b_vec)
    if (!is.finite(est) || !is.finite(ie) || any(sm_vec <= 0) || sy_b <= 0) {
      reasons[i] <- "nonfinite"
      next
    }
    boot_estimates[i] <- est
    ie_boot_estimates[i] <- ie
  }

  .pmed_parallel_boot_result(
    boot_estimates, ie_boot_estimates, reasons, ci_level, n_boot,
    "nonparametric_bootstrap", x_ref, x_value, extract
  )
}

#' Assemble a bootstrap `PmedResult` (shared by both parallel bootstraps).
#'
#' Follows the single-mediator completion rule: a draw is valid when its fits
#' and estimates are finite, and the percentile interval is reported only when
#' at least 99% of the requested draws are valid. Otherwise the bounds are `NA`,
#' `converged` is `FALSE`, and the point estimate is the plugin value, because
#' failed resamples can select a biased subset of the draws. `reasons` holds
#' one of `"ok"`, `"fit_error"`, `"rank_loss"` or `"nonfinite"` per draw.
#'
#' @keywords internal
.pmed_parallel_boot_result <- function(boot_estimates, ie_boot_estimates,
                                       reasons, ci_level, n_boot, method,
                                       x_ref, x_value, extract) {
  valid <- reasons == "ok"
  n_valid <- sum(valid)
  if (n_valid == 0L) {
    stop(method, " produced no valid draws out of ", n_boot, " (failures: ",
         paste(names(table(reasons)), table(reasons), sep = " = ", collapse = ", "),
         "); the design cannot be bootstrapped.", call. = FALSE)
  }
  complete <- n_valid >= ceiling(0.99 * n_boot)
  alpha <- 1 - ci_level
  probs <- c(alpha / 2, 1 - alpha / 2)
  if (complete) {
    ci <- stats::quantile(boot_estimates[valid], probs = probs, names = FALSE)
    ie_ci <- stats::quantile(ie_boot_estimates[valid], probs = probs, names = FALSE)
    estimate <- mean(boot_estimates[valid])
    ie_estimate <- mean(ie_boot_estimates[valid])
    status <- "ok"
    endpoint_status <- c(lower = "percentile", upper = "percentile")
  } else {
    ci <- ie_ci <- c(NA_real_, NA_real_)
    plug <- .pmed_parallel_plugin(extract, x_ref, x_value)
    estimate <- plug@estimate
    ie_estimate <- plug@ie_estimate
    status <- "bootstrap_incomplete"
    endpoint_status <- c(lower = "failed", upper = "failed")
  }
  point_method <- if (complete) "bootstrap" else "plugin"
  failures <- table(factor(reasons[!valid],
    levels = c("fit_error", "rank_loss", "nonfinite")))

  PmedResult(
    estimate = estimate,
    ci_lower = ci[1],
    ci_upper = ci[2],
    ci_level = ci_level,
    method = method,
    n_boot = as.integer(n_boot),
    boot_estimates = boot_estimates,
    ie_estimate = ie_estimate,
    ie_ci_lower = ie_ci[1],
    ie_ci_upper = ie_ci[2],
    ie_boot_estimates = ie_boot_estimates,
    x_ref = x_ref,
    x_value = x_value,
    source_extract = extract,
    converged = complete,
    diagnostics = list(
      interval_status = status,
      endpoint_status = endpoint_status,
      n_requested = as.integer(n_boot),
      n_valid = as.integer(n_valid),
      completion_rule = 0.99,
      failures = stats::setNames(as.integer(failures), names(failures)),
      point_method = point_method
    )
  )
}
