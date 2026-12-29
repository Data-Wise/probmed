# Draws of the default bootstrap (tasks/SPEC-bootstrap-draws-2026-12-27.md). `MASS::mvrnorm()` on the unscaled
# covariance matrix loses the small variances when the standard errors are very different.

bd_data <- function(seed, n = 300) {
  set.seed(seed)
  C <- stats::rnorm(n)
  E <- stats::rnorm(n)
  X <- stats::rbinom(n, 1, 0.5)
  M <- 0.4 * X + 0.3 * C + stats::rnorm(n)
  lp <- 0.4 * M + 0.2 * X + 0.3 * C
  data.frame(X, M, C, E, Y = lp + stats::rnorm(n), YB = stats::rbinom(n, 1, stats::plogis(lp)),
             YX = lp + 0.3 * X * M + stats::rnorm(n))
}

bd_fit <- function(fm, fy, d, family_y = stats::gaussian(), n_boot = 1000, ...) {
  pmed(fy, formula_m = fm, data = d, treatment = "X", mediator = "M", family_y = family_y,
       method = "parametric_bootstrap", n_boot = n_boot, seed = 1, ...)
}

# Limits and estimate of P_med, and limits of the indirect effect, each within 0.15 of the reference's width.
# `ie_scale` turns the indirect effect of `r` into the units of `ref`.
bd_expect_same <- function(r, ref, ie_scale = 1) {
  w <- ref@ci_upper - ref@ci_lower
  expect_lt(abs(r@ci_lower - ref@ci_lower) / w, 0.15)
  expect_lt(abs(r@ci_upper - ref@ci_upper) / w, 0.15)
  expect_lt(abs(r@estimate - ref@estimate) / w, 0.15)
  probs <- c(0.025, 0.975)
  q <- stats::quantile(r@ie_boot_estimates * ie_scale, probs, names = FALSE)
  q_ref <- stats::quantile(ref@ie_boot_estimates, probs, names = FALSE)
  expect_lt(max(abs(q - q_ref)) / diff(q_ref), 0.15)
}

test_that("a covariate in very small units does not change the default interval", {
  d <- bd_data(1)
  d$K <- d$C / 1e10
  bd_expect_same(bd_fit(M ~ X + K, Y ~ X + M + K, d), bd_fit(M ~ X + C, Y ~ X + M + C, d))
})

test_that("the interval is not a little too narrow either, at units where the draws are only partly lost", {
  d <- bd_data(2)
  d$K <- d$C / 1e8
  r <- bd_fit(M ~ X + K, Y ~ X + M + K, d)
  ref <- bd_fit(M ~ X + C, Y ~ X + M + C, d)
  expect_lt(abs(r@ci_upper - ref@ci_upper) / (ref@ci_upper - ref@ci_lower), 0.05)
})

test_that("a treatment or mediator with a mean far from 0 does not change it in a binary model without covariates", {
  b <- stats::binomial()
  d <- bd_data(1)
  d$X <- d$E
  day <- transform(d, X = 2460000 + 100 * X)
  bd_expect_same(bd_fit(M ~ X, YB ~ X + M, day, b, x_ref = 2460000, x_value = 2460100),
                 bd_fit(M ~ X, YB ~ X + M, d, b, x_ref = 0, x_value = 1), ie_scale = 100)
  bd_expect_same(bd_fit(M ~ X, YB ~ X + M, transform(d, M = 1e5 + M), b), bd_fit(M ~ X, YB ~ X + M, d, b))
})

test_that("large units of treatment and mediator do not change it, with X:M", {
  d <- bd_data(1)
  s <- 3e3
  big <- transform(d, X = s * X, M = s * M)
  ref <- bd_fit(M ~ X + C, YX ~ X * M + C, d, x_ref = 0, x_value = 1)
  bd_expect_same(bd_fit(M ~ X + C, YX ~ X * M + C, big, x_ref = 0, x_value = s), ref, ie_scale = s)
})

test_that("a mediator in large units does not change it for a lavaan fit", {
  skip_if_not_installed("lavaan")
  model <- "M ~ a*X + C\nY ~ b*M + cp*X + C"
  run <- function(d) {
    fit <- suppressMessages(suppressWarnings(lavaan::sem(model, data = d, meanstructure = TRUE)))
    ex <- extract_mediation(fit, treatment = "X", mediator = "M", outcome = "Y")
    suppressWarnings(pmed(ex, method = "parametric_bootstrap", n_boot = 1000, seed = 1, x_ref = 0, x_value = 1))
  }
  d <- bd_data(1)
  bd_expect_same(run(transform(d, M = 1e6 * M)), run(d))
})

test_that("a time stamp does not change it in a binary model", {
  d <- bd_data(4)
  d$when <- 1.7e9 + 1e4 * d$C
  b <- stats::binomial()
  bd_expect_same(bd_fit(M ~ X + when, YB ~ X + M + when, d, b), bd_fit(M ~ X + C, YB ~ X + M + C, d, b))
})

test_that("a near copy of a covariate does not change it in a Gaussian model", {
  d <- bd_data(1)
  d$K <- d$C + 1e-9 * d$E
  bd_expect_same(bd_fit(M ~ X + C + K, Y ~ X + M + C + K, d), bd_fit(M ~ X + C + E, Y ~ X + M + C + E, d))
})

test_that("a binary model stops when its covariates are too nearly dependent, before any random draw", {
  d <- bd_data(1)
  d$K <- d$C + 1e-8 * d$E
  d$day <- 2460000 + 100 * d$C
  d$day2 <- d$day^2
  b <- stats::binomial()
  set.seed(3)
  before <- .Random.seed
  expect_error(bd_fit(M ~ X + C + K, YB ~ X + M + C + K, d, b), class = "probmed_dependent_covariates")
  msg <- tryCatch(bd_fit(M ~ X + day + day2, YB ~ X + M + day + day2, d, b),
                  probmed_dependent_covariates = conditionMessage)
  expect_match(msg, "Center them", fixed = TRUE)
  expect_match(msg, "remove a covariate that repeats another", fixed = TRUE)
  # That method often gives no interval in these data.
  expect_no_match(msg, "nonparametric_bootstrap", fixed = TRUE)
  expect_identical(.Random.seed, before)
})

test_that("the stop checks both equations, and only binary models", {
  d <- bd_data(1)
  d$K <- d$C + 1e-8 * d$E
  b <- stats::binomial()
  expect_error(bd_fit(M ~ X + C + K, YB ~ X + M + C, d, b), class = "probmed_dependent_covariates")
  expect_error(bd_fit(M ~ X + C, YB ~ X + M + C + K, d, b), class = "probmed_dependent_covariates")
  expect_s7_class(bd_fit(M ~ X + C + K, Y ~ X + M + C + K, d, n_boot = 20), PmedResult)
})

test_that("the limit of the stop is 1e-14, on the smallest eigenvalue of the correlation matrix", {
  d <- bd_data(1, 60)
  ex <- extract_mediation(stats::lm(M ~ X + C, d), model_y = stats::glm(YB ~ X + M + C, stats::binomial(), d),
                          treatment = "X", mediator = "M", data = d)
  with_smallest <- function(e) {
    V <- diag(diag(ex@vcov))
    dimnames(V) <- dimnames(ex@vcov)
    V["y_M", "y_C"] <- V["y_C", "y_M"] <- (1 - e) * sqrt(V["y_M", "y_M"] * V["y_C", "y_C"])
    ex@vcov <- V
    ex
  }
  expect_error(.dependent_covariates_stop(with_smallest(5e-15)), class = "probmed_dependent_covariates")
  expect_no_error(.dependent_covariates_stop(with_smallest(2e-14)))
})

test_that("ordinary uncentered covariates do not stop a binary model", {
  d <- bd_data(1)
  d$day <- 2460000 + 100 * d$C
  d$year <- 2000 + round(5 * d$C)
  d$year2 <- d$year^2
  b <- stats::binomial()
  expect_s7_class(bd_fit(M ~ X + day, YB ~ X + M + day, d, b, n_boot = 20), PmedResult)
  expect_s7_class(bd_fit(M ~ X + year + year2, YB ~ X + M + year + year2, d, b, n_boot = 20), PmedResult)
})

# --- The helper -------------------------------------------------------------------------------------------------

bd_sigma <- function() {
  s <- c(1, 1e-9, 1e5)
  R <- matrix(c(1, 0.5, -0.3, 0.5, 1, 0.2, -0.3, 0.2, 1), 3)
  list(mu = c(p = 2, q = 3e-9, r = -1e5), s = s, R = R, Sigma = R * outer(s, s))
}

test_that("draws have the right mean, spread and correlation at very different scales", {
  z <- bd_sigma()
  n <- 1e5
  set.seed(1)
  draws <- .draw_coefs(n, z$mu, z$Sigma)
  expect_identical(dimnames(draws), list(NULL, names(z$mu)))
  expect_lt(max(abs((colMeans(draws) - z$mu) / z$s)), 4 / sqrt(n))
  expect_lt(max(abs(apply(draws, 2, stats::sd) / z$s - 1)), 4 / sqrt(2 * n))
  expect_lt(max(abs(stats::cor(draws) - z$R)), 4 / sqrt(n))
})

test_that("the linear predictors of a binary model have the right spread", {
  d <- bd_data(4)
  d$when <- 1.7e9 + 1e4 * d$C
  fit <- stats::glm(YB ~ X + M + when, stats::binomial(), d)
  ref <- stats::glm(YB ~ X + M + C, stats::binomial(), d)
  set.seed(1)
  n <- 1e4
  lp <- stats::model.matrix(fit)[1:20, ] %*% t(.draw_coefs(n, stats::coef(fit), stats::vcov(fit)))
  se <- stats::predict(ref, se.fit = TRUE)$se.fit[1:20]
  expect_lt(max(abs(apply(lp, 1, stats::sd) / se - 1)), 4 / sqrt(2 * n))
})

test_that("a coefficient with standard error 0 stays at its estimate", {
  z <- bd_sigma()
  z$Sigma[2, ] <- z$Sigma[, 2] <- 0
  set.seed(1)
  draws <- .draw_coefs(50, z$mu, z$Sigma)
  expect_identical(unname(draws[, "q"]), rep(3e-9, 50))
  expect_gt(stats::sd(draws[, "p"]), 0.5)
})

test_that("one draw is a matrix, an unnamed matrix is accepted, and the random stream moves as before", {
  z <- bd_sigma()
  set.seed(1)
  one <- .draw_coefs(1, z$mu, unname(z$Sigma))
  expect_identical(dim(one), c(1L, 3L))
  expect_identical(colnames(one), names(z$mu))
  after <- .Random.seed
  set.seed(1)
  MASS::mvrnorm(1, z$mu, diag(3))
  expect_identical(.Random.seed, after)
})

test_that("a matrix that is not a covariance matrix stops", {
  z <- bd_sigma()
  negative <- z$Sigma
  negative[2, 2] <- -negative[2, 2]
  expect_error(.draw_coefs(5, z$mu, negative), "not positive definite")
  too_large <- z$Sigma
  too_large[1, 2] <- too_large[2, 1] <- 2 * z$s[1] * z$s[2]
  expect_error(.draw_coefs(5, z$mu, too_large), "not positive definite")
})

test_that("both default bootstraps, for one and for several mediators, draw with the helper", {
  d <- bd_data(1, 60)
  d$M2 <- 0.3 * d$X + d$E
  real <- .draw_coefs
  calls <- 0L
  local_mocked_bindings(.draw_coefs = function(...) {
    calls <<- calls + 1L
    real(...)
  })
  bd_fit(M ~ X, Y ~ X + M, d, n_boot = 20)
  expect_identical(calls, 1L)
  ex <- suppressWarnings(extract_mediation(stats::lm(M ~ X, d),
    model_y = stats::lm(Y ~ X + M + M2, d), treatment = "X", mediator = c("M", "M2"),
    mediator_models = list(stats::lm(M2 ~ X, d)), data = d, structure = "parallel"))
  suppressWarnings(pmed(ex, method = "parametric_bootstrap", n_boot = 20, seed = 1))
  expect_identical(calls, 2L)
})
