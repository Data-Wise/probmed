#' Correlation of the mediators' residuals
#'
#' The covariance of the errors of models `i` and `j` is estimated by `e_i'e_j / tr(P_i P_j)`, with the residuals and the
#' residual projection of each model. With the same covariates the divisor is the residual degrees of freedom. With
#' different ones it is smaller, because two sets of residuals share only a part of them. A covariate that one model
#' leaves out stays in the residuals of that model, where it belongs. (One regression of all mediators on all covariates
#' together would take it out.) The matrix need not be positive semidefinite in small samples; then the negative
#' eigenvalues become 0.
#' @param designs One list per mediator model, from `.fit_design()`: the design `X`, the mediator `y` and the names of
#'   the `rows`.
#' @param distinct Number of distinct rows in a resample. A model needs at least 3 more of them than its rank;
#'   otherwise its residuals can be rounding noise.
#' @return A list with the correlation matrix `r` (`NaN` where it is undefined), the matrix `shared` of the traces, its
#'   smallest entry `nu`, and an orthonormal basis of each design in `bases`; `NULL` when the models use different rows.
#' @keywords internal
.mediator_correlation <- function(designs, distinct = length(designs[[1L]]$rows)) {
  rows <- lapply(designs, `[[`, "rows")
  if (!all(vapply(rows[-1L], identical, NA, rows[[1L]]))) return(NULL)
  n <- length(rows[[1L]])
  k <- length(designs)
  parts <- lapply(designs, function(d) {
    q <- .design_qr(d)
    e <- qr.resid(q, d$y)
    top <- max(abs(e))
    # Rounding error only: the covariates predict the mediator exactly.
    if (distinct - q$rank < 3L || top <= 1e-12 * max(abs(d$y))) e[] <- NaN
    e <- e / top
    list(Q = qr.Q(q)[, seq_len(q$rank), drop = FALSE], e = e / sqrt(sum(e^2)), df = n - q$rank)
  })
  df <- vapply(parts, `[[`, 0, "df")
  shared <- diag(df, k)
  r <- diag(k)
  for (i in seq_len(k - 1L)) for (j in (i + 1L):k) {
    # Rounded where it is a whole number, as with equal designs, so that 3 is not below 3.
    trace <- df[i] + df[j] - n + sum(crossprod(parts[[i]]$Q, parts[[j]]$Q)^2)
    shared[i, j] <- shared[j, i] <- if (abs(trace - round(trace)) < 1e-9 * n) round(trace) else trace
    r[i, j] <- r[j, i] <- if (shared[i, j] < 3) NaN else sum(parts[[i]]$e * parts[[j]]$e) * sqrt(df[i]) * sqrt(df[j]) / shared[i, j]
  }
  list(r = .nearest_correlation(r), shared = shared, nu = min(shared), bases = lapply(parts, `[[`, "Q"))
}

#' A correlation matrix without negative eigenvalues
#' @param r A symmetric matrix with ones on its diagonal, or with missing values, which stay.
#' @keywords internal
.nearest_correlation <- function(r) {
  if (!all(is.finite(r))) return(r)
  ev <- eigen(r, symmetric = TRUE)
  if (min(ev$values) >= 0) return(r)
  r <- stats::cov2cor(ev$vectors %*% (pmax(ev$values, 0) * t(ev$vectors)))
  diag(r) <- 1
  r
}

#' Draw the outcome's variance through the mediators' residuals, `b' Omega b`
#'
#' `Omega` is drawn from the distribution of its own estimate, for Gaussian errors with the estimated covariance. With
#' the same covariates in every model that is a Wishart matrix over its degrees of freedom `nu`. Each draw has its own,
#' independent of its `b`, so `b' Omega b` is its estimate times a chi-square variable over `nu`.
#'
#' With different covariates the entries of `Omega` have different divisors, and no single number of degrees of freedom
#' fits: when paths of opposite sign cancel most of the variance, the uncertainty is much larger. Then new errors are
#' drawn and projected as the residuals were. Only the space that the designs span needs that; outside it all
#' projections agree, and the cross products are a Wishart matrix.
#' @param b Matrix of drawn `b` paths, one row for each draw.
#' @param sigma_m Residual SDs of the mediators.
#' @param covariance From `.parallel_covariance()`.
#' @return A vector, one value for each row of `b`.
#' @keywords internal
.draw_mediator_variance <- function(b, sigma_m, covariance) {
  n_draws <- nrow(b)
  k <- ncol(b)
  v <- sweep(b, 2L, sigma_m, "*")
  r <- covariance$r
  if (all(covariance$shared == covariance$shared[1L])) {
    fitted <- pmax(0, rowSums((v %*% r) * v))
    return(fitted * stats::rchisq(n_draws, covariance$nu) / covariance$nu)
  }
  ev <- eigen(r, symmetric = TRUE)
  root <- sqrt(pmax(ev$values, 0)) * t(ev$vectors)
  q <- qr(do.call(cbind, covariance$bases))
  U <- qr.Q(q)[, seq_len(q$rank), drop = FALSE]
  inside <- lapply(covariance$bases, function(Q) crossprod(U, Q))
  outside <- nrow(U) - ncol(U)
  if (outside >= k) W <- stats::rWishart(n_draws, outside, diag(k))
  # `shared` has the traces, so its diagonal has each model's own degrees of freedom.
  vapply(seq_len(n_draws), function(i) {
    E <- matrix(stats::rnorm(ncol(U) * k), ncol(U)) %*% root
    for (j in seq_len(k)) E[, j] <- E[, j] - inside[[j]] %*% crossprod(inside[[j]], E[, j])
    beyond <- if (outside >= k) W[, , i] else crossprod(matrix(stats::rnorm(outside * k), outside, k))
    S <- (crossprod(E) + crossprod(root, beyond %*% root)) / covariance$shared
    s <- sqrt(diag(S))
    .mediator_variance(v[i, ], s, .nearest_correlation(S / s / rep(s, each = k)))
  }, 0)
}

#' @rdname dot-mediator_correlation
#' @param d One element of `designs`. `tol` is the tolerance of its rank, `1e-7` as in `lm()` when it has none.
#' @param X A matrix; the design by default.
#' @keywords internal
.design_qr <- function(d, X = d$X) qr(X, tol = if (is.null(d$tol)) 1e-7 else d$tol)

#' @rdname dot-mediator_correlation
#' @details `.with_fitted_rank()` gives each design the tolerance at which it has as many coefficients as the fit. `glm()` keeps
#'   columns that `lm()` and `qr()` leave out, such as a timestamp with its large mean; without them the residuals are
#'   others. `NULL` when neither tolerance does.
#' @param extract A `medfit::ParallelMediationData`.
#' @keywords internal
.with_fitted_rank <- function(designs, extract) {
  known <- names(extract@estimates)[!is.na(extract@estimates)]
  for (j in seq_along(designs)) {
    rank <- sum(startsWith(as.character(known), paste0("m", j, "_")))
    # A hand-built extract may have no names.
    if (rank == 0L || .design_qr(designs[[j]])$rank == rank) next
    designs[[j]]$tol <- 1e-11
    if (.design_qr(designs[[j]])$rank != rank) return(NULL)
  }
  designs
}

#' @rdname dot-mediator_correlation
#' @param fm An `lm()` fit.
#' @keywords internal
.fit_design <- function(fm) {
  list(X = stats::model.matrix(fm), y = as.numeric(stats::model.response(fm$model)), rows = rownames(fm$model))
}

#' Designs of the mediator models of an extract with factors
#'
#' `.label_formula()` needs predictors that are columns of the data. A factor, as treatment or covariate, is not: its
#' coefficients are named after its levels. The refit check rebuilds such a design and compares every coefficient,
#' standard error and residual SD with the extract, so a design that passes it is the fitted one, not a guess.
#' @return As `designs` in `.mediator_correlation()`, or `NULL`.
#' @keywords internal
.checked_designs <- function(extract) {
  if (!isTRUE(.parallel_refit_agreement(extract)$status)) return(NULL)
  lapply(seq_along(extract@mediators), function(j) {
    X <- .refit_design(.parallel_view(extract, j), "m")$m
    y <- extract@data[[extract@mediators[j]]]
    kept <- which(stats::complete.cases(X) & !is.na(y))
    list(X = X[kept, , drop = FALSE], y = as.numeric(y)[kept], rows = as.character(kept))
  })
}

#' Did the user state that the mediators' residuals are not correlated?
#'
#' medfit records `residual_cov = M1 ~~ 0*M2` (medfit after 0.31.0). It counts only when every pair has it. No property and
#' `NULL` mean "not recorded", and `"not_computed"` is not a statement. An SEM that leaves `M1 ~~ M2` out has a covariance
#' of 0 too, but with `stated = FALSE` (tasks/SPEC-stated-zero-covariance-sem-2027-01-01.md).
#' @param extract A `medfit::ParallelMediationData`.
#' @return `TRUE` or `FALSE`.
#' @keywords internal
.stated_zero_covariance <- function(extract) {
  pairs <- if (S7::prop_exists(extract, "residual_cov")) extract@residual_cov$pairs
  k <- length(extract@mediators)
  k > 1L && is.data.frame(pairs) && nrow(pairs) == choose(k, 2) &&
    all(pairs$stated %in% TRUE) && all(pairs$status %in% "zero")
}

#' @rdname dot-stated_zero_covariance
#' @details `.stated_covariance()` takes the place of `.parallel_covariance()` with a stated 0. For `lm()` fits the draws
#'   need nothing more: the extract's matrix has zeros between the mediators. For an SEM it depends on the fit. With
#'   ordinary standard errors that least squares reproduces, the matrix is that of least squares, with zeros between the
#'   `a` paths. Robust and bootstrap standard errors do not rely on the stated 0, so their matrix stays as it is; medfit's
#'   record names them, also in data where their values look ordinary. Both draw each residual variance with the
#'   least-squares degrees of freedom. If least squares does not reproduce the fit (FIML, constraints), the extract's matrix
#'   is used and the variances are fixed. None of this needs the correlation in the data.
#' @return `.stated_covariance()`: a list like that of `.parallel_covariance()`, with `stated`, `sem` and, for an SEM, the
#'   degrees of freedom `df` of the mediators and the outcome (`NA` when unknown).
#' @keywords internal
.stated_covariance <- function(extract) {
  sem <- !startsWith(as.character(extract@source_package)[1L], "stats") %in% TRUE
  out <- list(ok = TRUE, reason = NA_character_, r = NULL, stated = TRUE, sem = sem, draw_matrix = "extract")
  if (!sem) return(out)
  k <- length(extract@mediators)
  least <- .sem_least_squares(extract)
  out$df <- if (is.null(least)) rep(NA_real_, k + 1L) else least$df
  ordinary <- isTRUE(least$ordinary) && !isFALSE(.ordinary_errors(extract))
  if (!ordinary) return(out)
  out$draw_matrix <- "least_squares"
  nm <- .pmed_parallel_coef_names(extract)
  V <- matrix(0, 2L * k, 2L * k, dimnames = list(unlist(nm, use.names = FALSE), unlist(nm, use.names = FALSE)))
  diag(V)[seq_len(k)] <- diag(extract@vcov[nm$a, nm$a, drop = FALSE])
  V[nm$b, nm$b] <- least$V_b
  out$V <- V
  out
}

#' Residual covariance of the mediators, and what the default method draws from
#'
#' Several mediators are one vector within a world, so P_med needs the covariance of their residuals, and the `a`
#' paths of two mediators are correlated: `cor(a_i, a_j) = r_ij * w_i'w_j / (|w_i| |w_j|)`, where `a_j = w_j'M_j` is
#' least squares. Derivation and evidence: tasks/SPEC-correlated-mediators-2026-12-30.md.
#'
#' The covariance matrix of an `lm()` extract gets those correlations. An SEM extract needs more care: its standard
#' errors of the `b` paths are wrong when the model leaves `M1 ~~ M2` out or fixes it at another value, and a fixed
#' value cannot be told from an estimated one. So when least squares reproduces the fit and its standard errors are
#' ordinary, the matrix of least squares replaces it. Robust, clustered and bootstrap standard errors are kept.
#' @param extract A `medfit::ParallelMediationData`.
#' @param a_paths `FALSE` skips the comparison with the extract's `a` paths; for tests.
#' @return A list. `ok` is `FALSE` when the covariance is not available, with the `reason`. `r`, `shared`, `nu` and `bases` as in `.mediator_correlation()`, `cos_w` the cosines between the `w`, `df_y` the residual degrees of freedom of the outcome
#'   model, `V` the covariance matrix of the `a` and `b` paths to draw from (`NULL` when the extract has none), and
#'   `draw_matrix` where it comes from. `NULL` with one mediator.
#' @keywords internal
.parallel_covariance <- function(extract, a_paths = TRUE) {
  k <- length(extract@mediators)
  if (k < 2L) return(NULL)
  # With `r = NULL`: `$r` alone would find `reason`.
  # `undefined`: the data have no usable correlation, whatever was fitted.
  no <- function(reason, undefined = FALSE) list(ok = FALSE, reason = reason, r = NULL, undefined = undefined)
  if (is.null(extract@data)) return(no("no data in the extract"))
  # Only the mediator models are rebuilt: a factor in the outcome model must not disable this. The designs that the
  # refit check confirms come first: they have the factors, and leave the intercept out where the fit does.
  designs <- tryCatch(suppressWarnings(.checked_designs(extract)), error = function(e) NULL)
  fits <- if (is.null(designs)) tryCatch(suppressWarnings(lapply(seq_len(k), function(j) {
    preds <- setdiff(extract@mediator_predictors[[j]], "(Intercept)")
    stats::lm(.label_formula(preds, extract@mediators[j], extract@data), extract@data)
  })), error = function(e) NULL)
  if (is.null(designs)) {
    if (is.null(fits)) return(no("the mediator models could not be rebuilt from the data"))
    designs <- lapply(fits, .fit_design)
  }
  # They must be the fitted ones (GitHub #210: a function such as log() redefined when the model was fitted gives a
  # different design). Compare the a paths with the tolerance of the reproducibility check.
  tx <- extract@treatment
  if (!all(vapply(designs, function(d) tx %in% colnames(d$X), NA))) {
    return(no("the extract does not record the treatment among the mediators' predictors"))
  }
  sem_fit <- !startsWith(as.character(extract@source_package)[1L], "stats") %in% TRUE
  # In an SEM fit a name such as `m1_X` is a label of the user.
  if (!sem_fit) designs <- .with_fitted_rank(designs, extract)
  if (is.null(designs)) return(no("the mediator models rebuilt from the data have other coefficients than the fitted ones"))
  a_re <- vapply(designs, function(d) unname(qr.coef(.design_qr(d), d$y)[tx]), numeric(1))
  scale_a <- vapply(designs, function(d) stats::sd(d$y) / stats::sd(d$X[, tx]), numeric(1))
  tol_a <- 1e-4 * pmax(abs(extract@a_paths), abs(a_re), 1e-3 * scale_a, na.rm = TRUE)
  if (a_paths && (anyNA(a_re) || any(abs(a_re - extract@a_paths) > tol_a))) {
    return(no("the mediator models rebuilt from the data do not reproduce the extract's a paths"))
  }
  if (!sem_fit && !is.null(fits)) {
    # An extract without names for its coefficients: the residual SDs show a fit without an intercept.
    same <- mapply(function(s, fm) .resid_sd_in_band(s, stats::deviance(fm), stats::nobs(fm), fm$rank), extract@sigma_mediators, fits)
    if (!all(same)) return(no("the mediator models rebuilt from the data do not reproduce the extract's residual SDs"))
  }
  common <- .mediator_correlation(designs)
  if (is.null(common)) return(no("the mediator models use different rows of the data"))
  if (common$nu < 3) return(no("too few residual degrees of freedom to correlate the mediator residuals", TRUE))
  if (!all(is.finite(common$r))) return(no("the mediator residual correlation is undefined", TRUE))

  nm <- unlist(.pmed_parallel_coef_names(extract), use.names = FALSE)
  a <- seq_len(k)
  known <- all(nm %in% rownames(extract@vcov)) && all(nm %in% colnames(extract@vcov))
  given <- if (known) extract@vcov[nm, nm, drop = FALSE]
  out <- c(list(ok = TRUE, reason = NA_character_), common)
  # The standard errors of the a paths and their correlation, by least squares.
  w <- vapply(designs, function(d) {
    q <- .design_qr(d)
    # Without the columns that lm() left out: one of them could stand for the treatment.
    D <- d$X[, sort(q$pivot[seq_len(q$rank)]), drop = FALSE]
    at <- match(tx, colnames(D))
    x <- if (ncol(D) > 1L) qr.resid(.design_qr(d, D[, -at, drop = FALSE]), D[, at]) else D[, at]
    x <- x / max(abs(x))
    unname(x / sqrt(sum(x^2)))
  }, numeric(length(designs[[1L]]$y)))
  out$cos_w <- crossprod(w)
  R_a <- common$r * out$cos_w
  diag(R_a) <- 1
  joined <- function(se_a, V_b) {
    V <- matrix(0, 2L * k, 2L * k, dimnames = list(nm, nm))
    V[a, a] <- t(R_a * se_a) * se_a
    V[-a, -a] <- V_b
    V
  }

  if (!sem_fit) {
    fitted_y <- grep("^y_", names(extract@estimates), value = TRUE)
    p <- if (length(fitted_y)) sum(!is.na(extract@estimates[fitted_y])) else 1L + length(extract@outcome_predictors)
    n <- if (length(extract@n_obs) == 1L && is.finite(extract@n_obs)) extract@n_obs else length(designs[[1L]]$y)
    # The outcome model can have other rows than the mediator models; medfit's record shows how many.
    # Without the record, the data can show it; `NA` when they do not.
    vars <- c(extract@outcome, setdiff(extract@outcome_predictors, "(Intercept)"))
    own <- .residual_df(extract, "y")
    if (is.na(own) && all(vars %in% names(extract@data))) own <- sum(stats::complete.cases(extract@data[vars])) - p
    if (is.na(own) && extract@outcome %in% names(extract@data) && !anyNA(extract@data[[extract@outcome]])) own <- n - p
    out$df_y <- as.numeric(own)
    if (!is.null(given)) out$V <- joined(sqrt(diag(given)[a]), given[-a, -a])
    out$draw_matrix <- "extract+correlation"
    return(out)
  }

  if (is.null(fits)) return(no("the mediator models could not be rebuilt from the data"))
  least <- .sem_least_squares(extract)
  if (is.null(least)) return(no("least squares on the data does not reproduce this SEM fit"))
  out$df_y <- least$df[k + 1L]
  if (is.null(given)) return(out)
  out$draw_matrix <- if (least$ordinary) "least_squares" else "extract"
  out$V <- if (least$ordinary) joined(sqrt(diag(given)[a]), least$V_b) else given
  out
}

#' What least squares gives for an SEM fit with several mediators
#'
#' Least squares must reproduce the paths and the residual SDs, these with a known divisor.
#' @param extract A `medfit::ParallelMediationData`.
#' @return `NULL` when it does not. Else a list: `df`, the residual degrees of freedom of the mediator models and the outcome
#'   model; `V_b`, the covariance matrix of the `b` paths; `ordinary`, whether the standard errors of the `a` paths follow
#'   from the residual SDs as in least squares.
#' @keywords internal
.sem_least_squares <- function(extract) {
  if (is.null(extract@data) ||
      inherits(try(.pmed_parallel_require_reproducible(extract, "nonparametric_bootstrap"), silent = TRUE), "try-error")) {
    return(NULL)
  }
  refit <- .pmed_parallel_refit(extract)
  fits <- c(refit$m, list(refit$y))
  sds <- c(extract@sigma_mediators, extract@sigma_y)
  divided <- function(s, fm) {
    n <- stats::nobs(fm)
    any(abs(s^2 * c(n, n - 1, fm$df.residual) / stats::deviance(fm) - 1) <= 1e-3)
  }
  if (!isTRUE(all(mapply(divided, sds, fits)))) return(NULL)
  tx <- extract@treatment
  k <- length(extract@mediators)
  a <- seq_len(k)
  nm <- unlist(.pmed_parallel_coef_names(extract), use.names = FALSE)
  known <- all(nm %in% rownames(extract@vcov)) && all(nm %in% colnames(extract@vcov))
  given <- if (known) extract@vcov[nm, nm, drop = FALSE]
  # Ordinary standard errors follow from the residual SD of the fit as in least squares, apart from the divisor. A
  # robust one can look the same in constructed data; then the matrix of least squares is used.
  usual <- function(j) {
    fm <- refit$m[[j]]
    n <- stats::nobs(fm)
    least <- extract@sigma_mediators[j]^2 * stats::vcov(fm)[tx, tx] / stats::sigma(fm)^2
    any(abs(given[j, j] / least * c(1, n / (n - 1), (n - 1) / n, n / fm$df.residual, fm$df.residual / n) - 1) < 1e-4)
  }
  ordinary <- known && all(vapply(a, usual, NA)) && all(abs(.coef_correlation(given)$R[a, -a]) < 1e-6)
  list(df = vapply(fits, stats::df.residual, numeric(1)), V_b = stats::vcov(refit$y)[extract@mediators, extract@mediators],
       ordinary = ordinary %in% TRUE)
}
