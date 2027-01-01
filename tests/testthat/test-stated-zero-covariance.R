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
    expect_output(print(res), "residuals: independent, as stated in the model")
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
    expect_output(print(res), "residuals: independent, as stated in the model")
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
