# pmed_probability_sensitivity(): T1 (arguments, eligibility, parameter
# extraction). Spec: docs/specs/SPEC-pmed-probability-sensitivity-2026-12-11.md.
# The Method 1 / Method 2 math is tested in later tasks of the same plan.

pps_data <- function(n = 300, seed = 21) {
  set.seed(seed)
  X <- stats::rbinom(n, 1, 0.5)
  C <- stats::rnorm(n)
  M <- 0.5 * X + 0.3 * C + stats::rnorm(n)
  Y <- 0.2 * X + 0.4 * M + 0.3 * C + stats::rnorm(n)
  data.frame(X = X, M = M, Y = Y, C = C,
             Ybin = stats::rbinom(n, 1, stats::plogis(-0.2 + 0.5 * M)),
             Mbin = stats::rbinom(n, 1, stats::plogis(0.2 + 0.5 * X)))
}

pps_extract <- function(d = pps_data(), ...) {
  extract_mediation(
    stats::lm(M ~ X + C, data = d), treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M + C, data = d), data = d, ...
  )
}

# --- argument validation ------------------------------------------------------

test_that("argument validation rejects malformed controls", {
  v <- function(...) .pps_validate_args(method = "residual_correlation", ...)
  expect_error(.pps_validate_args(method = "bogus"), "method")
  expect_error(v(held_arm = 2L), "held_arm")
  expect_error(v(held_arm = c(0L, 1L)), "held_arm")
  expect_error(v(outcome_order = "up"), "outcome_order")
  for (bad in list(0, 1, NA_real_, c(0.2, 0.3), "a", Inf)) {
    expect_error(v(threshold = bad), "threshold")
  }
  expect_silent(v(threshold = 0.5))
})

test_that("rho and scenarios belong to their own method", {
  expect_error(
    .pps_validate_args("residual_correlation",
                       scenarios = data.frame(rho_m = 0, rho_y = 0)),
    "scenarios"
  )
  expect_error(
    .pps_validate_args("gaussian_cross_world", rho = c(-0.1, 0.1)),
    "rho"
  )
})

test_that("rho must be finite and strictly inside (-1, 1)", {
  v <- function(rho) .pps_validate_args("residual_correlation", rho = rho)
  for (bad in list(1, -1, 1.2, NA_real_, Inf, "a", numeric(0), c(0, 1))) {
    expect_error(v(bad), "rho")
  }
  expect_equal(v(c(-0.5, 0, 0.5))$rho, c(-0.5, 0, 0.5))
  expect_equal(.pps_validate_args("residual_correlation")$rho,
               seq(-0.6, 0.6, by = 0.01))
})

test_that("scenarios must be a numeric rho_m/rho_y data frame in [-1, 1]", {
  v <- function(s) .pps_validate_args("gaussian_cross_world", scenarios = s)
  expect_error(v(list(rho_m = 0, rho_y = 0)), "scenarios")
  expect_error(v(data.frame(rho_m = 0)), "rho_y")
  expect_error(v(data.frame(rho_m = 0, rho_y = 1.5)), "scenarios")
  expect_error(v(data.frame(rho_m = NA_real_, rho_y = 0)), "scenarios")
  expect_error(v(data.frame(rho_m = "a", rho_y = 0)), "scenarios")
  expect_error(v(data.frame(rho_m = numeric(0), rho_y = numeric(0))), "scenarios")
  ok <- data.frame(rho_m = c(-1, 0, 1), rho_y = c(1, 0, -1))
  expect_equal(v(ok)$scenarios, ok)
  def <- .pps_validate_args("gaussian_cross_world")$scenarios
  expect_equal(nrow(def), 21L * 21L)
  expect_named(def, c("rho_m", "rho_y"))
  expect_equal(range(def$rho_m), c(-1, 1))
})

# --- parameter extraction -----------------------------------------------------

test_that("parameters match the fitted lm models", {
  d <- pps_data()
  ex <- pps_extract(d)
  fm <- stats::lm(M ~ X + C, data = d)
  fy <- stats::lm(Y ~ X + M + C, data = d)
  p <- .pps_prepare(ex)
  expect_equal(p$a, unname(stats::coef(fm)["X"]))
  expect_equal(p$b, unname(stats::coef(fy)["M"]))
  expect_equal(p$sM, stats::sigma(fm))
  expect_equal(p$s, stats::sigma(fy))
  expect_equal(c(p$x_ref, p$x_value, p$Delta), c(0, 1, 1))
})

test_that("a PmedResult and its MediationData give the same parameters", {
  d <- pps_data()
  res <- pmed(Y ~ X + M + C, formula_m = M ~ X + C, data = d,
              treatment = "X", mediator = "M", method = "plugin",
              x_ref = 0, x_value = 2, seed = 1)
  p_res <- .pps_prepare(res)
  p_ex <- .pps_prepare(res@source_extract, x_ref = 0, x_value = 2)
  expect_equal(p_res[c("a", "b", "sM", "s")], p_ex[c("a", "b", "sM", "s")])
  expect_equal(c(p_res$x_ref, p_res$x_value, p_res$Delta), c(0, 2, 2))
  expect_equal(p_ex$Delta, 2)
})

test_that("held_arm selects the held treatment value and is otherwise a no-op", {
  p <- .pps_prepare(pps_extract(), x_ref = 0, x_value = 3)
  expect_equal(.pps_held_value(p, 1L), 3)
  expect_equal(.pps_held_value(p, 0L), 0)
})

test_that("x_ref and x_value are validated for MediationData", {
  ex <- pps_extract()
  expect_error(.pps_prepare(ex, x_ref = "a"), "x_ref")
  expect_error(.pps_prepare(ex, x_value = c(0, 1)), "x_value")
  expect_error(.pps_prepare(ex, x_ref = 1, x_value = 1), "differ")
  expect_error(.pps_prepare(list()), "PmedResult")
})

# --- eligibility --------------------------------------------------------------

test_that("binary models are unsupported in V1", {
  d <- pps_data()
  ex_y <- extract_mediation(
    stats::lm(M ~ X + C, data = d), treatment = "X", mediator = "M",
    model_y = stats::glm(Ybin ~ X + M + C, data = d, family = stats::binomial()),
    data = d
  )
  expect_error(.pps_prepare(ex_y), "Gaussian")
  ex_m <- extract_mediation(
    stats::glm(Mbin ~ X + C, data = d, family = stats::binomial()),
    treatment = "X", mediator = "Mbin",
    model_y = stats::glm(Y ~ X + Mbin + C, data = d), data = d
  )
  expect_error(.pps_prepare(ex_m), "Gaussian")
})

test_that("non-additive structure is rejected by the shared guard", {
  d <- pps_data()
  ex <- extract_mediation(
    stats::lm(M ~ X + C, data = d), treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M + X:M + C, data = d), data = d
  )
  expect_error(.pps_prepare(ex), "additive")
})

test_that("only lm/glm extracts (source_package 'stats') are eligible", {
  ex <- pps_extract()
  ex@source_package <- "lavaan"
  expect_error(.pps_prepare(ex), "lavaan")
})

test_that("weighted fits are rejected via the medfit_weights attribute", {
  ex <- pps_extract()
  dat <- ex@data
  attr(dat, "medfit_weights") <- rep(1, nrow(dat))
  ex@data <- dat
  expect_error(.pps_prepare(ex), "weight")
})

test_that("mediator covariates must be a subset of the outcome covariates", {
  d <- pps_data()
  ex <- extract_mediation(
    stats::lm(M ~ X + C, data = d), treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M, data = d), data = d
  )
  expect_error(.pps_prepare(ex), "covariate")
})

test_that("non-positive residual SDs are rejected", {
  ex <- pps_extract()
  ex@sigma_m <- 0
  expect_error(.pps_prepare(ex), "sigma_m|residual")
  ex <- pps_extract()
  ex@sigma_y <- 0
  expect_error(.pps_prepare(ex), "sigma_y|residual")
})
