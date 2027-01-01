# The correlated-residual check of parallel models must not be skipped in silence (#247). The check itself
# is the one of 0.7.4: rebuilding more models went wrong in ways the extract cannot reveal. Since 0.13.0 only "mbco"
# assumes independent residuals (tasks/SPEC-correlated-mediators-2026-12-30.md; test-parallel-covariance.R).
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
  cases <- list(poly = residual_check_extract(d, "poly(C, 2)")$ex, no_data = no_data)
  for (nm in names(cases)) {
    for (method in c("plugin", "parametric_bootstrap")) {
      res <- count_warnings(pmed(cases[[nm]], method = method, n_boot = 20, seed = 1))
      expect_equal(c(res$correlated, res$unchecked), c(0L, 1L), info = paste(nm, method))
      expect_false(res$value@diagnostics$parallel$residual_correlation_checked, info = nm)
    }
  }
})

test_that("factors and logicals are checked, because the refit check confirms their designs", {
  d <- residual_check_data()
  for (case in list(residual_check_extract(d, "G"), residual_check_extract(d, "L"), residual_check_extract(d, "C", "arm", "arm1"))) {
    res <- count_warnings(pmed(case$ex, method = "plugin"))
    expect_equal(c(res$correlated, res$unchecked), c(0L, 0L))
    expect_equal(res$value@diagnostics$parallel$max_abs_residual_correlation, -case$r, tolerance = 1e-8)
  }
})

test_that("a dummy for every treatment level stops, and no intercept with a reference arm is checked", {
  # Without an intercept the a path can be the mean of an arm, not a difference (#247).
  d <- residual_check_data()
  extract <- function(rhs) {
    fits <- lapply(c("M1", "M2"), function(y) stats::lm(stats::as.formula(paste(y, "~", rhs)), d))
    medfit::extract_mediation(fits[[1]], model_y = stats::lm(Y ~ arm + M1 + M2, d), treatment = "arm1",
                              mediator = c("M1", "M2"), mediator_models = fits[2], structure = "parallel", data = d)
  }
  expect_error(pmed(extract("0 + arm"), method = "plugin"), "a coefficient for every level of the treatment")
  res <- count_warnings(pmed(extract("0 + G + arm"), method = "plugin"))
  expect_equal(c(res$correlated, res$unchecked), c(0L, 0L))
  r <- stats::cor(stats::resid(stats::lm(cbind(M1, M2) ~ G + arm, d)))[1, 2]
  expect_equal(res$value@diagnostics$parallel$max_abs_residual_correlation, -r, tolerance = 1e-8)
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
    expect_equal(c(res$correlated, res$unchecked), c(0L, 0L), info = cv[1L])
    expect_identical(res$value@diagnostics$parallel$residual_covariance, "data", info = cv[1L])
    expect_equal(res$value@diagnostics$parallel$max_abs_residual_correlation, -case$r, tolerance = 1e-10, info = cv[1L])
  }
  set.seed(4)
  expect_no_warning(pmed(extract_parallel(generate_parallel_data(n = 2000, seed = 4)), method = "plugin"))
})

test_that("a lavaan GLS fit without the residual covariance: medfit's record has the correlation, else it is not available", {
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
  if (!is.null(.covariance_record(ex))) {
    expect_equal(c(res$correlated, res$unchecked), c(0L, 0L))
    expect_identical(res$value@diagnostics$parallel$residual_covariance, "data")
    r <- stats::cor(stats::resid(stats::lm(cbind(M1, M2) ~ X + C, d)))[1, 2]
    expect_equal(res$value@diagnostics$parallel$max_abs_residual_correlation, abs(r), tolerance = 1e-6)
    ex@residual_cov <- NULL
    res <- count_warnings(pmed(ex, method = "plugin"))
  }
  expect_equal(c(res$correlated, res$unchecked), c(0L, 1L))
  expect_match(res$value@diagnostics$parallel$reason, "least squares")
})

# --- The interval of "mbco" (tasks/SPEC-parallel-mbco-limits-2026-12-30.md) ---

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

se_ratio <- function(ex) .parallel_se_ratio(ex, .parallel_covariance(ex))
too_narrow <- function(ex) {
  s <- se_ratio(ex)
  s[["ratio"]] > 1.05 && s[["z"]] > 2.33
}

test_that("correlated residuals that widen the interval give a warning although P_med hardly moves", {
  skip_if_not_installed("nloptr")
  ex <- narrow_extract(0.5, seed = 2)
  w <- testthat::capture_warnings(r <- pmed(ex, method = "mbco"))
  d <- r@diagnostics$parallel
  expect_lt(abs(d$estimate_with_residual_correlation - d$estimate_independent_residuals), 0.01)
  expect_length(w, 1L)
  expect_match(w, "interval is probably too narrow.*parametric_bootstrap")
  expect_no_match(w, "plugin P_med would be")
  expect_true(d$interval_too_narrow)
  expect_output(print(r), "interval is probably too narrow")
  expect_warning(pmed(ex, method = "mbco"), class = correlated)
  # The other methods use the correlation.
  for (method in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap")) {
    r <- expect_no_warning(pmed(ex, method = method, n_boot = 20, seed = 1))
    expect_null(r@diagnostics$parallel$interval_too_narrow)
    expect_no_match(paste(utils::capture.output(print(r)), collapse = " "), "too narrow")
  }
  # Both problems at once: one warning with both sentences.
  w <- testthat::capture_warnings(pmed(narrow_extract(0.5, a = 0.5), method = "mbco"))
  expect_length(w, 1L)
  expect_match(w, "plugin P_med would be.*interval is probably too narrow")
})

test_that("independent or negatively correlated residuals give no such warning", {
  expect_lte(sum(vapply(1:60, function(s) too_narrow(narrow_extract(0, n = 100, seed = s)), NA)), 4L)
  expect_false(too_narrow(narrow_extract(-0.25)))
  expect_lt(se_ratio(narrow_extract(-0.25))[["ratio"]], 1)
})

test_that("the standard error with correlated residuals is that of repeated data", {
  # 2,000 new samples with X and C fixed: the SD of the indirect effect against the delta method.
  ex <- narrow_extract(0.5, a = 0.3, n = 400, seed = 3, covariate = TRUE)
  ratio <- se_ratio(ex)[["ratio"]]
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
  # The draws of the default method have it.
  expect_equal(stats::sd(pmed(ex, n_boot = 20000, seed = 1)@ie_boot_estimates), stats::sd(sim), tolerance = 0.05)
})

test_that("chance correlations are judged by the residual degrees of freedom", {
  # 45 covariates and 60 rows: chance correlations are about .27, not .13.
  few <- vapply(1:60, function(s) {
    set.seed(s)
    C <- matrix(stats::rnorm(60 * 45), 60, dimnames = list(NULL, paste0("C", 1:45)))
    d <- data.frame(X = rep(0:1, 30), C, M1 = stats::rnorm(60), M2 = stats::rnorm(60))
    d$Y <- 0.5 * d$M1 + 0.5 * d$M2 + stats::rnorm(60)
    too_narrow(extract_parallel(d, covariates = colnames(C)))
  }, NA)
  expect_false(anyNA(few))
  expect_lte(sum(few), 4L)
})

test_that("the warning does not depend on units, and needs an interval and a contrast", {
  skip_if_not_installed("nloptr")
  ex <- narrow_extract(0.5, seed = 2)
  base <- se_ratio(ex)
  for (u in c(1e-50, 1e50)) {
    d <- ex@data[c("X", paste0("M", 1:4), "Y")]
    d$X <- d$X * u
    d$Y <- d$Y / u
    expect_equal(se_ratio(extract_parallel(d)), base, tolerance = 1e-6, info = u)
  }
  none <- with_mocked_bindings(suppressWarnings(pmed(ex, method = "mbco")), .pl_limits = function(...) .pl_result("search_limit"),
                               .package = "probmed")
  expect_false(none@diagnostics$parallel$interval_too_narrow)
  expect_no_match(paste(utils::capture.output(print(none)), collapse = " "), "too narrow")
})

test_that("the chance statistic has a standard deviation of 1, also with other covariates in each equation", {
  n <- 100
  set.seed(10)
  X <- rep(0:1, n / 2)
  C <- matrix(stats::rnorm(n * 60), n, dimnames = list(NULL, paste0("C", 1:60)))
  sets <- split(paste0("C", 1:60), rep(1:3, each = 20))
  z <- replicate(400, {
    M <- matrix(stats::rnorm(3 * n), n, dimnames = list(NULL, paste0("M", 1:3)))
    d <- data.frame(X, C, M, Y = 5 * rowSums(M) + stats::rnorm(n))
    fits <- lapply(1:3, function(j) stats::lm(stats::reformulate(c("X", sets[[j]]), paste0("M", j)), d))
    se_ratio(medfit::extract_mediation(fits[[1]], mediator_models = fits[-1], model_y = stats::lm(Y ~ X + M1 + M2 + M3, d),
                                       treatment = "X", mediator = paste0("M", 1:3), structure = "parallel", data = d))[["z"]]
  })
  expect_equal(stats::sd(z), 1, tolerance = 0.12)
  expect_equal(mean(z), 0, tolerance = 0.15)
})

test_that("the default method keeps the robust standard errors of an SEM fit that differ from the pooled correlation", {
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
  for (o in list(list(), list(information = "observed"), list(likelihood = "wishart"))) {
    expect_identical(do.call(run, o)$draw_matrix, "least_squares")
  }
  # Each row twice, with opposite outcome residuals: the robust a and b paths are then uncorrelated, as ordinary ones are.
  fit <- stats::lm(Y ~ X + M1 + M2, d)
  pairs <- rbind(d, transform(d, Y = stats::fitted(fit) - stats::resid(fit)))
  for (data in list(d, pairs)) {
    expect_identical(run(estimator = "MLR", data = data)$draw_matrix, "extract")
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
  extract <- function(rhs) {
    f <- function(y, more = "") stats::lm(stats::as.formula(paste(y, "~", rhs, more)), d)
    suppressWarnings(medfit::extract_mediation(f("M1"), model_y = f("Y", "+ M1 + M2"), treatment = "X", mediator = c("M1", "M2"),
                                               mediator_models = list(f("M2")), structure = "parallel", data = d))
  }
  plain <- extract("X + C")
  more <- extract(paste("X + C +", paste0("I(", 2:21, " * C)", collapse = " + ")))
  expect_gt(se_ratio(plain)[["z"]], 2.33)
  expect_equal(se_ratio(more), se_ratio(plain), tolerance = 1e-8)
  expect_equal(.parallel_covariance(more)$nu, 27)
})
