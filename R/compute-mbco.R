#' Invert an LR test: find where excess(t) = LR(t) - crit crosses zero.
#'
#' Steps outward from `est` in increments of `step` until the statistic exceeds
#' the cutoff, then locates the crossing with uniroot (resolution-independent).
#' `domain = c(lo, hi)` bounds the search; an endpoint pinned at a bound means
#' the interval is open there. The step-out loop is sized to span the whole
#' domain (`max_k` steps), so a crossing anywhere in `[lo, hi]` is reached --
#' a fixed iteration cap could otherwise stop short of a wide domain and return
#' a non-root interior point.
#'
#' @return c(lower = ., upper = .)
#' @keywords internal
.mbco_invert <- function(est, excess, domain, step) {
  lo <- domain[1]
  hi <- domain[2]
  # Enough steps to walk from `est` to either bound (plus a margin), so the
  # `outer` clamp always reaches a bound before the loop is exhausted.
  max_k <- as.integer(ceiling((hi - lo) / step)) + 1L
  endpoint <- function(dir) {
    inner <- est
    for (k in seq_len(max_k)) {
      outer <- min(max(est + dir * step * k, lo), hi)
      if (excess(outer) > 0) {
        return(tryCatch(
          stats::uniroot(excess, sort(c(inner, outer)), tol = step / 100)$root,
          error = function(e) NA_real_
        ))
      }
      inner <- outer
      if (outer <= lo || outer >= hi) {
        return(outer)
      }
    }
    outer
  }
  c(lower = endpoint(-1), upper = endpoint(+1))
}

#' Gaussian exact-null union likelihood
#'
#' Maximize over both reduced models, a = 0 and b = 0, with ML variances.
#'
#' @return Maximized joint log-likelihood, or NA_real_ if the fit fails.
#' @keywords internal
.mbco_ll_null <- function(prep) {
  n <- prep$n
  sse_m_full <- .ols_sse(cbind(prep$Dm, X = prep$X), prep$M)
  sse_y_full <- .ols_sse(cbind(prep$Dy, M = prep$M), prep$Y)
  sse_m_a0 <- .ols_sse(prep$Dm, prep$M)
  sse_y_b0 <- .ols_sse(prep$Dy, prep$Y)
  a0 <- .mbco_gll(sse_m_a0, sse_m_a0 / n, n) +
    .mbco_gll(sse_y_full, sse_y_full / n, n)
  b0 <- .mbco_gll(sse_m_full, sse_m_full / n, n) +
    .mbco_gll(sse_y_b0, sse_y_b0 / n, n)
  if (!all(is.finite(c(a0, b0)))) return(NA_real_)
  max(a0, b0)
}

#' Branch likelihood-ratio statistics for H0: a = 0 and H0: b = 0
#'
#' Nested-model LR statistics with ML variances and the linear nuisance terms
#' profiled, matching `.mbco_ll_null()`. With an `X:M` term the outcome design
#' carries the interaction column centered at the held level h, so `b0` tests
#' `theta_M(h) = b + d * h = 0`, not `b = 0` (#192). When both are below the interval's
#' chi-square(1) cutoff, neither path is individually significant: the data sit
#' near the double null a = b = 0, where the profile LR at p* = 0.5 is the
#' minimum of these two statistics and the chi-square(1) interval is
#' conservative (coverage about 1 - alpha^2, 0.9975 at the 95% level).
#'
#' @return Named numeric vector `c(a0 = , b0 = )`.
#' @keywords internal
.mbco_branch_lr <- function(prep) {
  n <- prep$n
  gll <- function(sse) .mbco_gll(sse, sse / n, n)
  sse_m_full <- .ols_sse(cbind(prep$Dm, X = prep$X), prep$M)
  sse_y_full <- .ols_sse(cbind(prep$Dy, M = prep$M), prep$Y)
  c(a0 = 2 * (gll(sse_m_full) - gll(.ols_sse(prep$Dm, prep$M))),
    b0 = 2 * (gll(sse_y_full) - gll(.ols_sse(prep$Dy, prep$Y))))
}

#' Profile LR statistic for H0: P_med = p (single-mediator Gaussian MBCO)
#'
#' `-2 * (ll_constrained - ll_free)`; the quantity the interval inverts.
#' `NA` when the constrained profile fails. Used by the composite-null
#' calibration harness, which is kept in the research repository.
#' @keywords internal
.mbco_lr_at <- function(prep, p) {
  a_sign <- if (sign(prep$a_hat) == 0) 1 else sign(prep$a_hat)
  ll0 <- .mbco_ll_constrained_pmed(prep, stats::qnorm(p), a_sign)
  if (is.na(ll0)) NA_real_ else -2 * (ll0 - prep$ll_free)
}

#' Maximized log-likelihood under the constraint `a*b` = ie0
#'
#' The exact null is the union of a = 0 and b = 0. For nonzero targets,
#' pins b = ie0 / a and profiles linear nuisance terms by OLS. The interval comes from
#' `.mbco_ie_limits()`; this search is kept as a numerical comparison for the tests.
#' @keywords internal
.mbco_ll_constrained_ie <- function(prep, ie0) {
  if (ie0 == 0) return(.mbco_ll_null(prep))
  results <- lapply(c(-1, 1), function(sa) {
    nll <- function(p) {
      a <- sa * exp(p[1])
      b <- ie0 / a
      if (!all(is.finite(c(a, b))) || a == 0) return(1e100)
      sm <- .mbco_sse(prep$quad_m, a)
      sy <- .mbco_sse(prep$quad_y, b)
      ll <- .mbco_gll(sm, sm / prep$n, prep$n) +
        .mbco_gll(sy, sy / prep$n, prep$n)
      if (is.finite(ll)) -ll else 1e100
    }
    starts <- unique(log(c(max(abs(prep$a_hat), 0.1),
                          max(abs(ie0 / max(abs(prep$b_hat), 0.1)), 0.01), 1)))
    fits <- lapply(starts, function(st) .mbco_optim(st, nll))
    valid <- vapply(fits, function(o) !is.null(o) && o$convergence == 0 &&
      is.finite(o$value) && o$value < 1e99 &&
      -nll(o$par) <= prep$ll_free + 1e-6, logical(1))
    if (!any(valid)) return(NA_real_)
    max(vapply(fits[valid], function(o) -nll(o$par), numeric(1)))
  })
  values <- unlist(results)
  if (any(!is.finite(values))) NA_real_ else max(values)
}

#' MBCO Confidence Interval for P_med (Gaussian single-mediator model)
#'
#' Implements the Model-Based Constrained Optimization interval (Tofighi &
#' Kelley, 2020) by likelihood-ratio inversion. Gaussian outcome AND mediator
#' only; covariates in either equation are supported as profiled nuisance
#' parameters. Deterministic (no resampling).
#'
#' @keywords internal
.pmed_mbco <- function(extract, x_ref, x_value, ci_level = 0.95, ...) {
  if (!requireNamespace("nloptr", quietly = TRUE)) {
    stop("MBCO requires the nloptr package. Install nloptr before fitting.", call. = FALSE)
  }
  .mbco_fixed_path_stop(extract)
  prep <- .mbco_prep(extract, x_ref, x_value)

  # Use prep's own refit (a_hat, b_hat, Vm_hat, Vy_hat) for the point estimate
  # (with X:M, b_hat is theta_M(h) from the centered fit),
  # NOT extract@a_path / extract@b_path. The CI is inverted around prep$ll_free
  # (from the same lm refits), so centering the estimate on prep guarantees the
  # interval brackets it by construction -- immune to any divergence in how
  # extract@a_path / @b_path were populated (e.g. an SEM-sourced extract).
  a <- prep$a_hat
  b <- prep$b_hat
  delta <- prep$delta
  dhat <- a * delta * b / sqrt(2 * (b^2 * prep$Vm_hat + prep$Vy_hat))
  est <- as.numeric(stats::pnorm(dhat))
  ie_est <- a * b

  a_sign <- sign(a)
  if (a_sign == 0) a_sign <- 1
  crit <- stats::qchisq(ci_level, df = 1)
  excess_pmed <- function(ps) {
    ps <- min(max(ps, 1e-5), 1 - 1e-5)
    ll0 <- .mbco_ll_constrained_pmed(prep, stats::qnorm(ps), a_sign)
    if (is.na(ll0)) {
      return(NA_real_)
    } # failed profiling is not statistical rejection
    -2 * (ll0 - prep$ll_free) - crit
  }
  # Residuals at rounding level: neither likelihood interval means anything.
  unresolved <- .mbco_unresolved(prep, extract)
  pmed_scan <- if (unresolved) {
    .ie_result(reason = "residuals at rounding level (a perfect fit?)")
  } else {
    .mbco_invert_verified(est, excess_pmed, domain = c(1e-4, 1 - 1e-4), step = 0.01, anchors = 0.5)
  }
  ci <- pmed_scan$bounds
  # Composite-null diagnostic (Phase 8): the interval is conservative when
  # neither path is individually significant.
  if (!unresolved) {
    pmed_scan$branch_lr <- .mbco_branch_lr(prep)
    pmed_scan$near_double_null <- all(is.finite(pmed_scan$branch_lr)) &&
      all(pmed_scan$branch_lr < crit)
  }

  ie_scan <- if (unresolved) pmed_scan else .mbco_ie_limits(prep, crit)
  ie_ci <- ie_scan$bounds

  PmedResult(
    estimate = est,
    ci_lower = unname(ci["lower"]),
    ci_upper = unname(ci["upper"]),
    ci_level = ci_level,
    method = "mbco",
    n_boot = NA_integer_,
    boot_estimates = numeric(0),
    ie_estimate = ie_est,
    ie_ci_lower = unname(ie_ci["lower"]),
    ie_ci_upper = unname(ie_ci["upper"]),
    ie_boot_estimates = numeric(0),
    x_ref = x_ref,
    x_value = x_value,
    source_extract = extract,
    # converged tracks the P_med interval only; the IE interval is reported
    # separately and may be NA on a degenerate design.
    converged = pmed_scan$verified,
    diagnostics = list(pmed = pmed_scan, ie = ie_scan)
  )
}

#' Build design matrices and free-fit summaries for the MBCO optimization.
#'
#' `Dm` is the M-equation design (intercept plus mediator covariates) with the
#'   treatment term `a*X` removed; `Dy` is the Y-equation design (intercept,
#'   treatment, and outcome covariates) with the mediator term `b*M` removed.
#'
#' @keywords internal
.mbco_prep <- function(extract, x_ref, x_value) {
  if (!.is_gaussian(extract@family_m) || !.is_gaussian(extract@family_y)) {
    stop("method = \"mbco\" requires a Gaussian outcome and mediator. ",
      "Use method = \"parametric_bootstrap\" or \"nonparametric_bootstrap\" ",
      "for non-Gaussian models.",
      call. = FALSE
    )
  }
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
  med <- extract@mediator
  out <- extract@outcome

  # The designs come from the fitted model matrices (formula interface) or a
  # checked rebuild, never from coefficient names reused as variable names:
  # `g3B` or `poly(z, 2)1` are columns of a model matrix, not data columns.
  design <- .design_matrices(extract)
  # Extracts from SEM fits carry no intercept coefficients; the likelihood is
  # still that of the regressions with intercepts, as before.
  Dm_full <- .mbco_with_intercept(design$m)
  Dy_full <- .mbco_with_intercept(design$y)
  need <- list(
    list(Dm_full, tx, "mediator"), list(Dy_full, tx, "outcome"),
    list(Dy_full, med, "outcome")
  )
  for (nd in need) {
    if (!nd[[2]] %in% colnames(nd[[1]])) {
      stop("method = \"mbco\" needs the term `", nd[[2]], "` in the ", nd[[3]],
        " model.",
        call. = FALSE
      )
    }
  }
  M <- .mbco_response(data, med, "mediator")
  Y <- .mbco_response(data, out, "outcome")
  if (!isTRUE(all.equal(unname(Dy_full[, med]), M, tolerance = 1e-12))) {
    stop("method = \"mbco\" found that the mediator term in the outcome model ",
      "is not the mediator column `", med, "` of the data (a transformed ",
      "mediator?). Use another method.",
      call. = FALSE
    )
  }
  X <- unname(Dm_full[, tx])

  Dm <- Dm_full[, colnames(Dm_full) != tx, drop = FALSE]

  # Free fits (full M and Y equations) for warm starts, point estimates, scale.
  # Each must reproduce the extract's coefficients: if it does not, the rebuilt
  # design is a different model and no interval is returned for it. With an
  # X:M term the check runs on the uncentered design.
  n <- nrow(data)
  fm <- .mbco_free_fit(Dm_full, M, extract, "m_", "mediator", extract@sigma_m)
  fy <- .mbco_free_fit(Dy_full, Y, extract, "y_", "outcome", extract@sigma_y)
  # X:M (#192): center the interaction column at the held level h, so the M
  # coefficient of the outcome fit is theta_M(h) = b + d * h. Everything on the
  # outcome side (quad_y, the null and branch likelihoods, the IE constraint,
  # b_hat, se_b) comes from this design; the reparameterization leaves the
  # residuals, so rss and ll_free, unchanged.
  fy <- .mbco_center_xm(Dy_full, Y, extract, x_ref, x_value, fy)
  Dy_full <- fy$design
  Dy <- Dy_full[, colnames(Dy_full) != med, drop = FALSE]
  a_hat <- unname(fm$coef[tx])
  b_hat <- unname(fy$coef[med])
  se_a <- fm$se[[tx]]
  se_b <- fy$se[[med]]

  list(
    M = M, Y = Y, X = X,
    Dm = Dm, Dy = Dy, n = n,
    quad_m = .mbco_quadratic(Dm, M, X),
    quad_y = .mbco_quadratic(Dy, Y, M),
    delta = .contrast(x_ref, x_value),
    a_hat = a_hat, b_hat = b_hat,
    Vm_hat = fm$rss / n,
    Vy_hat = fy$rss / n,
    ll_free = .mbco_gll(fm$rss, fm$rss / n, n) + .mbco_gll(fy$rss, fy$rss / n, n),
    # delta-method SD of a*b (not used by the interval)
    sd_ie = sqrt(b_hat^2 * se_a^2 + a_hat^2 * se_b^2)
  )
}

#' Center the X:M column of the outcome design at the held level (#192)
#'
#' For an extract carrying the `probmed_xm` marker, replaces the interaction
#' column of `Dy_full` (checked to equal `X * M`) with `(X - h) * M`, where `h`
#' is the held level of this call's contrast, and refits by `lm.fit()` (the
#' reproducibility check of `.mbco_free_fit()` ran on the uncentered design and
#' would reject the changed M coefficient). The M coefficient is then
#' `theta_M(h)`, and `se` follows the same `chol2inv` path as `.mbco_free_fit()`.
#' Returns `fy` with `design = Dy_full` unchanged for an additive extract.
#' @keywords internal
.mbco_center_xm <- function(Dy_full, Y, extract, x_ref, x_value, fy) {
  marker <- attr(extract, "probmed_xm", exact = TRUE)
  if (is.null(marker)) return(c(fy, list(design = Dy_full)))
  tx <- extract@treatment
  med <- extract@mediator
  label <- marker$label
  if (!label %in% colnames(Dy_full) ||
      !isTRUE(all.equal(unname(Dy_full[, label]),
                        unname(Dy_full[, tx] * Dy_full[, med]), tolerance = 1e-12))) {
    stop("method = \"mbco\" found that the interaction column `", label,
      "` of the outcome design is not the product of `", tx, "` and `", med,
      "`.", call. = FALSE)
  }
  h <- .xm_level(extract, x_ref, x_value)
  Dy_full[, label] <- (Dy_full[, tx] - h) * Dy_full[, med]
  fit <- stats::lm.fit(Dy_full, Y)
  p <- ncol(Dy_full)
  if (fit$rank < p || !identical(as.integer(fit$qr$pivot), seq_len(p))) {
    stop("method = \"mbco\": the centered outcome design is rank deficient.",
      call. = FALSE)
  }
  rss <- sum(fit$residuals^2)
  vinv <- chol2inv(fit$qr$qr[seq_len(p), seq_len(p), drop = FALSE])
  se <- sqrt(rss / (nrow(Dy_full) - p) * diag(vinv))
  list(
    coef = stats::setNames(unname(fit$coefficients), colnames(Dy_full)), rss = rss,
    se = stats::setNames(se, colnames(Dy_full)), design = Dy_full
  )
}

#' Prepend an intercept column when the design has none
#' @keywords internal
.mbco_with_intercept <- function(D) {
  if ("(Intercept)" %in% colnames(D)) return(D)
  cbind("(Intercept)" = 1, D)
}

#' A numeric response column of the stored data, or an error naming it
#' @keywords internal
.mbco_response <- function(data, name, side) {
  v <- if (name %in% names(data)) data[[name]] else NULL
  if (!is.numeric(v)) {
    stop("method = \"mbco\" needs the ", side, " `", name, "` as a numeric ",
      "column of the stored data (a transformed response cannot be rebuilt).",
      call. = FALSE
    )
  }
  as.numeric(v)
}

#' Is a supplied residual SD one that an unweighted refit could have produced?
#'
#' An lm reports sqrt(rss / (n - p)), an ML fit sqrt(rss / n), and lavaan with
#' `likelihood = "wishart"` or `mimic = "EQS"` sqrt(rss / (n - 1)), so accept any variance from
#' rss / n to rss / (n - p) (this covers n - 1 whenever p >= 1), widened by a relative 1e-3 at
#' each end. lavaan `estimator = "GLS"` is not covered for a parallel fit: that model fixes the
#' mediator residual covariance at 0, so it is overidentified, its GLS mediator residual variances
#' absorb the sample residual correlation and can fall below rss / n, and the check can stop.
#' Used by the single-mediator MBCO refit and the parallel reproducibility check.
#'
#' @param sigma_given The extract's residual SD.
#' @param rss,n,p Residual sum of squares, rows and coefficients of the unweighted refit.
#' @return `TRUE` when the variance lies in the band, `FALSE` otherwise (also when
#'   `sigma_given` is not a single finite number).
#' @keywords internal
.resid_sd_in_band <- function(sigma_given, rss, n, p) {
  if (!(is.numeric(sigma_given) && length(sigma_given) == 1L && is.finite(sigma_given))) {
    return(FALSE)
  }
  v_lo <- rss / n * (1 - 1e-3)
  v_hi <- rss / (n - p) * (1 + 1e-3)
  sigma_given^2 >= v_lo && sigma_given^2 <= v_hi
}

#' OLS fit of `response` on a rebuilt design, checked against the extract
#'
#' Returns the coefficients, the residual sum of squares and coefficient
#' standard errors computed with n - p residual degrees of freedom. Stops when
#' the design is rank deficient, when a design column has no coefficient in the
#' extract (every column for stats-sourced extracts; the treatment and mediator
#' paths otherwise), or when the refit coefficients differ from the
#' extract's by more than 1e-6 (relative above 1) or the residual variance lies
#' outside the interval from rss / n to rss / (n - p), widened by a relative 1e-3.
#' @keywords internal
.mbco_free_fit <- function(D, response, extract, prefix, side, sigma_given) {
  fit <- stats::lm.fit(D, response)
  p <- ncol(D)
  if (fit$rank < p) {
    stop("method = \"mbco\": the rebuilt ", side, " design is rank deficient.",
      call. = FALSE
    )
  }
  key <- paste0(prefix, colnames(D))
  # Every column must have a coefficient in the extract, except that an
  # SEM-sourced extract names covariate paths its own way (`m~z`); there only
  # the treatment and mediator paths, which MBCO inverts, can be compared.
  strict <- is.character(extract@source_package) &&
    startsWith(extract@source_package, "stats")
  paths <- paste0(prefix, intersect(c(extract@treatment, extract@mediator), colnames(D)))
  absent <- setdiff(if (strict) key else paths, names(extract@estimates))
  if (length(absent)) {
    stop("method = \"mbco\" rebuilt the ", side, " design column(s) ",
      paste0("`", absent, "`", collapse = ", "),
      ", which the extract has no coefficient for.",
      call. = FALSE
    )
  }
  known <- key %in% names(extract@estimates)
  want <- unname(extract@estimates[key[known]])
  coefs <- unname(fit$coefficients)
  got <- coefs[known]
  key <- key[known]
  bad <- !is.finite(want) | abs(got - want) > 1e-6 * pmax(1, abs(want))
  if (any(bad)) {
    stop("method = \"mbco\" refits the ", side, " model from the stored data, ",
      "but the refit does not reproduce the extract's coefficient(s) ",
      paste0("`", key[bad], "`", collapse = ", "),
      " (case weights, a subset, another estimator, or a term that cannot be ",
      "rebuilt). Use another method.",
      call. = FALSE
    )
  }
  rss <- sum(fit$residuals^2)
  # Slopes alone do not fix the model: weights constant within the treatment
  # groups, or a constant weight, leave them unchanged and change the residual
  # SD. An lm reports sqrt(rss / (n - p)), an ML fit (lavaan) sqrt(rss / n), and
  # lavaan with likelihood = "wishart" or mimic = "EQS" sqrt(rss / (n - 1)), so
  # accept any variance in [rss / n, rss / (n - p)], widened by a relative 1e-3
  # at each end.
  if (!(is.numeric(sigma_given) && length(sigma_given) == 1L &&
        is.finite(sigma_given))) {
    stop("method = \"mbco\": the extract carries no residual SD for the ", side,
      " model, so the refit cannot be checked against it.",
      call. = FALSE
    )
  }
  if (!.resid_sd_in_band(sigma_given, rss, nrow(D), p)) {
    stop("method = \"mbco\" refits the ", side, " model from the stored data, ",
      "but the refit's residual SD (", format(sqrt(rss / (nrow(D) - p)), digits = 4),
      ") does not reproduce the extract's (", format(sigma_given, digits = 4),
      "): case weights or another estimator. Use another method.",
      call. = FALSE
    )
  }
  vinv <- chol2inv(fit$qr$qr[seq_len(p), seq_len(p), drop = FALSE])
  se <- sqrt(rss / (nrow(D) - p) * diag(vinv))
  list(
    coef = stats::setNames(coefs, colnames(D)), rss = rss,
    se = stats::setNames(se, colnames(D))
  )
}

#' Residual sum of squares of an OLS fit of y on design matrix D.
#' @keywords internal
.ols_sse <- function(D, y) {
  fit <- stats::lm.fit(D, y)
  sum(fit$residuals^2)
}

#' Gaussian profile log-likelihood given SSE, variance V, and n rows.
#' @keywords internal
.mbco_gll <- function(sse, V, n) {
  -n / 2 * log(2 * pi * V) - sse / (2 * V)
}

#' Maximized log-likelihood under the constraint P_med = pnorm(qstar).
#'
#' Profiles out intercepts, the direct effect, and covariate coefficients by OLS,
#' with both compatible coefficient signs explored. Positive Vm and Vy/b^2
#' coordinates enforce the original signed constraint; b is profiled by its
#' quadratic stationary equation. Two numerical coordinates remain.
#'
#' @return Maximized joint log-likelihood, or NA_real_ if the fit fails.
#' @keywords internal
.mbco_ll_constrained_pmed <- function(prep, qstar, a_sign) {
  # a_sign is retained for internal compatibility; both signs are now explored.
  .mbco_fit_pmed(prep, qstar)$ll
}

#' Are the residuals of either equation at the rounding level of its response?
#' @keywords internal
.mbco_unresolved <- function(prep, extract) {
  size <- vapply(c(extract@mediator, extract@outcome),
                 function(v) max(abs(as.numeric(extract@data[[v]])), na.rm = TRUE), numeric(1))
  !isTRUE(all(sqrt(c(prep$Vm_hat, prep$Vy_hat)) > 1e-12 * size))
}

#' Stop when an SEM fixes the a or the b path
#'
#' MBCO refits both equations with free paths, so its limits would belong to another model. The
#' refit check misses this when the free estimate happens to equal the fixed value. A fixed path
#' has sampling variance 0.
#' @keywords internal
.mbco_fixed_path_stop <- function(extract) {
  if (!.is_gaussian_sem(extract)) return(invisible(NULL))
  paths <- c("treatment to the mediator", "mediator to the outcome")
  names(paths) <- c(paste0("m_", extract@treatment), paste0("y_", extract@mediator))
  known <- intersect(names(paths), colnames(extract@vcov))
  fixed <- known[diag(extract@vcov[known, known, drop = FALSE]) %in% 0]
  if (length(fixed)) {
    stop("method = \"mbco\" estimates both paths, but this model fixes the path of the ",
         paste(paths[fixed], collapse = " and the path of the "),
         ". Use method = \"parametric_bootstrap\".", call. = FALSE)
  }
  invisible(NULL)
}
