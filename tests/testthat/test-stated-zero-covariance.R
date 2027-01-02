# A residual covariance of 0 that the user states in medfit (tasks/SPEC-stated-zero-covariance-2026-12-31.md).

sz_data <- function(n = 60, r = 0.5, k = 2, seed = 1) {
  set.seed(seed)
  X <- rep(0:1, length.out = n)
  C <- matrix(stats::rnorm(n * k), n, dimnames = list(NULL, paste0("C", seq_len(k))))
  R <- matrix(r, k, k)
  diag(R) <- 1
  M <- X + 0.4 * C + matrix(stats::rnorm(n * k), n) %*% chol(R)
  colnames(M) <- paste0("M", seq_len(k))
  data.frame(X, C, M, Y = rowSums(M) + 0.2 * X + stats::rnorm(n))
}

sz_has_record <- function() "residual_cov" %in% names(medfit::ParallelMediationData@properties)

# `own`: each mediator model has its own covariates, M2 one more than M1.
sz_extract <- function(d, k = 2, own = FALSE, stated = NULL, terms = NULL) {
  meds <- paste0("M", seq_len(k))
  rhs <- if (!is.null(terms)) terms else lapply(seq_len(k), function(j) c("X", if (own) paste0("C", seq_len(j))))
  fits <- lapply(seq_len(k), function(j) stats::lm(stats::reformulate(rhs[[j]], meds[j]), d))
  args <- list(fits[[1L]], model_y = stats::lm(stats::reformulate(c("X", meds), "Y"), d), treatment = "X", mediator = meds,
               mediator_models = fits[-1L], structure = "parallel", data = d)
  if (!is.null(stated)) args$residual_cov <- stated
  suppressMessages(do.call(medfit::extract_mediation, args))
}

sz_zero <- function(k) {
  p <- utils::combn(paste0("M", seq_len(k)), 2L)
  unname(apply(p, 2L, function(m) stats::as.formula(paste(m[1L], "~~ 0 *", m[2L]))))
}

# An extract with the statement. Older versions of medfit cannot record it; then the rule is mocked and the block between
# the mediators is 0 already.
sz_stated <- function(d, k = 2, ..., env = parent.frame()) {
  if (sz_has_record()) return(sz_extract(d, k, ..., stated = sz_zero(k)))
  testthat::local_mocked_bindings(.stated_zero_covariance = function(extract) TRUE, .package = "probmed", .env = env)
  sz_extract(d, k, ...)
}

sz_quiet <- function(...) suppressWarnings(pmed(...))
sz_closed <- function(a, b, sm, sy) stats::pnorm(sum(a * b) / sqrt(2 * sum(b^2 * sm^2) + 2 * sy^2))
sz_class <- "probmed_stated_zero_covariance"

sz_warnings <- function(expr) {
  out <- list()
  withCallingHandlers(expr, warning = function(w) {
    out[[length(out) + 1L]] <<- w
    invokeRestart("muffleWarning")
  })
  out
}

test_that("with a stated 0 the estimate and every draw are those of independent residuals", {
  for (k in 2:3) for (own in c(FALSE, TRUE)) {
    d <- sz_data(k = k)
    ex <- sz_stated(d, k, own = own)
    info <- paste(k, own)
    a <- ex@a_paths
    b <- ex@b_paths
    plug <- sz_quiet(ex, method = "plugin")
    expect_equal(plug@estimate, sz_closed(a, b, ex@sigma_mediators, ex@sigma_y), tolerance = 1e-12, info = info)
    expect_gt(abs(plug@estimate - plug@diagnostics$parallel$estimate_with_residual_correlation), 0.01)

    res <- sz_quiet(ex, n_boot = 40, seed = 3)
    nm <- c(paste0("a", seq_len(k)), paste0("b", seq_len(k)))
    V <- ex@vcov[nm, nm]
    expect_true(all(V[1:k, 1:k][upper.tri(diag(k))] == 0), info = info)
    set.seed(3)
    theta <- .draw_coefs(40, ex@estimates[nm], V)
    df <- 60 - 2 - if (own) seq_len(k) else rep(0, k)
    scale <- vapply(c(df, 60 - 2 - k), function(v) stats::rchisq(40, v) / v, numeric(40))
    want <- vapply(1:40, function(i) {
      sz_closed(theta[i, 1:k], theta[i, k + 1:k], ex@sigma_mediators * sqrt(scale[i, 1:k]), ex@sigma_y * sqrt(scale[i, k + 1]))
    }, 0)
    expect_equal(res@boot_estimates, want, tolerance = 1e-12, info = info)
    expect_equal(res@nie_boot_estimates, unname(rowSums(theta[, 1:k] * theta[, k + 1:k])), tolerance = 1e-12, info = info)

    res <- sz_quiet(ex, method = "nonparametric_bootstrap", n_boot = 10, seed = 3)
    set.seed(3)
    want <- vapply(1:10, function(i) {
      bd <- d[sample.int(60, 60, replace = TRUE), ]
      m <- lapply(seq_len(k), function(j) stats::lm(stats::reformulate(c("X", if (own) paste0("C", seq_len(j))), paste0("M", j)), bd))
      y <- stats::lm(stats::reformulate(c("X", paste0("M", seq_len(k))), "Y"), bd)
      sz_closed(vapply(m, function(f) stats::coef(f)[["X"]], 0), stats::coef(y)[paste0("M", seq_len(k))],
                vapply(m, stats::sigma, 0), stats::sigma(y))
    }, 0)
    expect_equal(res@boot_estimates, want, tolerance = 1e-10, info = info)
  }
})

test_that("only a statement for every pair counts", {
  skip_if_not(sz_has_record(), "this medfit records no residual covariance")
  d <- sz_data(k = 3)
  plain <- sz_extract(d, 3)
  stated <- sz_extract(d, 3, stated = sz_zero(3))
  expect_false(.stated_zero_covariance(plain))
  expect_true(.stated_zero_covariance(stated))
  edit <- function(column, value, rows = 1L) {
    rc <- stated@residual_cov
    rc$pairs[[column]][rows] <- value
    S7::set_props(stated, residual_cov = rc, .check = FALSE)
  }
  for (ex in list(edit("stated", FALSE), edit("status", "estimated"), edit("status", "fixed"), edit("status", "not_computed", 1:3),
                  S7::set_props(stated, residual_cov = NULL))) {
    expect_false(.stated_zero_covariance(ex))
  }
  # A model that medfit cannot compute the covariance for is not a statement.
  not <- suppressWarnings(sz_extract(transform(d, M1 = replace(M1, 1, NA)), 3))
  expect_false(.stated_zero_covariance(not))
})

test_that("extracts without the record are not taken for a stated 0", {
  ex <- sz_extract(sz_data())
  expect_false(.stated_zero_covariance(ex))
  expect_identical(pmed(ex, method = "plugin")@diagnostics$parallel$residual_covariance, "data")
})

test_that("mbco keeps its limits with a stated 0 and recommends no other method", {
  skip_if_not_installed("nloptr")
  d <- sz_data()
  plain <- sz_extract(d)
  w <- sz_warnings(old <- pmed(plain, method = "mbco"))
  expect_true(any(vapply(w, inherits, NA, "probmed_parallel_correlated_residuals")))
  w <- sz_warnings(new <- pmed(sz_stated(d), method = "mbco"))
  values <- function(r) c(r@estimate, r@ci_lower, r@ci_upper, r@nie_ci_lower, r@nie_ci_upper)
  expect_equal(values(new), values(old), tolerance = 1e-10)
  expect_false(any(vapply(w, inherits, NA, "probmed_parallel_correlated_residuals")))
  expect_false(any(grepl("Use method", vapply(w, conditionMessage, ""))))
  expect_identical(new@diagnostics$parallel$residual_covariance, "stated_zero")
})

test_that("data that contradict a stated 0 give one warning, for every method", {
  skip_if_not_installed("nloptr")
  ex <- sz_stated(sz_data())
  for (m in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco")) {
    w <- sz_warnings(res <- pmed(ex, method = m, n_boot = 20, seed = 1))
    hit <- w[vapply(w, inherits, NA, sz_class)]
    expect_length(hit, 1L)
    pd <- res@diagnostics$parallel
    expect_match(conditionMessage(hit[[1L]]), sprintf("%.3f", pd$estimate_with_residual_correlation), fixed = TRUE)
    expect_match(conditionMessage(hit[[1L]]), sprintf("%.3f", pd$estimate_independent_residuals), fixed = TRUE)
    expect_match(conditionMessage(hit[[1L]]), sprintf("%.2f", pd$max_abs_residual_correlation), fixed = TRUE)
    expect_identical(pd$residual_covariance, "stated_zero")
    expect_output(print(res), "residuals: uncorrelated, as stated in the model")
  }
  # The limit is 0.01 on either side.
  gaps <- numeric(0)
  for (r in c(-0.3, 0, 0.03, 0.06, 0.1, 0.15, 0.2, 0.25, 0.3)) {
    ex <- sz_stated(sz_data(200, r, seed = 2))
    w <- sz_warnings(res <- pmed(ex, method = "plugin"))
    pd <- res@diagnostics$parallel
    gaps <- c(gaps, abs(pd$estimate_with_residual_correlation - pd$estimate_independent_residuals))
    expect_identical(any(vapply(w, inherits, NA, sz_class)), gaps[length(gaps)] > 0.01, info = paste(r))
  }
  # Close to the limit on both sides.
  expect_true(any(gaps > 0.005 & gaps < 0.01) && any(gaps > 0.01 & gaps < 0.015))
})

test_that("a stated 0 needs no data and no rebuilt design", {
  d <- sz_data()
  poly_terms <- list(c("X", "poly(C1, 2)"), c("X", "C2"))
  ex <- sz_stated(d, terms = poly_terms)
  for (m in c("plugin", "parametric_bootstrap")) {
    w <- vapply(sz_warnings(res <- pmed(ex, method = m, n_boot = 30, seed = 1)), conditionMessage, "")
    expect_false(any(grepl("mediator residuals are correlated|residual SD", w)))
    expect_identical(res@diagnostics$parallel$residual_covariance, "stated_zero")
    expect_false(res@diagnostics$parallel$residual_correlation_checked)
    expect_output(print(res), "residuals: uncorrelated, as stated in the model")
  }
  set.seed(1)
  theta <- .draw_coefs(30, ex@estimates[c("a1", "a2", "b1", "b2")], ex@vcov[c("a1", "a2", "b1", "b2"), c("a1", "a2", "b1", "b2")])
  m1 <- stats::rchisq(30, 56) / 56
  expect_equal(res@nie_boot_estimates, unname(rowSums(theta[, 1:2] * theta[, 3:4])), tolerance = 1e-12)
  m2 <- stats::rchisq(30, 57) / 57
  y <- stats::rchisq(30, 56) / 56
  want <- stats::pnorm(rowSums(theta[, 1:2] * theta[, 3:4]) / sqrt(2 * (theta[, 3]^2 * ex@sigma_mediators[1]^2 * m1 +
    theta[, 4]^2 * ex@sigma_mediators[2]^2 * m2 + ex@sigma_y^2 * y)))
  expect_equal(res@boot_estimates, unname(want), tolerance = 1e-12)
})

test_that("without a statement and a rebuilt design, the warning says what the default method uses", {
  ex <- sz_extract(sz_data(), terms = list(c("X", "poly(C1, 2)"), c("X", "C2")))
  text <- function(ex, ...) {
    w <- vapply(sz_warnings(pmed(ex, ...)), conditionMessage, "")
    w[grepl("could not check whether the mediator residuals are correlated", w)]
  }
  # Keep the copies of the paths equal, so that the extract passes the refit check.
  with_cov <- function(r) {
    v <- r * sqrt(ex@vcov["a1", "a1"] * ex@vcov["a2", "a2"])
    for (nm in list(c("a1", "a2"), c("m1_X", "m2_X"), c("a1", "m2_X"), c("m1_X", "a2"))) ex@vcov[nm[1], nm[2]] <- ex@vcov[nm[2], nm[1]] <- v
    ex
  }
  ex <- with_cov(0)
  expect_length(text(ex, n_boot = 5, seed = 1), 1L)
  expect_no_match(text(ex, n_boot = 5, seed = 1), "covariance matrix of the extract")
  ex <- with_cov(0.2)
  expect_match(text(ex, n_boot = 5, seed = 1), "covariance matrix of the extract")
  expect_no_match(text(ex, method = "plugin"), "covariance matrix of the extract")
})

test_that("the degrees of freedom come from medfit's record when the extract has no data", {
  skip_if_not(sz_has_record(), "this medfit records no residual covariance")
  ex <- sz_extract(sz_data(), own = TRUE, stated = sz_zero(2))
  full <- sz_quiet(ex, n_boot = 30, seed = 1)
  ex@data <- NULL
  w <- sz_warnings(res <- pmed(ex, n_boot = 30, seed = 1))
  expect_identical(res@boot_estimates, full@boot_estimates)
  expect_false(any(vapply(w, inherits, NA, "probmed_fixed_residual_sd")))
})

test_that("an edited extract with a stated 0 and correlated a paths stops", {
  skip_if_not(sz_has_record(), "this medfit records no residual covariance")
  d <- sz_data()
  edited <- sz_extract(d)
  edited@residual_cov <- sz_extract(d, stated = sz_zero(2))@residual_cov
  expect_error(sz_quiet(edited, n_boot = 5, seed = 1), "states a residual covariance of 0")
})

# lavaan and fit_sem() fits (tasks/SPEC-stated-zero-covariance-sem-2027-01-01.md) ------------------------------------

sz_model <- function(k = 2, own = FALSE, cov = "0*") {
  m <- paste0("M", seq_len(k))
  p <- utils::combn(m, 2L)
  cov <- rep_len(cov, ncol(p))
  paste(c(vapply(seq_len(k), function(j) paste(m[j], "~", paste(c("X", if (own) paste0("C", seq_len(j))), collapse = " + ")), ""),
          paste("Y ~ X +", paste(m, collapse = " + ")), paste0(p[1L, ], " ~~ ", cov, p[2L, ])[!is.na(cov)]), collapse = "\n")
}

sz_sem <- function(d, k = 2, own = FALSE, cov = "0*", engine = "lavaan", ..., extract = list()) {
  model <- sz_model(k, own, cov)
  f <- if (engine == "lavaan") lavaan::sem(model, d, ...) else medfit::fit_sem(model, data = d, ...)
  args <- list(f, treatment = "X", mediator = paste0("M", seq_len(k)), outcome = "Y", structure = "parallel")
  suppressWarnings(suppressMessages(do.call(medfit::extract_mediation, c(args, extract))))
}

sz_sem_records <- function() {
  if (!sz_has_record() || !requireNamespace("lavaan", quietly = TRUE)) return(FALSE)
  !is.null(sz_sem(sz_data())@residual_cov)
}

# Versions of medfit without the record for SEM fits: the rule is mocked, the rest is the same.
sz_state_sem <- function(env = parent.frame()) {
  if (sz_sem_records()) return(invisible(NULL))
  testthat::local_mocked_bindings(.stated_zero_covariance = function(extract) TRUE, .package = "probmed", .env = env)
}

test_that("a stated 0 in an SEM: the estimate and every draw are those of independent residuals", {
  skip_if_not_installed("lavaan")
  sz_state_sem()
  cases <- list(
    list(k = 2, own = FALSE), list(k = 3, own = TRUE), list(k = 2, own = TRUE, engine = "fit_sem"),
    list(k = 2, own = FALSE, se = "robust.huber.white"), list(k = 3, own = TRUE, estimator = "MLR"),
    list(k = 2, own = FALSE, se = "bootstrap", bootstrap = 30, iseed = 1)
  )
  for (case in cases) {
    k <- case$k
    d <- sz_data(k = k)
    ex <- do.call(sz_sem, c(list(d), case))
    info <- paste(names(case), unlist(case), collapse = " ")
    plug <- sz_quiet(ex, method = "plugin")
    expect_equal(plug@estimate, sz_closed(ex@a_paths, ex@b_paths, ex@sigma_mediators, ex@sigma_y), tolerance = 1e-12, info = info)
    expect_gt(abs(plug@estimate - plug@diagnostics$parallel$estimate_with_residual_correlation), 0.01)

    w <- sz_warnings(res <- pmed(ex, n_boot = 40, seed = 3))
    a <- seq_len(k)
    nm <- c(paste0("a", a), paste0("b", a))
    fy <- stats::lm(stats::reformulate(c("X", paste0("M", a)), "Y"), d)
    V <- ex@vcov[nm, nm]
    robust <- !is.null(case$se) || !is.null(case$estimator)
    if (robust) {
      # A real covariance, which stays.
      expect_gt(abs(V[1, 2]), 1e-4)
    } else {
      V[] <- 0
      diag(V)[a] <- diag(ex@vcov[nm, nm])[a]
      V[k + a, k + a] <- stats::vcov(fy)[paste0("M", a), paste0("M", a)]
    }
    # Independent `a` paths give tied eigenvalues, and rounding then decides the draws: draw from the very same matrix.
    used <- .stated_covariance(ex)$V
    if (robust) expect_null(used)
    if (robust) used <- V
    expect_equal(used, V, tolerance = 1e-8, info = info)
    set.seed(3)
    theta <- .draw_coefs(40, ex@estimates[nm], used)
    df <- c(60 - 2 - if (case$own) a else rep(0, k), 60 - 2 - k)
    scale <- vapply(df, function(v) stats::rchisq(40, v) / v, numeric(40))
    want <- vapply(1:40, function(i) {
      sz_closed(theta[i, a], theta[i, k + a], ex@sigma_mediators * sqrt(scale[i, a]), ex@sigma_y * sqrt(scale[i, k + 1]))
    }, 0)
    expect_equal(res@boot_estimates, want, tolerance = 1e-10, info = info)
    expect_equal(res@nie_boot_estimates, unname(rowSums(theta[, a] * theta[, k + a])), tolerance = 1e-10, info = info)
    expect_identical(res@diagnostics$parallel$residual_covariance, "stated_zero", info = info)
    expect_identical(res@diagnostics$parallel$draw_matrix, if (robust) "extract" else "least_squares", info = info)
    hit <- w[vapply(w, inherits, NA, "probmed_parallel_robust_se")]
    expect_length(hit, as.integer(robust))
    # The user stated the 0: no advice to add the covariance because of the standard errors.
    if (robust) expect_no_match(conditionMessage(hit[[1L]]), "include them")
    expect_false(any(vapply(w, inherits, NA, "probmed_fixed_residual_sd")), info = info)
  }
})

test_that("a stated 0 in an SEM and in lm() give the same P_med", {
  skip_if_not_installed("lavaan")
  d <- sz_data(k = 3)
  sz_state_sem()
  sem <- sz_sem(d, 3, own = TRUE)
  ls <- sz_stated(d, 3, own = TRUE)
  # The same divisor of the residual variances.
  sem@sigma_mediators <- ls@sigma_mediators
  sem@sigma_y <- ls@sigma_y
  expect_equal(sz_quiet(sem, method = "plugin")@estimate, sz_quiet(ls, method = "plugin")@estimate, tolerance = 1e-6)
})

test_that("an SEM that least squares does not reproduce runs with a stated 0, with fixed residual variances without medfit's record", {
  skip_if_not_installed("lavaan")
  sz_state_sem()
  d <- sz_data(200)
  d$M1[1:20] <- NA
  # With the record: test-residual-params.R.
  ex <- rp_without(sz_sem(d, missing = "fiml", fixed.x = FALSE))
  w <- sz_warnings(res <- pmed(ex, n_boot = 30, seed = 2))
  nm <- c("a1", "a2", "b1", "b2")
  set.seed(2)
  theta <- .draw_coefs(30, ex@estimates[nm], ex@vcov[nm, nm])
  want <- vapply(1:30, function(i) sz_closed(theta[i, 1:2], theta[i, 3:4], ex@sigma_mediators, ex@sigma_y), 0)
  expect_equal(res@boot_estimates, want, tolerance = 1e-12)
  expect_length(w[vapply(w, inherits, NA, "probmed_fixed_residual_sd")], 1L)
  expect_false(any(grepl("could not check whether the mediator residuals", vapply(w, conditionMessage, ""))))
  expect_identical(res@diagnostics$parallel$draw_matrix, "extract")
  # A label such as `m1_X` is no name of an lm() coefficient, so it gives no degrees of freedom.
  # With complete data, and a constraint that least squares does not have.
  model <- "M1 ~ m1_X*X\nM2 ~ m2_X*X\nY ~ X + y_1*M1 + y_1*M2\nM1 ~~ 0*M2"
  f <- lavaan::sem(model, sz_data(200))
  ex <- suppressWarnings(medfit::extract_mediation(f, treatment = "X", mediator = c("M1", "M2"), outcome = "Y", structure = "parallel"))
  w <- sz_warnings(pmed(rp_without(ex), n_boot = 5, seed = 2))
  expect_length(w[vapply(w, inherits, NA, "probmed_fixed_residual_sd")], 1L)
})

test_that("the other methods use a 0 stated in an SEM, and the warning gives facts", {
  skip_if_not_installed("lavaan")
  skip_if_not_installed("nloptr")
  d <- sz_data()
  plain <- sz_sem(d, cov = NA)
  mbco <- suppressWarnings(pmed(plain, method = "mbco"))
  sz_state_sem()
  ex <- sz_sem(d)
  for (m in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco")) {
    w <- sz_warnings(res <- pmed(ex, method = m, n_boot = 20, seed = 1))
    hit <- w[vapply(w, inherits, NA, sz_class)]
    expect_length(hit, 1L)
    # Facts only: no advice to change what the model states.
    expect_match(conditionMessage(hit[[1L]]), "are uncorrelated, and the 0 was used", fixed = TRUE)
    expect_no_match(conditionMessage(hit[[1L]]), "wrong|put the covariance|extract without")
    expect_output(print(res), "residuals: uncorrelated, as stated in the model")
    if (m == "nonparametric_bootstrap") {
      expect_equal(res@boot_estimates, sz_quiet(sz_stated(d), method = m, n_boot = 20, seed = 1)@boot_estimates, tolerance = 1e-10)
    }
    if (m == "mbco") {
      values <- function(r) c(r@estimate, r@ci_lower, r@ci_upper, r@nie_ci_lower, r@nie_ci_upper)
      expect_equal(values(res), values(mbco), tolerance = 1e-10)
      expect_false(any(grepl("Use method", vapply(w, conditionMessage, ""))))
    }
  }
  # Hardly correlated in the data: no warning.
  quiet <- sz_sem(sz_data(200, 0, seed = 2))
  w <- sz_warnings(res <- pmed(quiet, method = "plugin"))
  pd <- res@diagnostics$parallel
  expect_lt(abs(pd$estimate_with_residual_correlation - pd$estimate_independent_residuals), 0.01)
  expect_false(any(vapply(w, inherits, NA, sz_class)))
})

test_that("in an SEM only a 0 written for every pair counts", {
  skip_if_not(sz_sem_records(), "this medfit records no residual covariance of an SEM")
  d <- sz_data(k = 3)
  two <- sz_data()
  expect_true(.stated_zero_covariance(sz_sem(d, 3)))
  expect_true(.stated_zero_covariance(sz_sem(two, cov = NA, extract = list(residual_cov = M1 ~~ 0 * M2))))
  for (ex in list(sz_sem(two, cov = NA), sz_sem(two, cov = ""), sz_sem(two, cov = "0.2*"), sz_sem(d, 3, cov = c("0*", "", "")),
                  sz_sem(d, 3, cov = c("0*", "0*", NA)))) {
    expect_false(.stated_zero_covariance(ex))
  }
  # Without the line the correlation of the data is used, as before.
  expect_identical(sz_quiet(sz_sem(two, cov = NA), method = "plugin")@diagnostics$parallel$residual_covariance, "data")
})

test_that("robust standard errors of an SEM are recognized by medfit's record, not only by their values", {
  skip_if_not(sz_sem_records(), "this medfit records no residual covariance of an SEM")
  # Balanced data: the robust standard errors of the a paths equal the ordinary ones.
  d <- expand.grid(X = 0:1, u = -1:1, v = -1:1, w = -1:1, i = 1:2)
  d <- transform(d, M1 = X + u, M2 = X + 0.6 * u + 0.8 * v)
  d$Y <- with(d, M1 + M2 + w)
  ex <- sz_sem(d, se = "robust.huber.white")
  expect_true(.sem_least_squares(ex)$ordinary)
  w <- sz_warnings(res <- pmed(ex, n_boot = 40, seed = 3))
  nm <- c("a1", "a2", "b1", "b2")
  expect_gt(ex@vcov["a1", "a2"], 0.01)
  set.seed(3)
  theta <- .draw_coefs(40, ex@estimates[nm], ex@vcov[nm, nm])
  expect_equal(res@nie_boot_estimates, unname(rowSums(theta[, 1:2] * theta[, 3:4])), tolerance = 1e-12)
  expect_length(w[vapply(w, inherits, NA, "probmed_parallel_robust_se")], 1L)
  expect_identical(.stated_covariance(sz_sem(d))$draw_matrix, "least_squares")
})

test_that("with a stated 0 the variances are drawn also when the correlation in the data is not available", {
  skip_if_not_installed("lavaan")
  sz_state_sem()
  # Two residual degrees of freedom in the first model: too few for the correlation.
  d <- sz_data(10, k = 6)
  model <- "M1 ~ X + C1 + C2 + C3 + C4 + C5 + C6\nM2 ~ X\nY ~ X + M1 + M2\nM1 ~~ 0*M2"
  f <- suppressWarnings(lavaan::sem(model, d))
  ex <- suppressWarnings(medfit::extract_mediation(f, treatment = "X", mediator = c("M1", "M2"), outcome = "Y", structure = "parallel"))
  expect_false(.parallel_covariance(ex)$ok)
  used <- .stated_covariance(ex)
  expect_identical(as.numeric(used$df), c(2, 8, 6))
  w <- sz_warnings(res <- pmed(ex, n_boot = 30, seed = 3))
  expect_false(any(vapply(w, inherits, NA, "probmed_fixed_residual_sd")))
  nm <- c("a1", "a2", "b1", "b2")
  set.seed(3)
  theta <- .draw_coefs(30, ex@estimates[nm], used$V)
  scale <- vapply(c(2, 8, 6), function(v) stats::rchisq(30, v) / v, numeric(30))
  want <- vapply(1:30, function(i) {
    sz_closed(theta[i, 1:2], theta[i, 3:4], ex@sigma_mediators * sqrt(scale[i, 1:2]), ex@sigma_y * sqrt(scale[i, 3]))
  }, 0)
  expect_equal(res@boot_estimates, want, tolerance = 1e-10)
})
