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

# --- Binary models whose covariance matrix has lost its digits: draws from the design ----------------------------
# tasks/SPEC-dependent-predictors-2026-12-29.md

# As `bd_expect_same()`, and the limits of the natural indirect effect.
bd_expect_same_nie <- function(r, ref, ie_scale = 1) {
  bd_expect_same(r, ref, ie_scale)
  w <- ref@nie_ci_upper - ref@nie_ci_lower
  expect_lt(abs(r@nie_ci_lower - ref@nie_ci_lower) / w, 0.15)
  expect_lt(abs(r@nie_ci_upper - ref@nie_ci_upper) / w, 0.15)
}

test_that("an extreme mean of treatment or mediator does not change a binary model without covariates", {
  b <- stats::binomial()
  for (seed in 1:3) {
    d <- bd_data(seed)
    d$X <- d$E
    d$MB <- stats::rbinom(nrow(d), 1, stats::plogis(0.5 * d$X))
    d$Y2 <- 0.4 * d$MB + 0.2 * d$X + d$C
    stamp <- transform(d, X = 1.7e9 + X)
    bd_expect_same_nie(bd_fit(M ~ X, YB ~ X + M, stamp, b, x_ref = 1.7e9, x_value = 1.7e9 + 1),
                       bd_fit(M ~ X, YB ~ X + M, d, b, x_ref = 0, x_value = 1))
    bd_expect_same_nie(bd_fit(M ~ X, YB ~ X + M, transform(d, M = 1.7e9 + M), b), bd_fit(M ~ X, YB ~ X + M, d, b))
    run <- function(d, x, family_y, fy) {
      pmed(fy, formula_m = MB ~ X, data = d, treatment = "X", mediator = "MB", family_y = family_y, family_m = b,
           method = "parametric_bootstrap", n_boot = 1000, seed = 1, x_ref = x, x_value = x + 1)
    }
    bd_expect_same_nie(run(stamp, 1.7e9, stats::gaussian(), Y2 ~ X + MB), run(d, 0, stats::gaussian(), Y2 ~ X + MB))
    bd_expect_same_nie(run(stamp, 1.7e9, b, YB ~ X + MB), run(d, 0, b, YB ~ X + MB))
  }
})

test_that("a near copy, a raw day with its square and a time stamp give the right interval in a binary model", {
  b <- stats::binomial()
  for (seed in 1:3) {
    d <- bd_data(seed)
    d$K <- d$C + 1e-8 * d$E
    d$C2 <- d$C^2
    d$day <- 2460000 + 100 * d$C
    d$day2 <- d$day^2
    d$stamp <- 1.7e9 + 30 * d$C
    ref <- bd_fit(M ~ X + C + E, YB ~ X + M + C + E, d, b)
    bd_expect_same_nie(bd_fit(M ~ X + C + K, YB ~ X + M + C + K, d, b), ref)
    # One equation only.
    bd_expect_same_nie(bd_fit(M ~ X + C + K, YB ~ X + M + C, d, b), bd_fit(M ~ X + C + E, YB ~ X + M + C, d, b))
    bd_expect_same_nie(bd_fit(M ~ X + C, YB ~ X + M + C + K, d, b), bd_fit(M ~ X + C, YB ~ X + M + C + E, d, b))
    bd_expect_same_nie(bd_fit(M ~ X + day + day2, YB ~ X + M + day + day2, d, b),
                       bd_fit(M ~ X + C + C2, YB ~ X + M + C + C2, d, b))
    bd_expect_same_nie(bd_fit(M ~ X + stamp, YB ~ X + M + stamp, d, b), bd_fit(M ~ X + C, YB ~ X + M + C, d, b))
  }
})

test_that("a time-stamp treatment gives the right interval with X:M in a Gaussian model", {
  for (seed in 1:4) {
    d <- bd_data(seed)
    d$X <- d$E
    d$YX <- 0.4 * d$M + 0.2 * d$X + 0.3 * d$X * d$M + d$C
    ref <- bd_fit(M ~ X, YX ~ X * M, d, x_ref = 0, x_value = 1)
    stamp <- transform(d, X = 1.7e9 + X)
    bd_expect_same(bd_fit(M ~ X, YX ~ X * M, stamp, x_ref = 1.7e9, x_value = 1.7e9 + 1), ref)
  }
})

bd_stamp_extract <- function(seed = 1) {
  d <- bd_data(seed)
  d$X <- 1.7e9 + d$E
  extract_mediation(stats::lm(M ~ X, d, tol = 1e-13), model_y = stats::glm(YB ~ X + M, stats::binomial(), d),
                    treatment = "X", mediator = "M", data = d)
}

test_that("draws from the design have the exact mean, spread and correlation", {
  d <- bd_data(1)
  ex <- extract_mediation(stats::lm(M ~ X + C, d), model_y = stats::glm(YB ~ X + M + C, stats::binomial(), d),
                          treatment = "X", mediator = "M", data = d)
  set.seed(2)
  n <- 40000
  z <- .draw_from_design(n, ex)
  expect_identical(colnames(z), names(ex@estimates))
  expect_identical(dim(.draw_from_design(1, ex)), c(1L, length(ex@estimates)))
  se <- sqrt(diag(ex@vcov))
  expect_lt(max(abs(colMeans(z) - ex@estimates) / se), 4 / sqrt(n))
  expect_lt(max(abs(stats::cov(z) - ex@vcov) / outer(se, se)), 4 * sqrt(2 / n))
  # The aliases are copies, not new draws.
  expect_identical(z[, "a"], z[, "m_X"])
  expect_identical(z[, "b"], z[, "y_M"])
  expect_identical(z[, "c_prime"], z[, "y_X"])
})

test_that("draws from the design do not depend on the sign that a QR routine picks", {
  X <- cbind(1, c(-1, 0, 1, 2), c(3, 1, -4, 1))
  w <- c(1, 2, 0.5, 3)
  R <- .design_factor(X, w)
  expect_true(all(diag(R) > 0))
  expect_equal(crossprod(R), crossprod(sqrt(w) * X))
})

test_that("the design is used below a relative eigenvalue of 1e-14, and the numbers above it do not change", {
  d <- bd_data(1, 60)
  ex <- extract_mediation(stats::lm(M ~ X + C, d), model_y = stats::glm(YB ~ X + M + C, stats::binomial(), d),
                          treatment = "X", mediator = "M", data = d)
  with_smallest <- function(e, i = "y_M", j = "y_C") {
    V <- diag(diag(ex@vcov))
    dimnames(V) <- dimnames(ex@vcov)
    V[i, j] <- V[j, i] <- (1 - e) * sqrt(V[i, i] * V[j, j])
    ex@vcov <- V
    ex
  }
  # Relative to the largest, which is 2 here.
  expect_true(.covariance_unusable(with_smallest(1.5e-14)))
  expect_false(.covariance_unusable(with_smallest(5e-14)))
  expect_true(.covariance_unusable(with_smallest(1.5e-14, "m_X", "m_C")))
  calls <- 0L
  testthat::local_mocked_bindings(.draw_from_design = function(...) {
    calls <<- calls + 1L
    stop("design used")
  })
  expect_s7_class(pmed(ex, method = "parametric_bootstrap", n_boot = 20, seed = 1), PmedResult)
  # Gaussian models need only the paths, which stay right.
  d$K <- d$C + 1e-8 * d$E
  expect_s7_class(bd_fit(M ~ X + C + K, Y ~ X + M + C + K, d, n_boot = 20), PmedResult)
  expect_identical(calls, 0L)
  expect_error(pmed(bd_stamp_extract(), method = "parametric_bootstrap", n_boot = 20, seed = 1), "design used")
})

test_that("a result above the limit draws its coefficients with the random numbers of 0.10.1", {
  d <- bd_data(1, 60)
  r <- bd_fit(M ~ X + C, YB ~ X + M + C, d, stats::binomial(), n_boot = 20)
  after <- stats::runif(1)
  set.seed(1)
  stats::rnorm(20 * length(r@source_extract@estimates))
  # Since 0.13.0 the mediator's residual variance follows: 60 rows, 3 coefficients.
  stats::rchisq(20, 57)
  expect_identical(after, stats::runif(1))
  # The draws themselves, in their order: 0.10.1 used the covariance matrix.
  ex <- r@source_extract
  set.seed(1)
  want <- .draw_coefs(20, ex@estimates, .vcov_in_order(ex))
  expect_identical(r@ie_boot_estimates, unname(want[, "m_X"] * want[, "y_M"]))
})

test_that("draws from the design use the rows that were fitted, and a residual SD of 0", {
  ex <- bd_stamp_extract()
  gap <- ex
  S7::props(gap) <- list(data = rbind(ex@data, transform(ex@data[1:100, ], YB = NA, M = NA)), n_obs = nrow(ex@data) + 100L)
  set.seed(1)
  a <- .draw_from_design(5, ex)
  set.seed(1)
  expect_equal(.draw_from_design(5, gap), a, tolerance = 1e-6)
  flat <- ex
  flat@sigma_m <- 0
  expect_identical(unname(.draw_from_design(3, flat)[, "m_X"]), rep(unname(ex@estimates[["m_X"]]), 3))
})

test_that("an edited covariance matrix or missing data stops instead of being ignored, before any random draw", {
  ex <- bd_stamp_extract()
  run <- function(e) suppressWarnings(pmed(e, method = "parametric_bootstrap", n_boot = 50, seed = 1))
  expect_s7_class(run(ex), PmedResult)
  scaled <- function(e, names, k) {
    f <- ifelse(rownames(e@vcov) %in% names, k, 1)
    e@vcov <- t(e@vcov * f) * f
    e
  }
  mediator_block <- scaled(ex, c("m_(Intercept)", "m_X", "a"), 3)
  one_se <- scaled(ex, c("y_M", "b"), 3)
  between <- ex
  between@vcov["m_X", "y_M"] <- between@vcov["y_M", "m_X"] <- 0.9 * sqrt(ex@vcov["m_X", "m_X"] * ex@vcov["y_M", "y_M"])
  # Small beside the standard error of an intercept far from the data, but not beside that of the centered one.
  hidden <- ex
  hidden@vcov["m_(Intercept)", c("y_M", "b")] <- hidden@vcov[c("y_M", "b"), "m_(Intercept)"] <- 0.005
  no_data <- ex
  no_data@data <- NULL
  set.seed(3)
  before <- .Random.seed
  for (e in list(mediator_block, one_se, between, hidden, no_data)) {
    msg <- tryCatch(run(e), probmed_dependent_covariates = conditionMessage)
    expect_type(msg, "character")
    expect_match(msg, "predictors", fixed = TRUE)
    expect_match(msg, "Center them", fixed = TRUE)
  }
  expect_identical(.Random.seed, before)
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

test_that("a lavaan fit with a near copy of a covariate stops with the likely cause", {
  skip_if_not_installed("lavaan")
  d <- bd_data(1)
  d$K <- d$C + 1e-7 * d$E
  fit <- suppressMessages(suppressWarnings(lavaan::sem("M ~ X + C + K\nY ~ M + X + C + K", data = d)))
  ex <- extract_mediation(fit, treatment = "X", mediator = "M", outcome = "Y")
  expect_error(suppressWarnings(pmed(ex, method = "parametric_bootstrap", n_boot = 50, seed = 1)),
               "not positive definite.*nearly dependent.*remove a predictor that repeats another")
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
