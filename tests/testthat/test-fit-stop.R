# The stop for fits whose coefficients are not accurate (tasks/SPEC-dependent-predictors-2026-12-29.md, part 3).

fs_data <- function(seed, n = 300) {
  set.seed(seed)
  z <- round(stats::rnorm(n) * 1024) / 1024
  z2 <- stats::rnorm(n)
  X <- stats::rnorm(n) + 0.7 * z2
  M <- 0.5 * X + z2 + stats::rnorm(n)
  lp <- 0.4 * M + 0.2 * X + z2
  # t1 and t2 span what z and z2 span with the intercept. Condition number: about 3e15 (k = 1e-6), 3e13 (k = 1e-4).
  data.frame(X, M, Y = lp + stats::rnorm(n), YB = stats::rbinom(n, 1, stats::plogis(lp - mean(lp))), z, z2,
             t1 = 2^30 + z, bad = z + 1e-6 * z2, fine = z + 1e-4 * z2)
}

fs_run <- function(d, cov_m, cov_y, family_y = stats::gaussian(), method = "plugin", y = "Y", ...) {
  suppressWarnings(pmed(stats::reformulate(c("X", "M", cov_y), y), formula_m = stats::reformulate(c("X", cov_m), "M"),
                        data = d, treatment = "X", mediator = "M", family_y = family_y, method = method,
                        n_boot = 100, seed = 1, ...))
}

test_that("the condition number counts the intercept and not the units", {
  d <- fs_data(1)
  X <- cbind(1, d$X, d$t1)
  expect_gt(.design_condition(X), 1e8)
  expect_equal(.design_condition(X %*% diag(c(1, 1e6, 1e-6))), .design_condition(X), tolerance = 1e-4)
  expect_lt(.design_condition(cbind(1, d$X, 1e9 * d$z)), 10)
})

test_that("a fit with inaccurate coefficients stops in either equation, for every method", {
  d <- fs_data(1)
  bad <- c("t1", "bad")
  fine <- c("t1", "fine")
  plain <- c("z", "z2")
  for (method in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco", "model_bootstrap")) {
    expect_error(fs_run(d, bad, plain, method = method), "mediator model", class = "probmed_error_inaccurate_fit",
                 info = method)
  }
  expect_error(fs_run(d, plain, bad), "outcome model", class = "probmed_error_inaccurate_fit")
  expect_error(fs_run(d, plain, bad, stats::binomial(), y = "YB"), "outcome model",
               class = "probmed_error_inaccurate_fit")
  # Just below the limit the fit is right.
  expect_equal(fs_run(d, fine, fine)@estimate, fs_run(d, plain, plain)@estimate, tolerance = 1e-3)
})

test_that("an outcome with an extreme mean stops, because rounding reaches its coefficients", {
  d <- fs_data(1)
  far <- transform(d, Y = 1e15 + Y)
  expect_lt(.design_condition(cbind(1, d$X, d$M, d$z)), 10)
  expect_error(fs_run(far, "z", "z"), "outcome model", class = "probmed_error_inaccurate_fit")
  stamp <- transform(d, Y = 1.7e9 + Y)
  expect_equal(fs_run(stamp, "z", "z")@estimate, fs_run(d, "z", "z")@estimate, tolerance = 1e-5)
})

test_that("each of the two limits stops alone", {
  d <- fs_data(1)
  ex <- function(cov, d) {
    fit <- function(y, x) stats::lm(stats::reformulate(c(x, cov), y), d, tol = 1e-13)
    extract_mediation(fit("M", "X"), model_y = fit("Y", c("X", "M")), treatment = "X", mediator = "M", data = d)
  }
  dependent <- ex(c("t1", "bad"), d)
  far <- ex("z", transform(d, Y = 1e15 + Y))
  testthat::local_mocked_bindings(.fit_rounding = function(...) 0)
  expect_error(.inaccurate_fit_stop(dependent), class = "probmed_error_inaccurate_fit")
  expect_null(.inaccurate_fit_stop(far))
})

test_that("an equation is checked although the other cannot be rebuilt", {
  d <- fs_data(1)
  d$Y <- 1e15 + d$Y
  ex <- extract_mediation(stats::lm(M ~ X + stats::poly(z, 2), d), model_y = stats::lm(Y ~ X + M, d),
                          treatment = "X", mediator = "M", data = d)
  expect_error(.inaccurate_fit_stop(ex), "outcome model", class = "probmed_error_inaccurate_fit")
})

test_that("the units of a covariate do not matter, however extreme", {
  d <- fs_data(1)
  ref <- fs_run(d, "z", "z")@estimate
  for (k in c(1e155, 1e-170)) {
    d$K <- k * d$z
    expect_equal(fs_run(d, "K", "K")@estimate, ref, tolerance = 1e-8, label = paste(k))
  }
  expect_identical(.design_condition(matrix(0, 3, 2)), 1)
})

test_that("SEM extracts run, with one and with several mediators", {
  skip_if_not_installed("lavaan")
  d <- generate_parallel_data(n = 300, seed = 1)
  ex <- extract_parallel_lavaan(d)
  expect_null(.inaccurate_fit_stop(ex))
  expect_s7_class(suppressWarnings(pmed(ex, method = "plugin")), PmedResult)
  fit <- lavaan::sem("M1 ~ X\nY ~ X + M1", data = d)
  expect_null(.inaccurate_fit_stop(extract_mediation(fit, treatment = "X", mediator = "M1", outcome = "Y")))
})

test_that("a model that did not converge stops also when its design cannot be rebuilt", {
  # Earlier versions record an outcome glm() beside an lm() as converged.
  skip_if(utils::packageVersion("medfit") < "0.29.0")
  d <- fs_data(1)
  ex <- suppressWarnings(extract_mediation(
    stats::lm(M ~ X, d), model_y = stats::glm(YB ~ X + M + stats::poly(z, 2), stats::binomial(), d, control = list(maxit = 2)),
    treatment = "X", mediator = "M", data = d))
  expect_error(suppressWarnings(pmed(ex, method = "plugin")), class = "probmed_error_not_converged")
})

test_that("the message names a remedy", {
  msg <- tryCatch(fs_run(fs_data(1), c("t1", "bad"), "z"), probmed_error_inaccurate_fit = conditionMessage)
  expect_match(msg, "Center them, or remove a predictor that repeats another", fixed = TRUE)
})

test_that("several mediators are checked too, without a covariate that lm() left out", {
  d <- fs_data(1)
  set.seed(5)
  d$M1 <- d$M
  d$M2 <- 0.3 * d$X + d$z2 + stats::rnorm(nrow(d))
  d$Y <- 0.4 * d$M1 + 0.3 * d$M2 + 0.2 * d$X + d$z2 + stats::rnorm(nrow(d))
  extract <- function(cov, tol = 1e-13) {
    fit <- function(y, x) stats::lm(stats::reformulate(c(x, cov), y), d, tol = tol)
    medfit::extract_mediation(fit("M1", "X"), model_y = fit("Y", c("X", "M1", "M2")), treatment = "X",
                              mediator = c("M1", "M2"), mediator_models = list(fit("M2", "X")),
                              structure = "parallel", data = d)
  }
  run <- function(e, method = "plugin") suppressWarnings(pmed(e, method = method, n_boot = 100, seed = 1))
  expect_error(run(extract(c("t1", "bad"))), class = "probmed_error_inaccurate_fit")
  expect_error(run(extract(c("t1", "bad")), "parametric_bootstrap"), class = "probmed_error_inaccurate_fit")
  expect_s7_class(run(extract(c("t1", "fine"))), PmedResult)
  d$twice <- 2 * d$z
  expect_s7_class(run(extract(c("z", "twice"), 1e-7)), PmedResult)
})

test_that("X:M with large means, rare dummies, and models without an intercept do not stop", {
  d <- fs_data(1)
  d$rare <- c(1, rep(0, nrow(d) - 1))
  expect_s7_class(fs_run(d, c("z", "rare"), c("z", "rare")), PmedResult)
  big <- transform(d, X = 2000 + X, M = 300 + M)
  r <- pmed(Y ~ X * M + z, formula_m = M ~ X + z, data = big, treatment = "X", mediator = "M", method = "plugin",
            x_ref = 2000, x_value = 2001)
  expect_s7_class(r, PmedResult)
  skip_if(utils::packageVersion("medfit") < "0.28.0", "older medfit extracts no model without an intercept")
  r <- pmed(Y ~ 0 + X + M, formula_m = M ~ 0 + X, data = d, treatment = "X", mediator = "M", method = "plugin")
  expect_s7_class(r, PmedResult)
})

test_that("extracts whose design cannot be rebuilt are left alone", {
  d <- fs_data(1)
  ex <- extract_mediation(stats::lm(M ~ X + stats::poly(z, 2), d), model_y = stats::lm(Y ~ X + M + stats::poly(z, 2), d),
                          treatment = "X", mediator = "M", data = d)
  expect_null(.inaccurate_fit_stop(ex))
  ex@data <- NULL
  expect_null(.inaccurate_fit_stop(ex))
})

test_that("a binary model that did not converge stops, and separation keeps its own message", {
  # Earlier versions record an outcome glm() beside an lm() as converged.
  skip_if(utils::packageVersion("medfit") < "0.29.0")
  d <- fs_data(1)
  extract <- function(control, y = d$YB) {
    d$YB <- y
    suppressWarnings(extract_mediation(
      stats::lm(M ~ X, d), model_y = stats::glm(YB ~ X + M, stats::binomial(), d, control = control),
      treatment = "X", mediator = "M", data = d))
  }
  run <- function(e, method = "plugin") suppressWarnings(pmed(e, method = method, n_boot = 100, seed = 1))
  short <- extract(list(maxit = 2))
  for (method in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "model_bootstrap")) {
    expect_error(run(short, method), "did not converge", class = "probmed_error_not_converged", info = method)
  }
  expect_s7_class(run(extract(list(maxit = 50))), PmedResult)
  expect_error(run(extract(list(maxit = 25), as.numeric(d$M > 0))), "separation in the outcome model")
})

test_that("a residual SD that rounding took to exactly 0 stops, and does not count as accurate", {
  # The date effect is so large that the fitted values equal Y to the last digit. P_med was 0.34 without a warning;
  # the centered fit gives about 0.54.
  set.seed(1)
  t0 <- sample(-180:180, 200, TRUE)
  X <- stats::rbinom(200, 1, 0.5)
  M <- 0.4 * X + 0.3 * t0 / 100 + stats::rnorm(200)
  t <- t0 + 3e5
  t2 <- t^2
  d <- data.frame(X, M, t, t2, Y = 0.3 * X + 0.4 * M + 1e6 * t2 + stats::rnorm(200))
  for (method in c("plugin", "parametric_bootstrap")) {
    expect_error(
      pmed(Y ~ X + M + t + t2, formula_m = M ~ X + t + t2, data = d, treatment = "X", mediator = "M",
           method = method, n_boot = 20, seed = 1),
      class = "probmed_error_inaccurate_fit"
    )
  }
  # Independent of the platform's rounding.
  D <- cbind(1, c(1, 2, 3))
  expect_identical(.fit_rounding(D, c(1, 1), 0), Inf)
  expect_identical(.fit_rounding(D, c(0, 0), 0), 0)
})

test_that("a perfect fit is accurate and runs, in either equation and with several mediators", {
  X <- rep(c(-1, 1), 50)
  E <- rep(c(-1, -1, 1, 1), 25)
  noise <- rep(c(-1, 1, 1, -1), 25)
  fit <- function(d) {
    suppressWarnings(pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M",
                          method = "plugin"))@estimate
  }
  M <- 0.25 * X + E
  # Treatment levels 0 and 1; the residual SD of the mediator is sqrt(100 / 98).
  want <- stats::pnorm(0.25 * 0.5 / (sqrt(2) * 0.5 * sqrt(100 / 98)))
  expect_equal(fit(data.frame(X, M, Y = 0.5 * M)), want, tolerance = 1e-10)
  # What is excused is an error that cannot reach P_med: here in the fitted values, in the path, and through a
  # column that nearly repeats the path's.
  eq <- list(X = cbind(1, X), beta = c(1, 1), sigma = 1e-17, path = 2L, weight = 1, fitted = 1, spread = 1)
  expect_true(.rounding_harmless(eq))
  expect_false(.rounding_harmless(utils::modifyList(eq, list(fitted = 1e9))))
  expect_false(.rounding_harmless(utils::modifyList(eq, list(weight = 1e12))))
  expect_false(.rounding_harmless(utils::modifyList(eq, list(X = cbind(1, X, X + 1e-11 * noise), beta = c(1, 1, 1)))))
  for (none in c(NaN, NA, Inf, 0)) expect_false(.rounding_harmless(utils::modifyList(eq, list(spread = none))))
  # Every path counts, in any order, and so do the units of its column.
  two <- list(X = cbind(1, X, E), beta = c(1, 1, 1), path = 2:3, weight = c(1, 1), fitted = 1, spread = 1)
  expect_true(.rounding_harmless(two))
  expect_false(.rounding_harmless(utils::modifyList(two, list(weight = c(1, 1e12)))))
  expect_false(.rounding_harmless(utils::modifyList(two, list(weight = c(1e12, 1)))))
  small <- utils::modifyList(eq, list(X = cbind(1, 1e-9 * X)))
  expect_false(.rounding_harmless(utils::modifyList(small, list(weight = 1e4))))
  M2 <- 0.5 * X + noise
  # Also when one of the mediators has no effect, or almost none.
  for (Y in list(0.5 * M + 0.25 * M2, 0.5 * M, 0.5 * M + 1e-10 * M2, 0.5 * M2)) {
    d <- data.frame(X, M, M2, Y)
    both <- suppressWarnings(extract_mediation(
      stats::lm(M ~ X, d), model_y = stats::lm(Y ~ X + M + M2, d), treatment = "X", mediator = c("M", "M2"),
      mediator_models = list(stats::lm(M2 ~ X, d)), structure = "parallel", data = d
    ))
    expect_length(.equation_designs(both), 3L)
    # Both paths of the outcome model count.
    expect_length(unique(.equation_designs(both)[["outcome model"]]$path), 2L)
    expect_no_error(.inaccurate_fit_stop(both))
  }
})

test_that("a tiny residual SD does not excuse a path that the error reaches (#B1 of the last review)", {
  # The mediator nearly repeats a covariate. P_med was 0.76; for Y minus 1e6, the same model, it is 0.24.
  set.seed(12)
  X <- stats::rnorm(100)
  M <- X + stats::rnorm(100)
  Z <- M + 2e-11 * stats::rnorm(100)
  d <- data.frame(X, M, Z, Y = 1e6 + 1e-10 * stats::rnorm(100))
  expect_error(
    suppressWarnings(pmed(Y ~ X + M + Z, formula_m = M ~ X, data = d, treatment = "X", mediator = "M",
                          method = "plugin")),
    class = "probmed_error_inaccurate_fit"
  )
})

test_that("rows that were not fitted do not count", {
  set.seed(3)
  d <- data.frame(X = stats::rnorm(50))
  d$M <- d$X + stats::rnorm(50)
  d$Y <- d$M + stats::rnorm(50)
  ex <- extract_mediation(stats::lm(M ~ X, d), model_y = stats::lm(Y ~ X + M, d), treatment = "X", mediator = "M")
  more <- data.frame(M = c(NA, 1e16), X = c(1e16, 1), Y = NA)[c("M", "X", "Y")]
  S7::props(ex) <- list(data = rbind(as.data.frame(as.list(d))[c("M", "X", "Y")], more), n_obs = 52L)
  after <- .equation_designs(ex)
  expect_identical(nrow(after[["mediator model"]]$X), 51L)
  expect_identical(nrow(after[["outcome model"]]$X), 50L)
  expect_no_error(.inaccurate_fit_stop(ex))
})

test_that("the exemption for a perfect fit does not extend to X:M or binary models", {
  d <- data.frame(X = rep(c(-1, 1), 50), E = rep(c(-1, -1, 1, 1), 25))
  d$M <- 0.25 * d$X + d$E
  d$Y <- 0.5 * d$M + 0.25 * d$X * d$M
  expect_error(
    suppressWarnings(pmed(Y ~ X * M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M", method = "plugin")),
    class = "probmed_error_inaccurate_fit"
  )
})

test_that("an error in b counts together with the size of a", {
  # By construction b of M is 0 and P_med is 0.5. It was 0.396, without a message.
  d <- expand.grid(X = c(-1, 1), E = c(-1, 1), M2 = c(-1, 1), W = c(-1, 1))
  d <- transform(d, M = 2^23 * X + E, Z = E + 2^-9 * W)
  fit <- function(offset, mediators = c("M", "M2")) {
    d$Y <- d$M2 + offset + 2^-26 * d$X * d$E
    pmed(extract_mediation(
      stats::lm(stats::reformulate("X", mediators[1]), d), model_y = stats::lm(Y ~ X + M + M2 + Z, d), treatment = "X",
      mediator = mediators, mediator_models = list(stats::lm(stats::reformulate("X", mediators[2]), d)),
      structure = "parallel", data = d
    ), method = "plugin")
  }
  for (order in list(c("M", "M2"), c("M2", "M"))) {
    expect_error(suppressWarnings(fit(2^23, order)), class = "probmed_error_inaccurate_fit")
    # 0.499993 on hosted macOS; the wrong result was 0.396.
    expect_equal(suppressWarnings(fit(0, order))@estimate, 0.5, tolerance = 1e-3)
  }
})

test_that("a mediator that the covariates determine runs, also without a treatment effect", {
  X <- rep(c(-1, 1), 50)
  Z <- rep(c(-1, -1, 1, 1), 25)
  e <- rep(c(-1, 1, 1, -1), 25)
  fit <- function(M, Y) {
    suppressWarnings(pmed(Y ~ X + M, formula_m = M ~ X + Z, data = data.frame(X, Z, M, Y), treatment = "X",
                          mediator = "M", method = "plugin"))@estimate
  }
  expect_equal(fit(0.5 * Z, 0.25 * Z + e), 0.5)
  expect_equal(fit(0.25 * X + 0.5 * Z, 0.5 * X + e), 0.5)
})

test_that("the distance between the treatment levels counts, in either direction", {
  # The error in `b` is harmless for one unit of treatment and not for a million.
  d <- expand.grid(X = c(-1, 1), E = c(-1, 1), W = c(-1, 1))
  d <- transform(d, M = E, Y = 2^20 + E + X * W * 2^-29)
  fit <- function(x_ref, x_value) {
    suppressWarnings(pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M", method = "plugin",
                          x_ref = x_ref, x_value = x_value))
  }
  expect_equal(fit(0, 1)@estimate, 0.5)
  expect_error(fit(0, 1e6), class = "probmed_error_inaccurate_fit")
  expect_error(fit(1e6, 0), class = "probmed_error_inaccurate_fit")
})
