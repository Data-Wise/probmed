# Regression guard for the .mb_draw() refactor (#192 slice 3, S3-T0/S3-T1).
# `.pmed_model_boot_frozen()` (helper-mb-frozen.R) is a verbatim copy of the
# loop before the refactor; both run in the same session, so no stored fixture
# can differ in the last bit across platforms. Removed once slice 3 lands.

mb_frozen_compare <- function(extract, ...) {
  new <- .pmed_model_boot(extract, ...)
  old <- .pmed_model_boot_frozen(extract, ...)
  expect_identical(new@boot_estimates, old@boot_estimates)
  expect_identical(new@ie_boot_estimates, old@ie_boot_estimates)
  expect_identical(c(new@ci_lower, new@ci_upper), c(old@ci_lower, old@ci_upper))
  expect_identical(c(new@ie_ci_lower, new@ie_ci_upper),
                   c(old@ie_ci_lower, old@ie_ci_upper))
  expect_identical(new@estimate, old@estimate)
  expect_identical(new@ie_estimate, old@ie_estimate)
  expect_identical(new@diagnostics$failures, old@diagnostics$failures)
  expect_identical(new@diagnostics, old@diagnostics)
  invisible(new)
}

test_that("model_bootstrap matches the frozen pre-refactor loop (Gaussian, covariate)", {
  set.seed(41)
  n <- 300
  d <- data.frame(X = stats::rbinom(n, 1, 0.5), C = stats::rnorm(n))
  d$M <- 0.5 * d$X + 0.4 * d$C + stats::rnorm(n)
  d$Y <- 0.3 * d$X + 0.4 * d$M + 0.4 * d$C + stats::rnorm(n)
  ex <- pmed(Y ~ X + M + C, formula_m = M ~ X + C, data = d, treatment = "X",
             mediator = "M", method = "plugin", n_sim = 100L)@source_extract
  r <- mb_frozen_compare(ex, x_ref = 0, x_value = 1, n_boot = 40L,
                         ci_level = 0.95, seed = 7L, n_sim = 2000L)
  expect_identical(r@diagnostics$interval_status, "ok")
})

test_that("model_bootstrap matches the frozen loop on a binary run with separated draws", {
  skip_if_not_installed("lpSolve")
  # Deterministic separation: n = 40 separates 5 of 60 draws. The
  # nonconvergence and rank-loss branches are not reached by this case.
  set.seed(3)
  n <- 40
  X <- stats::rbinom(n, 1, 0.5)
  M <- stats::rbinom(n, 1, stats::plogis(-1 + 2.5 * X))
  Y <- stats::rbinom(n, 1, stats::plogis(-1 + 2 * M + 0.5 * X))
  d <- data.frame(X, M, Y)
  ex <- pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X",
             mediator = "M", family_y = stats::binomial(),
             family_m = stats::binomial(), method = "plugin",
             n_sim = 100L)@source_extract
  r <- mb_frozen_compare(ex, x_ref = 0, x_value = 1, n_boot = 60L,
                         ci_level = 0.95, seed = 11L, n_sim = 500L)
  expect_gt(r@diagnostics$failures[["separated"]], 0L)
})

test_that(".mb_draw() returns one draw's refits and a reason", {
  set.seed(41)
  n <- 200
  d <- data.frame(X = stats::rnorm(n))
  d$M <- 0.5 * d$X + stats::rnorm(n)
  d$Y <- 0.3 * d$X + 0.4 * d$M + stats::rnorm(n)
  ex <- pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X",
             mediator = "M", method = "plugin", n_sim = 100L)@source_extract
  design <- .design_matrices(ex)
  co <- .split_coefs(ex@estimates, design)
  eta_m <- drop(design$m %*% co$m)
  set.seed(5)
  dr <- .mb_draw(design, co, eta_m, ex@sigma_m, ex@sigma_y,
                 stats::gaussian(), stats::gaussian(), "X", "M")
  expect_named(dr, c("coef_m", "coef_y", "dy", "eta_y", "sigma_m_hat",
                     "sigma_y_hat", "reason"))
  expect_true(is.na(dr$reason))
  expect_identical(dr$eta_y, drop(dr$dy %*% co$y))
  expect_true(all(is.finite(c(dr$coef_m, dr$coef_y, dr$sigma_m_hat, dr$sigma_y_hat))))
})
