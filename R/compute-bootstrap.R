#' Covariance matrix of an extract, in the order of its estimates
#'
#' `MASS::mvrnorm()` pairs the two by position. Extracts made by medfit have one order; an edited
#' extract may not. An unnamed matrix is used as it is.
#' @keywords internal
.vcov_in_order <- function(extract) {
  v <- extract@vcov
  nm <- names(extract@estimates)
  if (is.null(dimnames(v))) return(v)
  if (!setequal(rownames(v), nm) || !setequal(colnames(v), nm)) {
    stop("The extract's covariance matrix must have the names of its estimates.", call. = FALSE)
  }
  v[nm, nm, drop = FALSE]
}

# Ends the message of a covariance matrix that cannot be one.
.dependence_hint <- paste0(". The likely cause is predictors that are nearly dependent: remove a predictor that ",
                           "repeats another, or center them.")

#' Correlation matrix of coefficients, and their standard errors
#'
#' A standard error of 0 divides by 1. `outer(se, se)` could overflow, so rows and columns are divided in turn.
#' @keywords internal
.coef_correlation <- function(Sigma) {
  v <- diag(Sigma)
  if (any(v < 0, na.rm = TRUE)) stop("'Sigma' is not positive definite", .dependence_hint, call. = FALSE)
  se <- sqrt(v)
  se[which(se == 0)] <- 1
  list(R = t(t(Sigma / se) / se), se = unname(se), fixed = which(unname(v) == 0))
}

#' Draw coefficients from their normal distribution, on a common scale
#'
#' `MASS::mvrnorm()` has a rounding error relative to the largest variance, so on the unscaled matrix it loses
#' the small ones when the standard errors are very different. It draws from the correlation matrix instead, with
#' the same number of random numbers.
#' @return An n by p matrix with the names of `mu`.
#' @keywords internal
.draw_coefs <- function(n, mu, Sigma) {
  scaled <- .coef_correlation(Sigma)
  z <- tryCatch(MASS::mvrnorm(n, numeric(length(mu)), scaled$R), error = function(e) {
    stop(conditionMessage(e), .dependence_hint, call. = FALSE)
  })
  z <- matrix(z, nrow = n)
  z[, scaled$fixed] <- 0
  draws <- t(unname(mu) + scaled$se * t(z))
  dimnames(draws) <- list(NULL, names(mu))
  draws
}

#' Has the covariance matrix lost the digits that the parametric bootstrap needs?
#'
#' A binary model needs the linear predictors, and a model with `X:M` needs the mediator's slope at a treatment
#' level, `b + d * h`. With nearly dependent predictors or a mean far from 0 the matrix has lost both. Other
#' Gaussian models need only the paths, which stay right. The limit is on the smallest eigenvalue, relative to the
#' largest, of the correlation matrix of each equation's coefficients; around it, the draws from the matrix and the
#' draws from the design are both right (tasks/SPEC-dependent-predictors-2026-12-29.md).
#' @keywords internal
.covariance_unusable <- function(extract) {
  additive <- is.null(attr(extract, "probmed_xm", exact = TRUE))
  if (additive && .is_gaussian(extract@family_m) && .is_gaussian(extract@family_y)) return(FALSE)
  v <- .vcov_in_order(extract)
  for (prefix in c("m_", "y_")) {
    keep <- which(startsWith(names(extract@estimates), prefix) & diag(v) != 0)
    if (length(keep) < 2L) next
    R <- .coef_correlation(v[keep, keep, drop = FALSE])$R
    ev <- eigen(R, symmetric = TRUE, only.values = TRUE)$values
    if (min(ev) < 1e-14 * max(ev)) return(TRUE)
  }
  FALSE
}

#' Stop when the design may not replace the covariance matrix
#'
#' The draws from the design ignore the extract's matrix. That is right only when it is the plain model-based one:
#' a robust or edited matrix must not be dropped without a word.
#' @keywords internal
.dependent_predictors_stop <- function(extract) {
  check <- .with_preserved_rng(.refit_agreement(extract, strict = TRUE))
  if (isTRUE(check$status) && isTRUE(check$vcov_agrees)) {
    # Two separate fits have exactly none; next to the standard error of an intercept far from the data a real one
    # would look small.
    nm <- names(extract@estimates)
    between <- .vcov_in_order(extract)[startsWith(nm, "m_"), startsWith(nm, "y_")]
    if (all(between == 0)) return(invisible(NULL))
    check$reason <- "the covariance matrix has a nonzero cross-equation block"
  }
  stop(structure(class = c("probmed_dependent_covariates", "error", "condition"), list(
    message = paste0(
      "pmed() stopped: the predictors of this model are so nearly dependent, or so far from 0, that its ",
      "covariance matrix is not accurate enough for the parametric bootstrap, and pmed() cannot confirm that it ",
      "is the model's own (", check$reason, "). Center them (for example, days since the start of the study) ",
      "before forming squares, or remove a predictor that repeats another."
    ),
    call = NULL
  )))
}

#' Upper triangular factor `R` of a weighted design, with `R'R = X'WX` and a positive diagonal
#'
#' The positive diagonal makes `R` unique, so the draws do not depend on the sign that a QR routine picks.
#' @keywords internal
.design_factor <- function(X, w) {
  # tol = 0: no column is moved or dropped.
  R <- qr.R(qr(sqrt(w) * X, tol = 0))
  R * ifelse(diag(R) < 0, -1, 1)
}

#' Draw coefficients from their normal distribution, through the weighted design
#'
#' Each equation's coefficients are `estimate + R^-1 z`, with `R'R` the information matrix at the estimates. This has
#' the distribution of `.draw_coefs()`, but it keeps the linear predictors when the covariance matrix has lost them.
#' @return An n by p matrix with the names of the estimates.
#' @keywords internal
.draw_from_design <- function(n, extract) {
  design <- .design_matrices(extract)
  co <- .split_coefs(extract@estimates, design)
  one <- function(X, beta, family, sigma, response) {
    # The rows that were fitted, as in `.refit_equation()`.
    X <- X[stats::complete.cases(X) & !is.na(extract@data[[response]]), , drop = FALSE]
    gaussian <- .is_gaussian(family)
    w <- if (gaussian) {
      rep(1, nrow(X))
    } else {
      eta <- drop(X %*% beta)
      family$mu.eta(eta)^2 / family$variance(family$linkinv(eta))
    }
    size <- .column_length(X, w)
    R <- .design_factor(sweep(X, 2L, size, "/"), w)
    z <- matrix(stats::rnorm(n * ncol(X)), ncol(X))
    t(beta + (if (gaussian) sigma else 1) * backsolve(R, z) / size)
  }
  m <- one(design$m, co$m, extract@family_m, extract@sigma_m, extract@mediator)
  y <- one(design$y, co$y, extract@family_y, extract@sigma_y, extract@outcome)
  colnames(m) <- paste0("m_", colnames(design$m))
  colnames(y) <- paste0("y_", colnames(design$y))
  # medfit repeats the paths under these names.
  paths <- c(a = paste0("m_", extract@treatment), b = paste0("y_", extract@mediator),
             c_prime = paste0("y_", extract@treatment))
  draws <- cbind(m, y)
  from <- names(extract@estimates)
  from[from %in% names(paths)] <- paths[from[from %in% names(paths)]]
  draws <- draws[, from, drop = FALSE]
  colnames(draws) <- names(extract@estimates)
  draws
}

#' Parametric Bootstrap for P_med
#'
#' @keywords internal
.pmed_parametric_boot <- function(extract, x_ref, x_value, n_boot, ci_level, seed,
                                  n_sim = 10000, evaluator = "exact", ...) {
  from_design <- .covariance_unusable(extract)
  if (from_design) .dependent_predictors_stop(extract)
  if (!is.null(seed)) set.seed(seed)

  # Sample from multivariate normal
  if (!requireNamespace("MASS", quietly = TRUE)) {
    stop("Package 'MASS' needed for parametric bootstrap. Install with: install.packages('MASS')")
  }

  theta_star <- if (from_design) {
    .draw_from_design(n_boot, extract)
  } else {
    .draw_coefs(n_boot, extract@estimates, .vcov_in_order(extract))
  }

  # Resolve coefficient columns BY NAME. medfit names the joint estimate vector
  # m_<pred> / y_<pred> (see extract_mediation), so these are unambiguous and
  # robust to column ordering (positional indexing previously selected the
  # intercepts by mistake).
  nm_a <- paste0("m_", extract@treatment)
  nm_b <- paste0("y_", extract@mediator)
  nm_c <- paste0("y_", extract@treatment)
  a_s <- theta_star[, nm_a]
  c_s <- theta_star[, nm_c]
  # Mediator slope at the held treatment level: b + d * h per draw (the plain
  # slope for an additive model). The level comes from this call's contrast.
  nm_xm <- .xm_coef_name(extract)
  b_s <- .b_eff(theta_star[, nm_b],
                if (is.null(nm_xm)) 0 else theta_star[, nm_xm],
                .xm_level(extract, x_ref, x_value))
  cn <- colnames(theta_star)
  iy_s <- if ("y_(Intercept)" %in% cn) theta_star[, "y_(Intercept)"] else rep(0, n_boot)
  im_s <- if ("m_(Intercept)" %in% cn) theta_star[, "m_(Intercept)"] else rep(0, n_boot)

  # The residual SDs are drawn too, after the coefficients. The simulated P_med keeps them fixed: it is there to
  # repeat the results of 0.8.0.
  sigma_y <- extract@sigma_y
  sigma_m <- extract@sigma_m
  plan <- if (evaluator == "exact") .residual_sd_plan(extract)
  sds <- .draw_residual_sds(plan, n_boot, theta_star)
  family_y <- extract@family_y
  family_m <- extract@family_m

  # Covariate standardization (binary models with covariates only): the
  # design is fixed at the observed rows; each draw changes the coefficients.
  design <- if (.needs_standardization(extract)) .design_matrices(extract) else NULL

  # Compute P_med for each bootstrap sample
  boot_estimates <- numeric(n_boot)
  # Binary models only; a Gaussian NIE is scaled from the indirect effect at the end (#191).
  binary <- !(.is_gaussian(family_m) && .is_gaussian(family_y))
  nie_boot <- if (binary) rep(NA_real_, n_boot) else numeric(0)

  for (i in seq_len(n_boot)) {
    std <- .std_for(extract, theta_star[i, ], design)
    inputs <- list(
      a = a_s[i],
      b = b_s[i],
      c_prime = c_s[i],
      x_ref = x_ref,
      x_value = x_value,
      sigma_y = if (is.null(sds$y)) sigma_y else sds$y[i],
      sigma_m = if (is.null(sds$m)) sigma_m else sds$m[i],
      family_y = family_y,
      family_m = family_m,
      i_y = iy_s[i],
      i_m = im_s[i],
      lp_m0 = std$m,
      lp_y0 = std$y
    )
    if (evaluator == "exact") {
      value <- do.call(.pmed_exact, inputs)
      boot_estimates[i] <- value[["pmed"]]
      if (binary) nie_boot[i] <- value[["nie"]]
      next
    }
    boot_estimates[i] <- do.call(.pmed_core_simple, c(inputs, list(n_sim = n_sim)))
    if (binary) {
      nie_boot[i] <- .nie_binary(
        a_s[i], b_s[i], c_s[i], x_ref, x_value, sigma_m, family_y, family_m,
        i_y = iy_s[i], i_m = im_s[i], lp_m0 = std$m, lp_y0 = std$y
      )
    }
  }

  if (any(!is.finite(boot_estimates)) || any(!is.finite(a_s * b_s))) {
    stop("Parametric bootstrap produced a non-finite draw.", call. = FALSE)
  }
  .fixed_residual_sd_warning(plan, .is_sem_extract(extract), !is.null(.residual_params(extract)))
  # Compute confidence interval
  alpha <- 1 - ci_level
  ci <- stats::quantile(boot_estimates, probs = c(alpha / 2, 1 - alpha / 2), na.rm = TRUE)

  # Compute IE bootstrap estimates
  ie_boot_estimates <- a_s * b_s
  ie_ci <- stats::quantile(ie_boot_estimates, probs = c(alpha / 2, 1 - alpha / 2), na.rm = TRUE)

  PmedResult(
    estimate = mean(boot_estimates, na.rm = TRUE),
    ci_lower = ci[1],
    ci_upper = ci[2],
    ci_level = ci_level,
    method = "parametric_bootstrap",
    n_boot = as.integer(n_boot),
    boot_estimates = boot_estimates,
    ie_estimate = mean(ie_boot_estimates, na.rm = TRUE),
    ie_ci_lower = ie_ci[1],
    ie_ci_upper = ie_ci[2],
    ie_boot_estimates = ie_boot_estimates,
    x_ref = x_ref,
    x_value = x_value,
    source_extract = extract,
    converged = TRUE,
    diagnostics = if (length(plan)) list(residual_sd = vapply(plan, function(p) p$status, "")) else list(),
    nie_boot_estimates = nie_boot
  )
}

#' Nonparametric Bootstrap for P_med
#'
#' Resamples rows and refits both equations. A draw is valid only when both
#' refits run without error, converge, keep full rank, and give finite
#' coefficients, scales and estimate; binary draws also need a completed,
#' negative separation check. Incomplete runs use the original plug-in estimate;
#' the interval is reported only when at least 99% of the requested draws are
#' valid (otherwise `NA` bounds, `converged = FALSE`).
#'
#' @keywords internal
.pmed_nonparametric_boot <- function(extract, x_ref, x_value, n_boot, ci_level, seed,
                                     n_sim = 10000, evaluator = "exact", ...) {
  data <- extract@data
  if (is.null(data)) {
    stop("Data is required for nonparametric bootstrap (and, for binary ",
         "models, the 'lpSolve' package to check separation).")
  }
  # Before the seed, so that the random-number stream is not moved.
  sem_note <- .with_preserved_rng(.sem_refit_note(extract, .refit_design(extract), x_ref, x_value))
  if (!is.null(seed)) set.seed(seed)
  n <- nrow(data)

  # Preserve the original model families so refits use the correct link
  # (default gaussian when absent).
  family_m <- if (is.null(extract@family_m)) stats::gaussian() else extract@family_m
  family_y <- if (is.null(extract@family_y)) stats::gaussian() else extract@family_y

  # Rebuild the design matrices once from the stored data. medfit stores
  # model-matrix column names (e.g. factor dummies "Fb"), which a formula
  # rebuilt with reformulate() cannot evaluate, so refits use the matrices.
  design <- .refit_design(extract)
  m_resp <- as.numeric(data[[extract@mediator]])
  y_resp <- as.numeric(data[[extract@outcome]])
  needs_std <- .needs_standardization(extract)
  # Held-level mediator slope per refit: b + d * h (the plain slope when additive).
  nm_xm <- .xm_coef_name(extract)
  nm_xm <- if (is.null(nm_xm)) NULL else sub("^y_", "", nm_xm)
  h <- .xm_level(extract, x_ref, x_value)
  binary <- !(.is_gaussian(family_m) && .is_gaussian(family_y))
  separated_draws <- 0L
  slow <- 0L

  boot_estimates <- rep(NA_real_, n_boot)
  ie_boot_estimates <- rep(NA_real_, n_boot)
  nie_boot <- if (binary) rep(NA_real_, n_boot) else numeric(0)
  reasons <- character(n_boot)
  fit_glm <- function(x, y, family) {
    tryCatch(suppressWarnings(stats::glm.fit(x, y, family = family)),
             error = function(e) NULL)
  }

  for (i in seq_len(n_boot)) {
    # Resample data
    boot_indices <- sample(1:n, size = n, replace = TRUE)
    if (binary) {
      sep <- .extract_separation(extract, design, boot_indices)
      slow <- .count_slow_separation(slow, sep)
      if (any(sep == "separated")) {
        separated_draws <- separated_draws + 1L
        reasons[i] <- "separated"
        next
      }
      if (any(sep != "ok")) {
        reasons[i] <- "unchecked"
        next
      }
    }

    # Refit models on the correct family/link
    dm <- design$m[boot_indices, , drop = FALSE]
    dy <- design$y[boot_indices, , drop = FALSE]
    fit_m_boot <- fit_glm(dm, m_resp[boot_indices], family_m)
    fit_y_boot <- fit_glm(dy, y_resp[boot_indices], family_y)
    if (is.null(fit_m_boot) || is.null(fit_y_boot)) {
      reasons[i] <- "fit_error"
      next
    }
    if (!isTRUE(fit_m_boot$converged) || !isTRUE(fit_y_boot$converged)) {
      reasons[i] <- "nonconvergence"
      next
    }
    if (fit_m_boot$rank < ncol(dm) || fit_y_boot$rank < ncol(dy)) {
      reasons[i] <- "rank_loss"
      next
    }

    cm <- fit_m_boot$coefficients
    cy <- fit_y_boot$coefficients
    if (!all(is.finite(cm)) || !all(is.finite(cy))) {
      reasons[i] <- "nonfinite"
      next
    }

    # Extract parameters (residual SD only meaningful for Gaussian)
    a_boot <- cm[extract@treatment]
    b_boot <- .b_eff(cy[extract@mediator],
                     if (is.null(nm_xm)) 0 else cy[nm_xm], h)
    c_boot <- cy[extract@treatment]
    im_boot <- if ("(Intercept)" %in% names(cm)) cm[["(Intercept)"]] else 0
    iy_boot <- if ("(Intercept)" %in% names(cy)) cy[["(Intercept)"]] else 0
    sigma_m_boot <- if (.is_gaussian(family_m)) {
      sqrt(fit_m_boot$deviance / fit_m_boot$df.residual)
    } else NA_real_
    sigma_y_boot <- if (.is_gaussian(family_y)) {
      sqrt(fit_y_boot$deviance / fit_y_boot$df.residual)
    } else NA_real_
    if ((.is_gaussian(family_m) && !is.finite(sigma_m_boot)) ||
        (.is_gaussian(family_y) && !is.finite(sigma_y_boot))) {
      reasons[i] <- "nonfinite"
      next
    }
    # Standardize over the ORIGINAL analysis rows (fixed target), with the
    # refitted coefficients.
    std <- if (needs_std) {
      .std_linear_predictors(design, cm, cy, extract@treatment, extract@mediator)
    } else list(m = NULL, y = NULL)

    # Compute P_med
    inputs <- list(
      a = a_boot,
      b = b_boot,
      c_prime = c_boot,
      x_ref = x_ref,
      x_value = x_value,
      sigma_y = sigma_y_boot,
      sigma_m = sigma_m_boot,
      family_y = family_y,
      family_m = family_m,
      i_y = iy_boot,
      i_m = im_boot,
      lp_m0 = std$m,
      lp_y0 = std$y
    )
    if (evaluator == "exact") {
      value <- do.call(.pmed_exact, inputs)
      est <- value[["pmed"]]
    } else {
      est <- tryCatch(do.call(.pmed_core_simple, c(inputs, list(n_sim = n_sim))), error = function(e) NA_real_)
    }
    ie <- unname(a_boot * b_boot)
    if (length(est) != 1L || !is.finite(est) || !is.finite(ie)) {
      reasons[i] <- "nonfinite"
      next
    }
    boot_estimates[i] <- est
    ie_boot_estimates[i] <- ie
    if (binary && evaluator == "exact") {
      nie_boot[i] <- value[["nie"]]
    } else if (binary) {
      nie_boot[i] <- .nie_binary(
        a_boot, b_boot, c_boot, x_ref, x_value, sigma_m_boot, family_y, family_m,
        i_y = iy_boot, i_m = im_boot, lp_m0 = std$m, lp_y0 = std$y
      )
    }
    reasons[i] <- "ok"
  }

  valid <- reasons == "ok"
  n_valid <- sum(valid)
  if (n_valid == 0L) {
    stop("nonparametric_bootstrap produced no valid draws out of ", n_boot,
         " (failures: ", paste(names(table(reasons)), table(reasons),
                               sep = " = ", collapse = ", "),
         "); the design cannot be bootstrapped.", call. = FALSE)
  }
  if (!is.null(sem_note)) warning(sem_note, call. = FALSE)
  complete <- n_valid >= ceiling(0.99 * n_boot)
  .undecided_warning(complete, sum(reasons == "unchecked"), n_boot)
  alpha <- 1 - ci_level
  probs <- c(alpha / 2, 1 - alpha / 2)
  if (complete) {
    ci <- stats::quantile(boot_estimates[valid], probs, names = FALSE)
    ie_ci <- stats::quantile(ie_boot_estimates[valid], probs, names = FALSE)
    status <- "ok"
    endpoint_status <- c(lower = "percentile", upper = "percentile")
  } else {
    ci <- ie_ci <- c(NA_real_, NA_real_)
    status <- "bootstrap_incomplete"
    endpoint_status <- c(lower = "failed", upper = "failed")
  }
  failures <- table(factor(reasons[!valid],
    levels = c("separated", "unchecked", "nonconvergence", "rank_loss",
               "nonfinite", "fit_error")))
  diagnostics <- list(
    interval_status = status,
    endpoint_status = endpoint_status,
    n_requested = as.integer(n_boot),
    n_valid = as.integer(n_valid),
    completion_rule = 0.99,
    failures = stats::setNames(as.integer(failures), names(failures)),
    n_sim = if (evaluator == "exact") NA_integer_ else as.integer(n_sim)
  )
  if (binary) diagnostics$separated_draws <- separated_draws
  # Failed resamples can select a biased subset of the original draws.
  if (!complete) {
    # The exact plug-in draws nothing, so the stream stays where the last resample left it.
    original <- .pmed_plugin(extract, x_ref, x_value, n_sim, if (evaluator == "simulate") seed, evaluator)
    diagnostics$point_method <- "plugin"
  }

  PmedResult(
    estimate = if (complete) mean(boot_estimates[valid]) else original@estimate,
    ci_lower = ci[1],
    ci_upper = ci[2],
    ci_level = ci_level,
    method = "nonparametric_bootstrap",
    n_boot = as.integer(n_boot),
    boot_estimates = boot_estimates,
    ie_estimate = if (complete) mean(ie_boot_estimates[valid]) else original@ie_estimate,
    ie_ci_lower = ie_ci[1],
    ie_ci_upper = ie_ci[2],
    ie_boot_estimates = ie_boot_estimates,
    x_ref = x_ref,
    x_value = x_value,
    source_extract = extract,
    converged = complete,
    diagnostics = diagnostics,
    nie_boot_estimates = nie_boot
  )
}
