# Several mediators with correlated residuals (tasks/SPEC-correlated-mediators-2026-12-30.md).

meds_of <- function(k) paste0("M", seq_len(k))

# `own` covariates for each mediator model; `R` is the residual correlation matrix.
cov_data <- function(n, R, a, b, own = 0, seed = 1) {
  set.seed(seed)
  k <- nrow(R)
  X <- rep(0:1, length.out = n)
  C <- matrix(stats::rnorm(n * k * own), n, k * own)
  colnames(C) <- if (own) paste0("C", seq_len(k), "_", rep(seq_len(own), each = k))
  M <- outer(X, a) + matrix(stats::rnorm(n * k), n) %*% chol(R)
  if (own) for (j in seq_len(k)) M[, j] <- M[, j] + 0.3 * rowSums(C[, startsWith(colnames(C), paste0("C", j, "_")), drop = FALSE])
  colnames(M) <- meds_of(k)
  data.frame(X, C, M, Y = drop(M %*% b) + 0.2 * X + stats::rnorm(n))
}

cov_extract <- function(d, k, own = FALSE) {
  fits <- lapply(seq_len(k), function(j) {
    stats::lm(stats::reformulate(c("X", if (own) grep(paste0("^C", j, "_"), names(d), value = TRUE)), meds_of(k)[j]), d)
  })
  medfit::extract_mediation(fits[[1]], model_y = stats::lm(stats::reformulate(c("X", meds_of(k)), "Y"), d), treatment = "X",
                            mediator = meds_of(k), mediator_models = fits[-1], structure = "parallel", data = d)
}

sem_extract <- function(d, k, extra = "", ...) {
  model <- c(paste(meds_of(k), "~ X"), paste("Y ~ X +", paste(meds_of(k), collapse = " + ")), extra)
  fit <- suppressWarnings(lavaan::sem(paste(model, collapse = "\n"), data = d, ...))
  medfit::extract_mediation(fit, treatment = "X", mediator = meds_of(k), outcome = "Y", structure = "parallel")
}

compound <- function(k, r) {
  R <- matrix(r, k, k)
  diag(R) <- 1
  R
}

quiet <- function(...) suppressWarnings(pmed(...))
ab <- function(ex) c(paste0("a", seq_along(ex@mediators)), paste0("b", seq_along(ex@mediators)))

test_that("P_med with a residual covariance is that of two independent worlds", {
  a <- c(0.5, 0.3, -0.4)
  b <- c(0.8, 0.6, 0.5)
  s <- c(1, 2, 0.5)
  R <- matrix(c(1, 0.6, 0.3, 0.6, 1, 0.5, 0.3, 0.5, 1), 3)
  set.seed(11)
  n <- 1e6
  world <- function(x) drop((outer(rep(x, n), a) + matrix(stats::rnorm(3 * n), n) %*% chol(R) %*% diag(s)) %*% b) + 0.7 * stats::rnorm(n)
  sim <- mean(world(2) > world(0))
  se <- sqrt(sim * (1 - sim) / n)
  expect_lt(abs(.pmed_parallel_closed(a, b, s, 0.7, 2, R) - sim), 4 * se)
  expect_gt(abs(.pmed_parallel_closed(a, b, s, 0.7, 2) - sim), 4 * se)
  expect_equal(.pmed_parallel_closed(a, b, s, 0.7, 2, diag(3)), .pmed_parallel_closed(a, b, s, 0.7, 2), tolerance = 1e-12)
})

test_that("one mediator that affects another: the plug-in is right for both together", {
  set.seed(12)
  n <- 1e6
  world <- function(x) {
    m1 <- 0.6 * x + stats::rnorm(n)
    m2 <- 0.3 * x + 0.9 * m1 + stats::rnorm(n)
    0.7 * m1 + 0.6 * m2 + stats::rnorm(n)
  }
  sim <- mean(world(1) > world(0))
  X <- rep(0:1, 2e5)
  M1 <- 0.6 * X + stats::rnorm(4e5)
  M2 <- 0.3 * X + 0.9 * M1 + stats::rnorm(4e5)
  r <- pmed(cov_extract(data.frame(X, M1, M2, Y = 0.7 * M1 + 0.6 * M2 + stats::rnorm(4e5)), 2), method = "plugin")
  expect_equal(r@estimate, sim, tolerance = 0.004)
  expect_gt(r@diagnostics$parallel$estimate_independent_residuals - sim, 0.02)
})

test_that("the residual correlation is right when the mediator models have different covariates", {
  R <- compound(2, 0.8)
  r <- vapply(1:150, function(s) {
    ex <- cov_extract(cov_data(40, R, c(0.5, 0.5), c(0.4, 0.4), own = 10, seed = s), 2, own = TRUE)
    usual <- .pmed_parallel_refit(ex)$m
    c(.parallel_covariance(ex)$r[1, 2], stats::cor(stats::resid(usual[[1]]), stats::resid(usual[[2]])))
  }, c(0, 0))
  expect_equal(mean(r[1, ]), 0.8, tolerance = 0.03)
  expect_lt(mean(r[2, ]), 0.65)
})

test_that("the draws use the covariance of the a paths across mediators", {
  d <- cov_data(80, compound(3, 0.6), c(0.5, 0.2, 0), c(0.4, 0.4, 0.4), own = 2, seed = 3)
  ex <- cov_extract(d, 3, own = TRUE)
  cv <- .parallel_covariance(ex)
  # Computed apart: a_j = w_j' M_j, and the residual covariance with the trace of the product of the projections.
  designs <- lapply(1:3, function(j) cbind(1, d$X, as.matrix(d[grep(paste0("^C", j, "_"), names(d))])))
  W <- vapply(designs, function(D) D %*% solve(crossprod(D))[, 2], numeric(80))
  P <- lapply(designs, function(D) diag(80) - D %*% solve(crossprod(D), t(D)))
  E <- vapply(1:3, function(j) drop(P[[j]] %*% d[[meds_of(3)[j]]]), numeric(80))
  shared <- outer(1:3, 1:3, Vectorize(function(i, j) sum(P[[i]] * P[[j]])))
  S <- crossprod(E) / shared
  V <- cv$V
  expect_equal(unname(V[1:3, 1:3]), unname(S * crossprod(W)), tolerance = 1e-8)
  expect_gt(stats::cov2cor(V)[1, 2], 0.3)
  expect_equal(V[4:6, 4:6], ex@vcov[ab(ex)[4:6], ab(ex)[4:6]])
  expect_true(all(V[1:3, 4:6] == 0))
  expect_equal(cv$nu, min(shared), tolerance = 1e-10)
  # The draws have it.
  r <- pmed(cov_extract(cov_data(100, compound(4, 0.5), rep(0, 4), rep(0.4, 4), seed = 4), 4), n_boot = 20000, seed = 1)
  e <- r@source_extract
  v <- .parallel_covariance(e)$V
  theta <- .draw_coefs(20000, e@estimates[ab(e)], v)
  expect_equal(stats::sd(r@ie_boot_estimates), stats::sd(rowSums(theta[, 1:4] * theta[, 5:8])), tolerance = 0.03)
  # medfit after 0.31.0 stores a covariance of the a paths itself.
  none <- e@vcov[ab(e), ab(e)]
  none[1:4, 1:4] <- diag(diag(none)[1:4])
  old <- .draw_coefs(20000, e@estimates[ab(e)], none)
  expect_gt(stats::sd(r@ie_boot_estimates), 1.2 * stats::sd(rowSums(old[, 1:4] * old[, 5:8])))
})

test_that("the residual scales are drawn with their degrees of freedom", {
  d <- cov_data(24, compound(3, 0.5), c(0.5, 0.4, 0.3), c(1, 1, 1), own = 1, seed = 5)
  ex <- cov_extract(d, 3, own = TRUE)
  cv <- .parallel_covariance(ex)
  # Coefficients without spread, so that only the scales vary.
  cv$V <- cv$V * 1e-24
  scale_of <- function(sy) {
    ex@sigma_y <- sy
    r <- .pmed_parallel_parametric_boot(ex, 0, 1, 40000, 0.95, 1, covariance = cv)
    (sum(ex@a_paths * ex@b_paths) / stats::qnorm(r@boot_estimates))^2 / 2
  }
  v <- ex@b_paths * ex@sigma_mediators
  # With other covariates in each model the mediators' part is no chi-square; that has a test of its own.
  same <- cov_extract(d, 3)
  same_cv <- .parallel_covariance(same)
  same_cv$V <- same_cv$V * 1e-24
  same@sigma_y <- 1e-8
  r <- .pmed_parallel_parametric_boot(same, 0, 1, 40000, 0.95, 1, covariance = same_cv)
  v <- same@b_paths * same@sigma_mediators
  q <- 22 * (sum(same@a_paths * same@b_paths) / stats::qnorm(r@boot_estimates))^2 / 2 / drop(v %*% same_cv$r %*% v)
  expect_equal(c(mean(q), stats::var(q) / 2), c(22, 22), tolerance = 0.04)
  expect_equal(stats::quantile(q, c(0.05, 0.95), names = FALSE), stats::qchisq(c(0.05, 0.95), 22), tolerance = 0.03)
  for (case in list( list(sy = 50, size = 2500, df = 24 - 5))) {
    q <- case$df * scale_of(case$sy) / case$size
    expect_equal(mean(q), case$df, tolerance = 0.02)
    expect_equal(stats::var(q), 2 * case$df, tolerance = 0.06)
    expect_equal(stats::quantile(q, c(0.05, 0.95), names = FALSE), stats::qchisq(c(0.05, 0.95), case$df), tolerance = 0.03)
  }
  expect_true(cv$nu > 19 && cv$nu < 21)
  expect_equal(cv$df_y, 19)
})

test_that("the nonparametric bootstrap computes the covariance again in every resample", {
  d <- cov_data(60, compound(3, 0.7), c(0.6, 0.6, 0.6), c(1, 1, 1), own = 1, seed = 6)
  ex <- cov_extract(d, 3, own = TRUE)
  r <- pmed(ex, method = "nonparametric_bootstrap", n_boot = 30, seed = 2)
  set.seed(2)
  oracle <- replicate(30, {
    b <- d[sample.int(60, 60, TRUE), ]
    f <- lapply(1:3, function(j) stats::lm(stats::reformulate(c("X", paste0("C", j, "_1")), meds_of(3)[j]), b))
    y <- stats::lm(Y ~ X + M1 + M2 + M3, b)
    P <- lapply(f, function(m) diag(60) - tcrossprod(qr.Q(m$qr)))
    s <- vapply(f, stats::sigma, 0)
    R <- outer(1:3, 1:3, Vectorize(function(i, j) sum(stats::resid(f[[i]]) * stats::resid(f[[j]])) / sum(P[[i]] * P[[j]]) / s[i] / s[j]))
    expect_gt(min(eigen(R, TRUE, TRUE)$values), 0)
    a <- vapply(f, function(m) stats::coef(m)[["X"]], 0)
    v <- stats::coef(y)[meds_of(3)] * vapply(f, stats::sigma, 0)
    stats::pnorm(sum(a * stats::coef(y)[meds_of(3)]) / sqrt(2 * drop(v %*% R %*% v) + 2 * stats::sigma(y)^2))
  })
  expect_equal(r@boot_estimates, oracle, tolerance = 1e-10)
  expect_identical(r@diagnostics$parallel$residual_covariance, "data")
})

test_that("SEM fits with ordinary standard errors get the matrix of least squares, whatever covariances they estimate", {
  skip_if_not_installed("lavaan")
  R <- compound(3, 0.6)
  d <- cov_data(200, R, c(0.8, -0.8, 0.3), c(0.1, 0.2, 0.1), seed = 7)
  lm_fit <- .parallel_covariance(cov_extract(d, 3))
  expect_identical(lm_fit$draw_matrix, "extract+correlation")
  all <- "M1 ~~ M2 + M3\nM2 ~~ M3"
  fits <- list(none = sem_extract(d, 3), some = sem_extract(d, 3, "M1 ~~ M2"), all = sem_extract(d, 3, all),
               zero = sem_extract(d, 3, "M1 ~~ 0*M2"), observed = sem_extract(d, 3, information = "observed"),
               wishart = sem_extract(d, 3, all, likelihood = "wishart"))
  for (nm in names(fits)) {
    cv <- .parallel_covariance(fits[[nm]])
    expect_identical(cv$draw_matrix, "least_squares", info = nm)
    # lavaan divides by n, or n - 1.
    expect_equal(unname(cv$V), unname(lm_fit$V), tolerance = 0.011, info = nm)
    expect_equal(cv$r, lm_fit$r, tolerance = 1e-6, info = nm)
    # With medfit's record, a 0 for one pair and nothing for the others stops (test-model-covariances.R).
    if (nm == "zero" && !is.null(.covariance_record(fits$zero))) next
    expect_no_match(testthat::capture_warnings(pmed(fits[[nm]], n_boot = 10, seed = 1)), "robust|correlated|independent", info = nm)
  }
  # The b block of a fit without covariances is wrong; the interval must not have it.
  own <- fits$none@vcov[ab(fits$none), ab(fits$none)]
  expect_lt(own["b1", "b1"], 0.8 * lm_fit$V["b1", "b1"])
  width <- function(ex) stats::sd(quiet(ex, n_boot = 20000, seed = 1)@ie_boot_estimates)
  expect_equal(width(fits$none), width(cov_extract(d, 3)), tolerance = 0.03)
  spliced <- .parallel_covariance(fits$none)$V
  spliced[4:6, 4:6] <- own[4:6, 4:6]
  z <- .draw_coefs(20000, fits$none@estimates[ab(fits$none)], spliced)
  expect_lt(stats::sd(rowSums(z[, 1:3] * z[, 4:6])), 0.9 * width(fits$none))
})

test_that("robust, bootstrap and clustered standard errors of an SEM are kept, with a warning", {
  skip_if_not_installed("lavaan")
  d <- cov_data(150, compound(2, 0.5), c(0.5, 0.5), c(0.4, 0.4), seed = 8)
  d10 <- d[rep(1:150, each = 5), ]
  d10$id <- rep(1:150, each = 5)
  fits <- list(MLR = sem_extract(d, 2, "M1 ~~ M2", estimator = "MLR"), MLM = sem_extract(d, 2, "", estimator = "MLM"),
               bootstrap = sem_extract(d, 2, "M1 ~~ M2", se = "bootstrap", bootstrap = 50),
               cluster = sem_extract(d10, 2, "M1 ~~ M2", cluster = "id"))
  for (nm in names(fits)) {
    ex <- fits[[nm]]
    cv <- .parallel_covariance(ex)
    expect_identical(cv$draw_matrix, "extract", info = nm)
    expect_identical(cv$V, ex@vcov[ab(ex), ab(ex)], info = nm)
    w <- expect_warning(r <- suppressWarnings(pmed(ex, n_boot = 10, seed = 1), classes = "simpleWarning"),
                        class = "probmed_parallel_robust_se")
    # The advice to write the line is for a model that lacks it, when medfit's record shows that.
    advice <- nm == "MLM" || is.null(.covariance_record(ex))
    expect_identical(grepl("M1 ~~ M2", conditionMessage(w), fixed = TRUE), advice, info = nm)
    expect_identical(r@diagnostics$parallel$residual_covariance, "data", info = nm)
    # The plug-in has no interval.
    expect_no_match(testthat::capture_warnings(pmed(ex, method = "plugin")), "standard errors", info = nm)
  }
})

test_that("without a usable covariance the numbers are the old ones, with a warning", {
  d <- cov_data(100, compound(2, 0.85), c(0.5, 0.5), c(0.4, 0.4), own = 0, seed = 9)
  d$C1 <- stats::rnorm(100)
  ex <- cov_extract(d, 2)
  no_data <- ex
  no_data@data <- NULL
  cases <- list(no_data = no_data, poly = extract_parallel(d, covariates = "poly(C1, 2)"))
  if (requireNamespace("lavaan", quietly = TRUE)) {
    small <- cov_data(12, compound(2, 0.5), c(0.5, 0.5), c(0.4, 0.4), seed = 10)
    v <- stats::deviance(stats::lm(Y ~ X + M1 + M2, small)) * mean(c(1 / 12, 1 / 8))
    gap <- d
    gap$M1[1:15] <- NA
    # Without medfit's record, as in extracts of an older medfit.
    bare <- function(e) {
      if (!is.null(.covariance_record(e))) e@residual_cov <- NULL
      e
    }
    cases <- c(cases, lapply(list(
      fixed = sem_extract(d, 2, "M1 ~~ 0.4*M2"),
      # Inside the band that the refit check of the other methods accepts.
      in_band = sem_extract(small, 2, paste0("Y ~~ ", v, "*Y")),
      fiml = sem_extract(gap, 2, missing = "fiml", fixed.x = FALSE)
    ), bare))
  }
  for (nm in names(cases)) {
    e <- cases[[nm]]
    w <- testthat::capture_warnings(r <- pmed(e, n_boot = 200, seed = 3))
    expect_match(w, "could not check whether the mediator residuals are correlated", all = FALSE, info = nm)
    set.seed(3)
    z <- .draw_coefs(200, e@estimates[ab(e)], e@vcov[ab(e), ab(e)])
    s <- sqrt(2 * drop(z[, 3:4]^2 %*% e@sigma_mediators^2) + 2 * e@sigma_y^2)
    expect_equal(r@boot_estimates, stats::pnorm(rowSums(z[, 1:2] * z[, 3:4]) / s), tolerance = 1e-12, info = nm)
    expect_identical(r@diagnostics$parallel$residual_covariance, "independent", info = nm)
  }
})

test_that("a factor treatment or covariate gives the numbers of 0/1 columns", {
  d <- cov_data(150, compound(2, 0.8), c(0.6, 0.5), c(0.7, 0.6), seed = 21)
  d$arm <- factor(d$X, labels = c("control", "treated"))
  d$G <- factor(rep(c("a", "b", "c"), 50))
  d$z1 <- as.numeric(d$G == "b")
  d$z2 <- as.numeric(d$G == "c")
  d$C <- stats::rnorm(150)
  extract <- function(x, treatment, covariates) {
    f <- function(y, more = NULL) stats::lm(stats::reformulate(c(x, covariates, more), y), d)
    medfit::extract_mediation(f("M1"), model_y = f("Y", meds_of(2)), treatment = treatment, mediator = meds_of(2),
                              mediator_models = list(f("M2")), structure = "parallel", data = d)
  }
  run <- function(...) expect_no_warning(pmed(extract(...), n_boot = 500, seed = 1))
  plain <- run("X", "X", c("z1", "z2", "C"))
  expect_gt(plain@diagnostics$parallel$estimate_independent_residuals - plain@diagnostics$parallel$estimate_with_residual_correlation, 0.01)
  for (r in list(run("arm", "armtreated", c("z1", "z2", "C")), run("X", "X", c("G", "C")), run("arm", "armtreated", c("G", "C")))) {
    expect_identical(r@diagnostics$parallel$residual_covariance, "data")
    expect_equal(r@diagnostics$parallel$estimate_with_residual_correlation, plain@diagnostics$parallel$estimate_with_residual_correlation, tolerance = 1e-8)
    # A sign of an eigenvector can differ between the codings.
    expect_equal(c(r@ci_lower, r@ci_upper), c(plain@ci_lower, plain@ci_upper), tolerance = 0.03)
  }
  v <- .parallel_covariance(extract("arm", "armtreated", c("G", "C")))
  expect_equal(unname(v$V), unname(.parallel_covariance(extract("X", "X", c("z1", "z2", "C")))$V), tolerance = 1e-8)
  # The check, not the label, decides: an extract that it cannot confirm keeps the old numbers.
  odd <- extract("X", "X", c("G", "C"))
  odd@source_package <- NA_character_
  expect_false(.parallel_covariance(odd)$ok)
})

test_that("a factor in the outcome model only does not stop the repair", {
  d <- cov_data(120, compound(2, 0.7), c(0.5, 0.5), c(0.8, 0.8), seed = 11)
  d$G <- factor(rep(1:3, 40))
  fits <- lapply(meds_of(2), function(m) stats::lm(stats::reformulate("X", m), d))
  ex <- medfit::extract_mediation(fits[[1]], model_y = stats::lm(Y ~ X + M1 + M2 + G, d), treatment = "X", mediator = meds_of(2),
                                  mediator_models = fits[2], structure = "parallel", data = d)
  cv <- .parallel_covariance(ex)
  expect_true(cv$ok)
  expect_equal(cv$df_y, 120 - 6)
  expect_identical(pmed(ex, n_boot = 20, seed = 1)@diagnostics$parallel$residual_covariance, "data")
})

test_that("only mbco still warns about correlated residuals, and its numbers do not use them", {
  skip_if_not_installed("nloptr")
  ex <- cov_extract(cov_data(200, compound(4, 0.5), rep(0.5, 4), rep(0.6, 4), seed = 12), 4)
  for (m in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap")) {
    r <- expect_no_warning(pmed(ex, method = m, n_boot = 20, seed = 1))
    p <- r@diagnostics$parallel
    expect_identical(p$residual_covariance, "data")
    expect_gt(p$estimate_independent_residuals - p$estimate_with_residual_correlation, 0.01)
    expect_null(p$interval_too_narrow)
    expect_output(print(r), "residual correlation: largest")
    expect_no_match(paste(utils::capture.output(print(r)), collapse = " "), "independent residuals assumed")
  }
  expect_equal(quiet(ex, method = "plugin")@estimate, p$estimate_with_residual_correlation)
  w <- testthat::capture_warnings(r <- pmed(ex, method = "mbco"))
  expect_length(w, 1L)
  expect_match(w, "parametric_bootstrap")
  expect_identical(r@diagnostics$parallel$residual_covariance, "independent")
  expect_equal(r@estimate, r@diagnostics$parallel$estimate_independent_residuals, tolerance = 1e-10)
  expect_output(print(r), "independent residuals assumed")
})

test_that("extreme correlations, paths that cancel, units, order and contrast", {
  for (rho in c(0.999999, -0.999999)) {
    d <- cov_data(100, compound(2, rho), c(0.5, 0.5), c(1, -sign(rho)), seed = 13)
    d$Y <- d$M1 - sign(rho) * d$M2 + 0.001 * stats::rnorm(100)
    r <- quiet(cov_extract(d, 2), method = "plugin")
    v <- r@source_extract@b_paths * r@source_extract@sigma_mediators
    E <- stats::resid(stats::lm(cbind(M1, M2) ~ X, d))
    direct <- stats::sd(drop(E %*% r@source_extract@b_paths)) * sqrt(99 / 98)
    z <- r@ie_estimate / sqrt(2 * direct^2 + 2 * r@source_extract@sigma_y^2)
    expect_equal(r@estimate, stats::pnorm(z), tolerance = 1e-6)
    expect_true(all(is.finite(quiet(cov_extract(d, 2), n_boot = 50, seed = 1)@boot_estimates)))
  }
  d <- cov_data(100, compound(3, 0.6), c(0.5, 0.2, -0.3), c(0.4, 0.7, 0.1), seed = 14)
  base <- pmed(cov_extract(d, 3), n_boot = 4000, seed = 1)
  scaled <- d
  scaled$M1 <- d$M1 * 1e6
  scaled$M3 <- d$M3 * 1e-6
  # The eigenvectors behind the draws can change sign, so compare the interval and not each draw.
  other <- pmed(cov_extract(scaled, 3), n_boot = 4000, seed = 1)
  expect_equal(c(other@estimate, other@ci_lower, other@ci_upper), c(base@estimate, base@ci_lower, base@ci_upper), tolerance = 0.01)
  expect_equal(.parallel_covariance(cov_extract(scaled, 3))$r, .parallel_covariance(cov_extract(d, 3))$r, tolerance = 1e-8)
  swapped <- stats::setNames(d, c("X", "M3", "M2", "M1", "Y"))
  expect_equal(pmed(cov_extract(swapped, 3), method = "plugin")@estimate, pmed(cov_extract(d, 3), method = "plugin")@estimate)
  back <- pmed(cov_extract(d, 3), n_boot = 4000, seed = 1, x_ref = 1, x_value = 0)
  expect_equal(back@boot_estimates, 1 - base@boot_estimates, tolerance = 1e-12)
  expect_equal(c(back@nie_ci_lower, back@nie_ci_upper), -c(base@nie_ci_upper, base@nie_ci_lower), tolerance = 1e-12)
  expect_true(all(quiet(cov_extract(d, 3), n_boot = 10, seed = 1, x_ref = 0, x_value = 0)@boot_estimates == 0.5))
})

test_that("small samples: fewer degrees of freedom than mediators, too few, and resamples without a correlation", {
  # 8 rows and 5 columns in each model leave 3 degrees of freedom each, and fewer in common.
  d <- cov_data(8, compound(2, 0.5), c(0.5, 0.5), c(0.4, 0.4), own = 3, seed = 15)
  ex <- cov_extract(d, 2, own = TRUE)
  cv <- .parallel_covariance(ex)
  expect_false(cv$ok)
  expect_match(cv$reason, "degrees of freedom")
  expect_warning(r <- pmed(ex, n_boot = 20, seed = 1), "degrees of freedom")
  expect_true(all(is.finite(r@boot_estimates)))
  # 6 mediators with 5 degrees of freedom for their residuals: no Wishart matrix has an inverse here.
  few <- cov_data(20, compound(6, 0.3), rep(0.5, 6), rep(0.4, 6), seed = 16)
  few <- cbind(few, C = matrix(stats::rnorm(20 * 13), 20))
  names(few) <- make.names(names(few))
  fits <- lapply(meds_of(6), function(m) stats::lm(stats::reformulate(c("X", grep("^C", names(few), value = TRUE)), m), few))
  few <- medfit::extract_mediation(fits[[1]], model_y = stats::lm(stats::reformulate(c("X", meds_of(6)), "Y"), few), treatment = "X",
                                   mediator = meds_of(6), mediator_models = fits[-1], structure = "parallel", data = few)
  expect_equal(.parallel_covariance(few)$nu, 5)
  expect_true(all(is.finite(quiet(few, n_boot = 50, seed = 1)@boot_estimates)))
  # A resample whose correlation is undefined fails as a whole.
  ok <- cov_extract(cov_data(50, compound(2, 0.5), c(0.5, 0.5), c(0.4, 0.4), seed = 17), 2)
  calls <- 0
  real <- .mediator_correlation
  bad <- with_mocked_bindings(
    quiet(ok, method = "nonparametric_bootstrap", n_boot = 20, seed = 1),
    .mediator_correlation = function(...) {
      calls <<- calls + 1
      out <- real(...)
      if (calls == 5) out$r[] <- NaN
      out
    }, .package = "probmed"
  )
  expect_identical(bad@diagnostics$interval_status, "bootstrap_incomplete")
  expect_equal(bad@diagnostics$failures[["nonfinite"]], 1L)
  expect_equal(bad@estimate, pmed(ok, method = "plugin")@estimate)
})

test_that("models fitted to different rows keep the old numbers", {
  d <- cov_data(60, compound(2, 0.5), c(0.5, 0.5), c(0.4, 0.4), own = 1, seed = 18)
  ex <- cov_extract(d, 2, own = TRUE)
  d$C1_1[1] <- NA
  ex@data <- d
  expect_match(.parallel_covariance(ex, a_paths = FALSE)$reason, "different rows")
})

test_that("the covariance moves no random numbers, and confint() uses the draws", {
  ex <- cov_extract(cov_data(80, compound(2, 0.5), c(0.5, 0.5), c(0.4, 0.4), seed = 19), 2)
  set.seed(5)
  before <- .Random.seed
  pmed(ex, method = "plugin")
  expect_identical(.Random.seed, before)
  r <- pmed(ex, n_boot = 1000, seed = 1)
  expect_equal(unname(unlist(confint(r, level = 0.8)[1, ])), stats::quantile(r@boot_estimates, c(0.1, 0.9), names = FALSE), tolerance = 1e-12)
})

test_that("the rounding safeguard sees outcome contributions that cancel", {
  d <- cov_data(100, compound(2, 0.999999), c(0.5, 0.5), c(1, -1), seed = 20)
  d$Y <- d$M1 - d$M2 + 0.001 * stats::rnorm(100)
  ex <- cov_extract(d, 2)
  cv <- .parallel_covariance(ex)
  spread <- .equation_designs(ex, r = cv$r)[[1]]$spread
  expect_lt(spread, 0.01 * .equation_designs(ex)[[1]]$spread)
})

# --- Review of the build by Codex ---

test_that("resamples that a mediator model fits exactly are failed draws", {
  # 40 rows and 22 columns in each model: some resamples have too few distinct rows; their residuals are rounding noise.
  ex <- cov_extract(cov_data(40, compound(2, 0.8), c(0.5, 0.5), c(0.4, 0.4), own = 20, seed = 15), 2, own = TRUE)
  r <- quiet(ex, method = "nonparametric_bootstrap", n_boot = 200, seed = 23)
  set.seed(23)
  few <- replicate(200, length(unique(sample.int(40, 40, TRUE)))) - 22 < 3
  expect_gt(sum(few), 2)
  expect_identical(is.na(r@boot_estimates), few)
  expect_identical(is.na(r@ie_boot_estimates), few)
  # A few of them lose rank as well.
  expect_equal(sum(r@diagnostics$failures), sum(few))
  expect_identical(r@diagnostics$interval_status, "bootstrap_incomplete")
  expect_true(all(is.na(c(r@ci_lower, r@nie_ci_lower))))
  # The default method has its interval.
  expect_true(all(is.finite(c(quiet(ex, n_boot = 50, seed = 1)@ci_lower))))
})

test_that("mediator models without an intercept keep their own residuals", {
  set.seed(24)
  X <- rep(c(-0.5, 0.5), 20)
  U <- stats::rnorm(40)
  d <- data.frame(X, M1 = 3 + 0.5 * X + U, M2 = -2 + 0.5 * X + 0.7 * U + stats::rnorm(40))
  d$Y <- d$M1 + d$M2 + stats::rnorm(40)
  f1 <- stats::lm(M1 ~ 0 + X, d)
  f2 <- stats::lm(M2 ~ 0 + X, d)
  ex <- medfit::extract_mediation(f1, model_y = stats::lm(Y ~ X + M1 + M2, d), treatment = "X", mediator = meds_of(2),
                                  mediator_models = list(f2), structure = "parallel", data = d)
  E <- cbind(stats::resid(f1), stats::resid(f2))
  r <- sum(E[, 1] * E[, 2]) / sqrt(prod(colSums(E^2)))
  cv <- .parallel_covariance(ex)
  expect_equal(c(cv$r[1, 2], cv$nu), c(r, 39), tolerance = 1e-10)
  # The record of the coefficients is what tells it; without it the residual SDs do.
  bare <- ex
  bare@estimates <- unname(ex@estimates)
  expect_false(.parallel_covariance(bare)$ok)
})

test_that("a predictor that lm() left out does not change the draws", {
  d <- cov_data(80, compound(2, 0.6), c(0.5, 0.5), c(0.4, 0.4), seed = 25)
  d$control <- 1 - d$X
  # In one model only: the treatment is then projected out of itself there.
  f <- list(stats::lm(M1 ~ X + control, d), stats::lm(M2 ~ X, d))
  ex <- medfit::extract_mediation(f[[1]], model_y = stats::lm(Y ~ X + M1 + M2, d), treatment = "X", mediator = meds_of(2),
                                  mediator_models = f[2], structure = "parallel", data = d)
  expect_equal(.parallel_covariance(ex)$V, .parallel_covariance(cov_extract(d, 2))$V, tolerance = 1e-8)
})

test_that("records that lack the treatment, or that the refit check cannot confirm, fall back", {
  d <- cov_data(60, compound(2, 0.6), c(0.5, 0.5), c(0.4, 0.4), seed = 26)
  bad <- cov_extract(d, 2)
  bad@mediator_predictors <- list(character(0), character(0))
  bad@estimates <- unname(bad@estimates)
  expect_no_error(r <- quiet(bad, method = "plugin"))
  expect_equal(r@estimate, .pmed_parallel_closed(bad@a_paths, bad@b_paths, bad@sigma_mediators, bad@sigma_y, 1))
  d$G <- factor(rep(c("a", "b", "c"), 20))
  odd <- extract_parallel(d, covariates = "G")
  expect_length(.checked_designs(odd), 2L)
  odd@source_package <- NA_character_
  expect_null(.checked_designs(odd))
  none <- cov_extract(d, 2)
  none@data <- NULL
  expect_identical(quiet(none, n_boot = 10, seed = 1)@diagnostics$parallel$draw_matrix, "extract")
})

test_that("the refitting methods stop for models without an intercept, also with centered variables", {
  # Centering makes the slopes and residual SDs agree with those of a refit with an intercept, but not in a resample.
  set.seed(27)
  X <- rep(c(-0.5, 0.5), 20)
  U <- stats::rnorm(40)
  d <- data.frame(X, M1 = 0.5 * X + U, M2 = 0.5 * X + 0.7 * U + stats::rnorm(40))
  d$Y <- d$M1 + d$M2 + stats::rnorm(40)
  d[] <- lapply(d, function(v) v - mean(v))
  extract <- function(m, y) {
    f <- lapply(meds_of(2), function(v) stats::lm(stats::reformulate("X", v, intercept = m), d))
    medfit::extract_mediation(f[[1]], model_y = stats::lm(stats::reformulate(c("X", meds_of(2)), "Y", intercept = y), d), treatment = "X",
                              mediator = meds_of(2), mediator_models = f[2], structure = "parallel", data = d)
  }
  for (method in c("nonparametric_bootstrap", "mbco")) {
    expect_error(pmed(extract(FALSE, TRUE), method = method, n_boot = 10, seed = 1), "without an intercept")
    expect_error(pmed(extract(TRUE, FALSE), method = method, n_boot = 10, seed = 1), "without an intercept")
  }
  expect_no_error(pmed(extract(FALSE, FALSE), n_boot = 10, seed = 1))
  expect_no_error(pmed(extract(TRUE, TRUE), method = "nonparametric_bootstrap", n_boot = 10, seed = 1))
})

test_that("residuals that are only rounding error have no correlation", {
  set.seed(28)
  B <- 1e3 + stats::rnorm(60)
  X <- cbind(`(Intercept)` = 1, X = rep(0:1, 30), B = B)
  design <- function(y) list(X = X, y = y, rows = as.character(1:60))
  other <- B + stats::rnorm(60)
  expect_true(is.nan(.mediator_correlation(list(design(B + 2), design(other)))$r[1, 2]))
  expect_true(is.finite(.mediator_correlation(list(design(B + 1e-6 * stats::rnorm(60)), design(other)))$r[1, 2]))
})

test_that("a covariate that one mediator model leaves out does not distort the covariance", {
  # medfit's case: A affects M2, and only the model of M1 has it; and one that two models leave out.
  n <- 4000
  set.seed(30)
  X <- rep(0:1, n / 2)
  A <- stats::rnorm(n)
  B <- stats::rnorm(n)
  U <- matrix(stats::rnorm(3 * n), n) %*% chol(compound(3, 0.8))
  d <- data.frame(X, A, B, M1 = X + A + B + U[, 1], M2 = X + A + B + U[, 2], M3 = X + A + B + U[, 3])
  d$Y <- d$M1 + d$M2 + d$M3 + stats::rnorm(n)
  extract <- function(meds, covariates) {
    f <- lapply(seq_along(meds), function(j) stats::lm(stats::reformulate(c("X", covariates[[j]]), meds[j]), d))
    medfit::extract_mediation(f[[1]], model_y = stats::lm(stats::reformulate(c("X", meds), "Y"), d), treatment = "X", mediator = meds,
                              mediator_models = f[-1], structure = "parallel", data = d)
  }
  value <- function(ex, i, j) .parallel_covariance(ex)$r[i, j] * prod(ex@sigma_mediators[c(i, j)])
  expect_equal(value(extract(c("M1", "M2"), list("A", "B")), 1, 2), 0.8, tolerance = 0.08)
  # M1 and M2 leave both out: their residuals share the variance 2 of A + B.
  three <- extract(c("M1", "M2", "M3"), list(NULL, NULL, c("A", "B")))
  expect_equal(value(three, 1, 2), 2.8, tolerance = 0.08)
  expect_equal(value(three, 1, 3), 0.8, tolerance = 0.08)
})

test_that("a correlation matrix that is not positive semidefinite becomes one", {
  found <- 0
  for (s in 1:40) {
    ex <- cov_extract(cov_data(24, compound(2, 0.9), c(0.5, 0.5), c(0.4, 0.4), own = 8, seed = s), 2, own = TRUE)
    f <- .pmed_parallel_refit(ex)$m
    P <- lapply(f, function(m) diag(24) - tcrossprod(qr.Q(m$qr)))
    raw <- sum(stats::resid(f[[1]]) * stats::resid(f[[2]])) / sum(P[[1]] * P[[2]]) / prod(ex@sigma_mediators)
    r <- .parallel_covariance(ex)$r
    if (abs(raw) > 1) {
      found <- found + 1
      expect_equal(r[1, 2], sign(raw), tolerance = 1e-8)
      expect_true(all(is.finite(quiet(ex, n_boot = 20, seed = 1)@boot_estimates)))
    } else {
      expect_equal(r[1, 2], raw, tolerance = 1e-10)
    }
    expect_equal(diag(r), c(1, 1))
  }
  expect_gt(found, 3)
})

test_that("a covariance between the a paths that medfit already stores is replaced, not counted twice", {
  # medfit plans to fill this block for lm() fits.
  ex <- cov_extract(cov_data(80, compound(2, 0.6), c(0.5, 0.5), c(0.4, 0.4), own = 2, seed = 29), 2, own = TRUE)
  filled <- ex
  v <- filled@vcov
  for (nm in list(c("a1", "a2"), c("m1_X", "m2_X"), c("a1", "m2_X"), c("m1_X", "a2"))) {
    v[nm[1], nm[2]] <- v[nm[2], nm[1]] <- 0.5 * sqrt(v["a1", "a1"] * v["a2", "a2"])
  }
  filled@vcov <- v
  expect_identical(.parallel_covariance(filled)$V, .parallel_covariance(ex)$V)
  expect_no_warning(r <- pmed(filled, n_boot = 100, seed = 1))
  expect_identical(r@boot_estimates, pmed(ex, n_boot = 100, seed = 1)@boot_estimates)
  expect_equal(r@diagnostics$refit_verified, TRUE)
})

test_that("with other covariates in each model the variance draws are those of repeated data", {
  # Paths of opposite sign and a correlation of .9: the covariances that nearly cancel are the least certain part.
  d <- cov_data(60, compound(3, 0.9), c(0.8, 0.2, 0.1), c(1, -1, 0.3), own = 5, seed = 31)
  ex <- cov_extract(d, 3, own = TRUE)
  cv <- .parallel_covariance(ex)
  b <- c(1, -1, 0.3)
  drawn <- .draw_mediator_variance(matrix(b, 20000, 3, byrow = TRUE), ex@sigma_mediators, cv)
  # New errors with the estimated covariance, and the package's estimate from their residuals.
  Om <- cv$r * tcrossprod(ex@sigma_mediators)
  root <- chol(Om)
  designs <- lapply(.pmed_parallel_refit(ex)$m, .fit_design)
  set.seed(1)
  again <- replicate(4000, {
    E <- matrix(stats::rnorm(180), 60) %*% root
    est <- .mediator_correlation(lapply(1:3, function(j) list(X = designs[[j]]$X, y = E[, j], rows = designs[[j]]$rows)))$r
    s <- vapply(1:3, function(j) sqrt(sum(stats::lm.fit(designs[[j]]$X, E[, j])$residuals^2) / 53), 0)
    .mediator_variance(b, s, est)
  })
  expect_equal(mean(drawn), mean(again), tolerance = 0.05)
  expect_equal(stats::sd(drawn), stats::sd(again), tolerance = 0.05)
  expect_equal(stats::quantile(drawn, c(0.05, 0.5, 0.95), names = FALSE), stats::quantile(again, c(0.05, 0.5, 0.95), names = FALSE),
               tolerance = 0.08)
  # One chi-square with the smallest trace is too certain.
  expect_gt(stats::sd(drawn), 1.25 * drop((b * ex@sigma_mediators) %*% cv$r %*% (b * ex@sigma_mediators)) * sqrt(2 / cv$nu))
})

test_that("three residual degrees of freedom count as three", {
  hits <- vapply(1:30, function(s) {
    set.seed(s)
    X <- cbind(1, matrix(stats::rnorm(32), 8))
    is.finite(.mediator_correlation(lapply(1:2, function(j) list(X = X, y = stats::rnorm(8), rows = as.character(1:8))))$r[1, 2])
  }, NA)
  expect_true(all(hits))
})

test_that("a covariate with a large offset, such as a timestamp, does not change the correlation", {
  set.seed(15)
  X <- rep(0:1, 100)
  time <- rep(1:100, each = 2)
  M1 <- 2 * X + time / 5 + stats::rnorm(200)
  M2 <- 2 * X + time / 5 + stats::rnorm(200)
  Y <- M1 + M2 + stats::rnorm(200)
  run <- function(offset) {
    d <- data.frame(X, M1, M2, Y, time = time + offset)
    # glm() keeps the covariate, lm() and qr() with their default tolerance leave it out.
    ex <- medfit::extract_mediation(stats::glm(M1 ~ X + time, data = d), model_y = stats::glm(Y ~ X + M1 + M2, data = d),
                                    mediator_models = list(stats::glm(M2 ~ X + time, data = d)), treatment = "X",
                                    mediator = meds_of(2), structure = "parallel", data = d)
    cv <- .parallel_covariance(ex)
    c(r = cv$r[1, 2], nu = cv$nu, cos_w = cv$cos_w[1, 2], plugin = quiet(ex, method = "plugin")@estimate,
      limits = { r <- quiet(ex, n_boot = 200, seed = 1); c(r@ci_lower, r@ci_upper) })
  }
  far <- run(1e9)
  near <- run(0)
  limits <- c("limits1", "limits2")
  expect_equal(far[setdiff(names(far), limits)], near[setdiff(names(near), limits)], tolerance = 1e-5)
  # Rounding can change the draws that a seed gives (seen on r-universe's Linux), so the limits agree only within
  # simulation error: their standard deviation over seeds is 0.0015 to 0.0026.
  expect_lt(max(abs(far[limits] - near[limits])), 0.01)
  expect_lt(abs(far[["r"]]), 0.1)
})

test_that("the outcome variance has the degrees of freedom of the outcome model", {
  d <- cov_data(200, compound(2, 0.4), c(0.5, 0.5), c(0.5, 0.5), seed = 6)
  part <- d
  part$Y[-(1:16)] <- NA
  ex <- suppressWarnings(medfit::extract_mediation(stats::lm(M1 ~ X, part), model_y = stats::lm(Y ~ X + M1 + M2, part), treatment = "X",
                                                   mediator = meds_of(2), mediator_models = list(stats::lm(M2 ~ X, part)),
                                                   structure = "parallel"))
  skip_if(!isTRUE(.parallel_covariance(ex)$ok), "no covariance for this extract")
  if (is.na(.equation_record(ex)$y$rows) && !"Y" %in% names(ex@data)) {
    # Neither medfit's record nor the data show the rows: the variance stays fixed, with a warning.
    expect_identical(.parallel_covariance(ex)$df_y, NA_real_)
    expect_warning(pmed(ex, n_boot = 20, seed = 1), class = "probmed_fixed_residual_sd") |> suppressWarnings()
  } else {
    expect_identical(.parallel_covariance(ex)$df_y, 12)
  }
  full <- cov_extract(d, 2)
  expect_identical(.parallel_covariance(full)$df_y, 196)
})

test_that("a label such as `m1_X` in a lavaan model does not switch the correlation off", {
  skip_if_not_installed("lavaan")
  d <- cov_data(200, compound(2, 0.5), c(0.5, 0.5), c(0.5, 0.5), seed = 7)
  run <- function(label) {
    f <- lavaan::sem(paste0("M1 ~ ", label, "*X\nM2 ~ X\nY ~ M1 + M2 + X\nM1 ~~ M2"), d)
    r <- quiet(medfit::extract_mediation(f, treatment = "X", mediator = meds_of(2), outcome = "Y", structure = "parallel"), n_boot = 50, seed = 1)
    c(r@estimate, r@ci_lower, r@ci_upper)
  }
  expect_equal(run("m1_X"), run("zz"))
})
