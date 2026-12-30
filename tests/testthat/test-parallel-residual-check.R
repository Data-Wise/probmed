# The correlated-residual check of parallel models must not be skipped in silence (#247). The check itself
# is the one of 0.7.4: rebuilding more models went wrong in ways the extract cannot reveal.
# Codex review data: residual correlation about -0.94.

residual_check_data <- function(n = 500) {
  set.seed(79)
  X <- stats::rbinom(n, 1, 0.5)
  G <- factor(sample(letters[1:3], n, TRUE))
  u <- stats::rnorm(n)
  C <- stats::rnorm(n)
  M1 <- 0.8 * X + u
  M2 <- 0.7 * X - 0.945 * u + 0.32 * stats::rnorm(n)
  data.frame(X, G, L = G == "b", arm = factor(X), C, M1, M2,
             Y = M1 + M2 + 0.25 * X + 0.4 * stats::rnorm(n))
}

residual_check_extract <- function(d, covariates, x = "X", treatment = x, intercept = TRUE) {
  fit <- function(y, more = NULL) {
    stats::lm(stats::reformulate(c(x, covariates, more), y, intercept = intercept), data = d)
  }
  ms <- c("M1", "M2")
  fits <- lapply(ms, fit)
  ex <- medfit::extract_mediation(fits[[1]], model_y = fit("Y", ms), treatment = treatment, mediator = ms,
                                  mediator_models = fits[2], structure = "parallel", data = d)
  list(ex = ex, r = stats::cor(stats::resid(fits[[1]]), stats::resid(fits[[2]])))
}

correlated <- "probmed_parallel_correlated_residuals"
not_checked <- "could not check whether the mediator residuals are correlated"

count_warnings <- function(expr) {
  w <- list()
  value <- withCallingHandlers(expr, warning = function(e) {
    w[[length(w) + 1L]] <<- e
    invokeRestart("muffleWarning")
  })
  list(value = value, correlated = sum(vapply(w, inherits, logical(1), what = correlated)),
       unchecked = sum(grepl(not_checked, vapply(w, conditionMessage, ""), fixed = TRUE)))
}

test_that("a check that cannot run says so once", {
  d <- residual_check_data()
  no_data <- residual_check_extract(d, "C")$ex
  no_data@data <- NULL
  cases <- list(factor = residual_check_extract(d, "G")$ex, logical = residual_check_extract(d, "L")$ex,
                treatment = residual_check_extract(d, "C", "arm", "arm1")$ex,
                poly = residual_check_extract(d, "poly(C, 2)")$ex, no_data = no_data)
  for (nm in names(cases)) {
    for (method in c("plugin", "parametric_bootstrap")) {
      res <- count_warnings(pmed(cases[[nm]], method = method, n_boot = 20, seed = 1))
      expect_equal(c(res$correlated, res$unchecked), c(0L, 1L), info = paste(nm, method))
      expect_false(res$value@diagnostics$parallel$residual_correlation_checked, info = nm)
    }
  }
})

test_that("a dummy for every treatment level stops, and no intercept with a reference arm is not compared", {
  # Without an intercept the a path can be the mean of an arm, not a difference (#247).
  d <- residual_check_data()
  extract <- function(rhs) {
    fits <- lapply(c("M1", "M2"), function(y) stats::lm(stats::as.formula(paste(y, "~", rhs)), d))
    medfit::extract_mediation(fits[[1]], model_y = stats::lm(Y ~ arm + M1 + M2, d), treatment = "arm1",
                              mediator = c("M1", "M2"), mediator_models = fits[2], structure = "parallel", data = d)
  }
  expect_error(pmed(extract("0 + arm"), method = "plugin"), "a coefficient for every level of the treatment")
  res <- count_warnings(pmed(extract("0 + G + arm"), method = "plugin"))
  expect_equal(c(res$correlated, res$unchecked), c(0L, 1L))
})

test_that("models that can be rebuilt keep the check", {
  d <- residual_check_data()
  d$D <- 2 * d$C
  d$A1 <- d$C
  d$A <- rep(factor(1:3), length.out = nrow(d)) # shares a name with A1
  scores <- matrix(stats::rnorm(7 * nrow(d)), ncol = 7, dimnames = list(NULL, paste0("q", 1:7, "yes")))
  d <- cbind(d, scores, stats::setNames(rep(list(factor(rep(c("no", "yes"), length.out = nrow(d)))), 7), paste0("q", 1:7)))
  for (cv in list("C", "I(C/sd(C))", "pnorm(C)", c("C", "D"), "A1", colnames(scores))) {
    case <- residual_check_extract(d, cv)
    res <- count_warnings(pmed(case$ex, method = "plugin"))
    expect_equal(c(res$correlated, res$unchecked), c(1L, 0L), info = cv[1L])
    expect_equal(res$value@diagnostics$parallel$max_abs_residual_correlation, -case$r, tolerance = 1e-10, info = cv[1L])
  }
  set.seed(4)
  expect_no_warning(pmed(extract_parallel(generate_parallel_data(n = 2000, seed = 4)), method = "plugin"))
})

test_that("a lavaan GLS fit keeps its correlation check", {
  skip_if_not_installed("lavaan")
  # Its residual SDs differ from the refit's by about 13%, its coefficients do not.
  set.seed(232)
  n <- 200
  X <- stats::rnorm(n)
  C <- stats::rnorm(n)
  U <- stats::rnorm(n)
  M1 <- 0.8 * X + 0.4 * C + U
  M2 <- 0.8 * X + 0.2 * C - 0.4 * U + sqrt(0.84) * stats::rnorm(n)
  d <- data.frame(X, C, M1, M2, Y = M1 + M2 + 0.3 * X + 0.3 * C + 0.5 * stats::rnorm(n))
  fit <- lavaan::sem("M1 ~ X + C\nM2 ~ X + C\nY ~ X + M1 + M2 + C", d, estimator = "GLS", meanstructure = TRUE)
  ex <- medfit::extract_mediation(fit, treatment = "X", mediator = c("M1", "M2"), outcome = "Y",
                                  structure = "parallel")
  res <- count_warnings(pmed(ex, method = "plugin"))
  expect_equal(res$correlated, 1L)
  expect_equal(res$value@diagnostics$parallel$max_abs_residual_correlation, 0.3802907, tolerance = 1e-6)
})

# --- The interval, not only the estimate (tasks/SPEC-parallel-mbco-limits-2026-12-30.md) ---

narrow_extract <- function(rho, a = 0, n = 200, k = 4, seed = 1, covariate = FALSE) {
  set.seed(seed)
  X <- rep(0:1, length.out = n)
  C <- 0.5 * X + stats::rnorm(n)
  S <- matrix(rho, k, k)
  diag(S) <- 1
  M <- outer(X, rep(a, k)) + matrix(stats::rnorm(n * k), n) %*% chol(S) + if (covariate) 0.5 * C else 0
  colnames(M) <- paste0("M", seq_len(k))
  d <- data.frame(X, C, M, Y = drop(M %*% rep(0.4, k)) + 0.2 * X + stats::rnorm(n))
  extract_parallel(d, covariates = if (covariate) "C" else character(0))
}

test_that("correlated residuals that widen the interval give a warning although P_med hardly moves", {
  ex <- narrow_extract(0.5, seed = 2)
  d <- suppressWarnings(pmed(ex, method = "plugin"))@diagnostics$parallel
  expect_lt(abs(d$estimate_with_residual_correlation - d$estimate_independent_residuals), 0.01)
  narrow <- "interval is probably too narrow.*nonparametric_bootstrap"
  for (method in c("parametric_bootstrap", "mbco")) {
    if (method == "mbco") skip_if_not_installed("nloptr")
    w <- testthat::capture_warnings(r <- pmed(ex, method = method, n_boot = 20, seed = 1))
    expect_length(w, 1L)
    expect_match(w, narrow)
    expect_no_match(w, "plugin P_med would be")
    expect_true(r@diagnostics$parallel$interval_too_narrow)
    expect_output(print(r), "interval is probably too narrow")
  }
  expect_warning(pmed(ex, method = "mbco"), class = correlated)
  # The nonparametric bootstrap resamples the mediators together; the plug-in has no interval.
  for (method in c("plugin", "nonparametric_bootstrap")) {
    r <- expect_no_warning(pmed(ex, method = method, n_boot = 20, seed = 1))
    expect_false(r@diagnostics$parallel$interval_too_narrow)
    expect_no_match(paste(utils::capture.output(print(r)), collapse = " "), "too narrow")
  }
  # Both problems at once: one warning with both sentences.
  w <- testthat::capture_warnings(pmed(narrow_extract(0.5, a = 0.5), method = "parametric_bootstrap", n_boot = 20, seed = 1))
  expect_length(w, 1L)
  expect_match(w, "plugin P_med would be.*interval is probably too narrow")
})

test_that("independent or negatively correlated residuals give no such warning", {
  hits <- vapply(1:40, function(s) {
    r <- suppressWarnings(pmed(narrow_extract(0, n = 100, seed = s), method = "parametric_bootstrap", n_boot = 10, seed = 1))
    r@diagnostics$parallel$interval_too_narrow
  }, NA)
  expect_lte(sum(hits), 3L)
  r <- suppressWarnings(pmed(narrow_extract(-0.25), method = "parametric_bootstrap", n_boot = 10, seed = 1))
  expect_false(r@diagnostics$parallel$interval_too_narrow)
  expect_lt(r@diagnostics$parallel$se_ratio, 1)
})

test_that("the standard error with correlated residuals is that of repeated data", {
  # 2,000 new samples with X and C fixed: the SD of the indirect effect against the delta method.
  ex <- narrow_extract(0.5, a = 0.3, n = 400, seed = 3, covariate = TRUE)
  ratio <- suppressWarnings(pmed(ex, method = "plugin"))@diagnostics$parallel$se_ratio
  d <- ex@data
  k <- 4
  D <- cbind(1, d$X, d$C)
  a <- ex@a_paths
  b <- ex@b_paths
  M <- as.matrix(d[paste0("M", 1:k)])
  fm <- stats::lm.fit(D, M)
  R <- chol(crossprod(fm$residuals) / fm$df.residual)
  fy <- stats::lm.fit(cbind(D, M), d$Y)
  sy <- sqrt(sum(fy$residuals^2) / fy$df.residual)
  set.seed(4)
  sim <- replicate(2000, {
    m <- fm$fitted.values + matrix(stats::rnorm(400 * k), 400) %*% R
    y <- cbind(D, m) %*% fy$coefficients + sy * stats::rnorm(400)
    sum(stats::lm.fit(D, m)$coefficients[2, ] * stats::lm.fit(cbind(D, m), y)$coefficients[3 + 1:k])
  })
  se <- sqrt(sum(b^2 * ex@sigma_mediators^2) * solve(crossprod(D))[2, 2] + drop(a %*% ex@vcov[paste0("b", 1:k), paste0("b", 1:k)] %*% a))
  expect_equal(ratio, stats::sd(sim) / se, tolerance = 0.06)
  expect_gt(ratio, 1.3)
})

test_that("a lavaan fit that estimates the residual covariances gives no warning about its own draws", {
  skip_if_not_installed("lavaan")
  d <- narrow_extract(0.5, a = 0.2, k = 2, n = 300)@data
  extract <- function(cov) {
    fit <- lavaan::sem(paste("M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2\n", cov), data = d)
    medfit::extract_mediation(fit, treatment = "X", mediator = c("M1", "M2"), outcome = "Y", structure = "parallel")
  }
  run <- function(ex, method) suppressWarnings(pmed(ex, method = method, n_boot = 4000, seed = 1))
  with <- run(extract("M1 ~~ M2"), "parametric_bootstrap")
  without <- run(extract("M1 ~~ 0*M2"), "parametric_bootstrap")
  expect_false(with@diagnostics$parallel$interval_too_narrow)
  expect_equal(with@diagnostics$parallel$se_ratio, 1, tolerance = 0.02)
  expect_true(without@diagnostics$parallel$interval_too_narrow)
  # The ratio is that of the two bootstraps' standard errors.
  expect_equal(without@diagnostics$parallel$se_ratio, stats::sd(with@ie_boot_estimates) / stats::sd(without@ie_boot_estimates),
               tolerance = 0.05)
  # MBCO takes the residuals as independent whatever the fit says, and refits: the same check for every extract.
  skip_if_not_installed("nloptr")
  same <- lapply(list(extract("M1 ~~ M2"), extract_parallel(d[c("X", "M1", "M2", "Y")])), run, method = "mbco")
  expect_true(same[[1]]@diagnostics$parallel$interval_too_narrow)
  expect_equal(same[[1]]@diagnostics$parallel$se_ratio, same[[2]]@diagnostics$parallel$se_ratio, tolerance = 1e-6)
})

test_that("chance correlations are judged by the residual degrees of freedom", {
  # 45 covariates and 60 rows: chance correlations are about .27, not .13.
  few <- vapply(1:60, function(s) {
    set.seed(s)
    C <- matrix(stats::rnorm(60 * 45), 60, dimnames = list(NULL, paste0("C", 1:45)))
    d <- data.frame(X = rep(0:1, 30), C, M1 = stats::rnorm(60), M2 = stats::rnorm(60))
    d$Y <- 0.5 * d$M1 + 0.5 * d$M2 + stats::rnorm(60)
    r <- suppressWarnings(pmed(extract_parallel(d, covariates = colnames(C)), method = "parametric_bootstrap", n_boot = 5, seed = 1))
    r@diagnostics$parallel$interval_too_narrow
  }, NA)
  expect_false(anyNA(few))
  expect_lte(sum(few), 4L)
})

test_that("the warning does not depend on units, and needs an interval and a contrast", {
  ex <- narrow_extract(0.5, seed = 2)
  narrow <- function(ex, ...) suppressWarnings(pmed(ex, method = "parametric_bootstrap", n_boot = 20, seed = 1, ...))@diagnostics$parallel
  base <- narrow(ex)
  expect_true(base$interval_too_narrow)
  for (u in c(1e-50, 1e50)) {
    d <- ex@data[c("X", paste0("M", 1:4), "Y")]
    d$X <- d$X * u
    d$Y <- d$Y / u
    scaled <- narrow(extract_parallel(d), x_ref = 0, x_value = u)
    expect_true(scaled$interval_too_narrow, info = u)
    expect_equal(scaled$se_ratio, base$se_ratio, tolerance = 1e-6, info = u)
  }
  expect_false(narrow(ex, x_ref = 0, x_value = 0)$interval_too_narrow)
  skip_if_not_installed("nloptr")
  none <- with_mocked_bindings(suppressWarnings(pmed(ex, method = "mbco")), .pl_limits = function(...) .pl_result("search_limit"),
                               .package = "probmed")
  expect_false(none@diagnostics$parallel$interval_too_narrow)
  expect_no_match(paste(utils::capture.output(print(none)), collapse = " "), "too narrow")
})

test_that("residual covariances that lavaan estimates for some pairs only are left out of the check for those pairs", {
  skip_if_not_installed("lavaan")
  # M1 ~~ M2 is estimated, at -.6. The other pairs correlate at .25, which the draws leave out.
  S <- matrix(c(1, -0.6, 0.25, -0.6, 1, 0.25, 0.25, 0.25, 1), 3)
  set.seed(8)
  n <- 2000
  X <- rep(0:1, n / 2)
  M <- 0.2 * X + matrix(stats::rnorm(3 * n), n) %*% chol(S)
  d <- data.frame(X, M1 = M[, 1], M2 = M[, 2], M3 = M[, 3])
  d$Y <- drop(M %*% rep(0.5, 3)) + stats::rnorm(n)
  extract <- function(cov) {
    fit <- lavaan::sem(paste("M1 ~ X\nM2 ~ X\nM3 ~ X\nY ~ X + M1 + M2 + M3\n", cov), data = d)
    medfit::extract_mediation(fit, treatment = "X", mediator = paste0("M", 1:3), outcome = "Y", structure = "parallel")
  }
  boot <- function(cov) suppressWarnings(pmed(extract(cov), method = "parametric_bootstrap", n_boot = 4000, seed = 1))
  part <- boot("M1 ~~ M2\nM1 ~~ 0*M3\nM2 ~~ 0*M3")
  all <- boot("M1 ~~ M2\nM1 ~~ M3\nM2 ~~ M3")
  expect_true(part@diagnostics$parallel$interval_too_narrow)
  expect_equal(part@diagnostics$parallel$se_ratio, stats::sd(all@ie_boot_estimates) / stats::sd(part@ie_boot_estimates), tolerance = 0.06)
  expect_false(all@diagnostics$parallel$interval_too_narrow)
  # A covariance fixed far from that of the data is not taken as held.
  fixed <- boot("M1 ~~ M2\nM1 ~~ 0.01*M3\nM2 ~~ 0.01*M3")
  expect_true(fixed@diagnostics$parallel$interval_too_narrow)
  expect_equal(fixed@diagnostics$parallel$se_ratio, stats::sd(all@ie_boot_estimates) / stats::sd(fixed@ie_boot_estimates), tolerance = 0.06)
})

test_that("the chance statistic has a standard deviation of 1, also beside an estimated covariance", {
  # M1 and M2 correlate at -.6 and the matrix holds that; M3 is independent of both.
  R <- chol(matrix(c(1, -0.6, 0, -0.6, 1, 0, 0, 0, 1), 3))
  n <- 200
  X <- rep(0:1, n / 2)
  set.seed(10)
  M0 <- matrix(stats::rnorm(3 * n), n) %*% R
  d <- data.frame(X, M1 = M0[, 1], M2 = M0[, 2], M3 = M0[, 3], Y = rowSums(M0) + stats::rnorm(n))
  ex <- extract_parallel(d)
  ex@b_paths <- c(1, 1, 1)
  z <- replicate(2000, {
    e <- stats::lm(matrix(stats::rnorm(3 * n), n) %*% R ~ X)
    fits <- lapply(1:3, function(j) stats::lm(stats::reformulate("X", paste0("M", j)), d))
    r <- stats::cor(stats::resid(e))
    v <- ex@vcov
    v["a1", "a2"] <- v["a2", "a1"] <- r[1, 2] * sqrt(v["a1", "a1"] * v["a2", "a2"])
    ex@vcov <- v
    .parallel_se_ratio(ex, fits, rownames(stats::model.matrix(fits[[1]])), r, "parametric_bootstrap")[["z"]]
  })
  expect_equal(stats::sd(z), 1, tolerance = 0.06)
  expect_equal(mean(z), 0, tolerance = 0.08)
})

test_that("equations with other covariates: the correlation of the errors is estimated, not that of the residuals", {
  # 100 rows and 40 other covariates in each equation: the residuals share about 20 of their 58 degrees of freedom.
  set.seed(9)
  n <- 100
  X <- rep(0:1, n / 2)
  C <- matrix(stats::rnorm(n * 80), n, dimnames = list(NULL, paste0("C", 1:80)))
  sets <- list(paste0("C", 1:40), paste0("C", 41:80))
  R <- chol(matrix(c(1, 0.8, 0.8, 1), 2))
  one <- function() {
    M <- matrix(stats::rnorm(2 * n), n) %*% R
    d <- data.frame(X, C, M1 = M[, 1], M2 = M[, 2])
    d$Y <- d$M1 + d$M2 + stats::rnorm(n)
    fits <- lapply(1:2, function(j) stats::lm(stats::reformulate(c("X", sets[[j]]), paste0("M", j)), d))
    ex <- medfit::extract_mediation(fits[[1]], mediator_models = fits[2], model_y = stats::lm(Y ~ X + M1 + M2, d), treatment = "X",
                                    mediator = c("M1", "M2"), structure = "parallel", data = d)
    c(sum(ex@a_paths), suppressWarnings(probmed:::.pmed_parallel_residual_check(.pmed_parallel_plugin(ex, 0, 1), ex, 0, 1))@diagnostics$parallel$se_ratio)
  }
  r <- replicate(150, one())
  # With the same b paths of 1 the standard error is that of the sum of the a paths; the residual SDs are 1.
  w <- vapply(1:2, function(j) {
    x <- stats::lm.fit(cbind(1, C[, sets[[j]]]), X)$residuals
    x / sum(x^2)
  }, numeric(n))
  right <- sqrt(1 + 2 * 0.8 * sum(w[, 1] * w[, 2]) / sum(w^2))
  expect_equal(mean(r[2, ]), right, tolerance = 0.05)
})

test_that("an SEM fit with robust standard errors gets no verdict on its interval", {
  skip_if_not_installed("lavaan")
  # The residual correlation depends on the arm, and the arms differ in size: robust a paths correlate much less than
  # the pooled residuals although the fit estimates M1 ~~ M2.
  set.seed(31)
  n <- 1000
  X <- rep(c(1, 0, 0, 0, 0), n / 5)
  U <- stats::rnorm(n)
  M1 <- 0.5 * X + U
  M2 <- 0.5 * X + ifelse(X == 1, -0.2, 0.95) * U + ifelse(X == 1, sqrt(0.96), sqrt(1 - 0.95^2)) * stats::rnorm(n)
  d <- data.frame(X, M1, M2, Y = M1 + M2 + stats::rnorm(n))
  model <- "M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2\nM1 ~~ M2"
  run <- function(..., data = d) {
    ex <- medfit::extract_mediation(lavaan::sem(model, data, ...), treatment = "X", mediator = c("M1", "M2"), outcome = "Y",
                                    structure = "parallel")
    count_warnings(pmed(ex, method = "parametric_bootstrap", n_boot = 20, seed = 1))$value@diagnostics$parallel
  }
  expect_false(run()$interval_too_narrow)
  for (o in list(list(), list(information = "observed"), list(likelihood = "wishart"))) {
    expect_equal(do.call(run, o)$se_ratio, 1, tolerance = 0.01)
  }
  # Each row twice, with opposite outcome residuals: the robust a and b paths are then uncorrelated, as ordinary ones are.
  fit <- stats::lm(Y ~ X + M1 + M2, d)
  pairs <- rbind(d, transform(d, Y = stats::fitted(fit) - stats::resid(fit)))
  for (data in list(d, pairs)) {
    robust <- run(estimator = "MLR", data = data)
    expect_true(is.na(robust$se_ratio))
    expect_false(isTRUE(robust$interval_too_narrow))
  }
})

test_that("predictors that repeat others do not change the check", {
  set.seed(32)
  n <- 30
  X <- rep(0:1, n / 2)
  C <- stats::rnorm(n)
  U <- stats::rnorm(n)
  d <- data.frame(X, C, M1 = U + 0.6 * stats::rnorm(n), M2 = U + 0.6 * stats::rnorm(n))
  d$Y <- d$M1 + d$M2 + stats::rnorm(n)
  fits <- function(rhs) lapply(c("M1", "M2"), function(m) stats::lm(stats::as.formula(paste(m, "~", rhs)), d))
  plain <- fits("X + C")
  more <- fits(paste("X + C +", paste0("I(", 2:21, " * C)", collapse = " + ")))
  ex <- extract_parallel(d, covariates = "C")
  r <- stats::cor(vapply(plain, stats::resid, numeric(n)))
  ratio <- function(f) .parallel_se_ratio(ex, f, rownames(stats::model.matrix(f[[1]])), r, "parametric_bootstrap")
  expect_gt(ratio(plain)[["z"]], 2.33)
  expect_equal(ratio(more), ratio(plain), tolerance = 1e-8)
})
