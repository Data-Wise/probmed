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

# ==============================================================================
# T2: Method 1 (residual_correlation) math
# ==============================================================================

# Manuscript oracle, copied by value from supplement/supplement.qmd
# (pmed_sensitivity(data, rho)) and eq. `rho-sens`; Delta = 1.
ms_p1 <- function(rho, a, bhat, sM, shat) {
  sY <- shat / sqrt(1 - rho^2)
  b <- bhat - rho * sY / sM
  as.numeric(stats::pnorm(a * b / sqrt(2 * (b^2 * sM^2 + sY^2))))
}

# Independent re-implementation with a general contrast (not the u-substitution)
ref_p1 <- function(rho, a, b, sM, s, Delta = 1) {
  tau <- s / sqrt(1 - rho^2)
  bs <- b - rho * tau / sM
  stats::pnorm(a * Delta * bs / sqrt(2 * (bs^2 * sM^2 + tau^2)))
}

test_that("Method 1 reproduces the manuscript formula to 1e-12", {
  rho <- seq(-0.95, 0.95, by = 0.05)
  for (pars in list(c(0.5, 0.4, 1, 1), c(-0.7, 0.9, 1.3, 0.6),
                    c(0.2, -0.5, 0.4, 2), c(1, 1, 0.3, 0.3))) {
    got <- .pps_m1_p(rho, a = pars[1], b = pars[2], sM = pars[3], s = pars[4],
                     Delta = 1)
    expect_equal(got, ms_p1(rho, pars[1], pars[2], pars[3], pars[4]),
                 tolerance = 1e-12)
  }
})

test_that("Method 1 matches the manuscript's lm-based function on data", {
  d <- pps_data(seed = 5)
  fm <- stats::lm(M ~ X + C, data = d)
  fy <- stats::lm(Y ~ X + M + C, data = d)
  rho <- c(-0.6, -0.2, 0, 0.3, 0.6)
  want <- ms_p1(rho, unname(stats::coef(fm)["X"]), unname(stats::coef(fy)["M"]),
                stats::sigma(fm), stats::sigma(fy))
  p <- .pps_prepare(pps_extract(d))
  expect_equal(.pps_m1_p(rho, p$a, p$b, p$sM, p$s, p$Delta), want,
               tolerance = 1e-12)
})

test_that("rho = 0 gives the independence reference P0", {
  p0 <- stats::pnorm(0.3 * 0.8 * 2 / sqrt(2 * (0.8^2 * 1.2^2 + 0.9^2)))
  expect_equal(.pps_m1_p(0, a = 0.3, b = 0.8, sM = 1.2, s = 0.9, Delta = 2), p0,
               tolerance = 1e-12)
  expect_equal(.pps_m1_p0(a = 0.3, b = 0.8, sM = 1.2, s = 0.9, Delta = 2), p0,
               tolerance = 1e-12)
})

test_that("Delta enters through the mean (independent reimplementation)", {
  rho <- seq(-0.9, 0.9, by = 0.1)
  expect_equal(.pps_m1_p(rho, 0.4, 0.6, 1.1, 0.8, Delta = 2.5),
               ref_p1(rho, 0.4, 0.6, 1.1, 0.8, Delta = 2.5), tolerance = 1e-12)
  expect_equal(.pps_m1_p(rho, 0.4, 0.6, 1.1, 0.8, Delta = -1.5),
               ref_p1(rho, 0.4, 0.6, 1.1, 0.8, Delta = -1.5), tolerance = 1e-12)
})

test_that("lower order returns 1 - P", {
  rho <- seq(-0.8, 0.8, by = 0.2)
  hi <- .pps_m1_p(rho, 0.5, 0.4, 1, 1, 1)
  lo <- .pps_m1_p(rho, 0.5, 0.4, 1, 1, 1, lower = TRUE)
  expect_equal(lo, 1 - hi, tolerance = 1e-14)
})

test_that("|rho| >= 1 and bad inputs error", {
  expect_error(.pps_m1_p(1, 0.5, 0.4, 1, 1, 1), "rho")
  expect_error(.pps_m1_p(c(0, -1), 0.5, 0.4, 1, 1, 1), "rho")
  expect_error(.pps_m1_p(0, 0.5, 0.4, 0, 1, 1), "sM")
  expect_error(.pps_m1_p(0, 0.5, 0.4, 1, -1, 1), "s")
})

test_that("a * Delta = 0 is flat at exactly 0.5; b = 0 is not flat", {
  rho <- seq(-0.99, 0.99, by = 0.11)
  expect_identical(.pps_m1_p(rho, a = 0, b = 0.7, sM = 1, s = 1, Delta = 1),
                   rep(0.5, length(rho)))
  expect_identical(.pps_m1_p(0.999999, a = 0.5, b = 0.7, sM = 1, s = 1, Delta = 0),
                   0.5)
  flat <- .pps_m1_p(rho, a = 0.5, b = 0, sM = 1, s = 1, Delta = 1)
  expect_gt(diff(range(flat)), 0.05)
  # b = 0: P(0) = 0.5 and rho* = 0
  expect_equal(.pps_m1_p(0, 0.5, 0, 1, 1, 1), 0.5)
  r <- .pps_m1_roots(0.5, a = 0.5, b = 0, sM = 1, s = 1, Delta = 1)
  expect_equal(r$rho, 0)
})

test_that("default level: unique root rho* = beta / sqrt(beta^2 + s^2)", {
  set.seed(31)
  for (i in 1:25) {
    a <- stats::rnorm(1); b <- stats::rnorm(1)
    sM <- stats::runif(1, 0.3, 2); s <- stats::runif(1, 0.3, 2)
    r <- .pps_m1_roots(0.5, a, b, sM, s, Delta = 1)
    rs <- b * sM / sqrt((b * sM)^2 + s^2)
    expect_equal(r$rho, rs, tolerance = 1e-12)
    expect_true(r$crosses)
    expect_equal(.pps_m1_p(rs, a, b, sM, s, 1), 0.5, tolerance = 1e-12)
    # the structural coefficient b_s(rho*) is zero: NIE and P_med cross together
    tau <- s / sqrt(1 - rs^2)
    expect_equal(b - rs * tau / sM, 0, tolerance = 1e-10)
  }
  # a * Delta = 0: no root at any level
  expect_equal(nrow(.pps_m1_roots(0.5, 0, 0.7, 1, 1, 1)), 0L)
  expect_equal(nrow(.pps_m1_roots(0.3, 0, 0.7, 1, 1, 1)), 0L)
})

test_that("level roots are verified and every grid sign change has a root", {
  set.seed(32)
  rr <- seq(-0.999999, 0.999999, length.out = 2e5)
  for (i in 1:150) {
    a <- stats::rnorm(1); b <- stats::rnorm(1)
    Delta <- sample(c(1, 2, 0.5, -1), 1)
    sM <- stats::runif(1, 0.3, 2); s <- stats::runif(1, 0.3, 2)
    lower <- stats::runif(1) < 0.5
    t <- stats::runif(1, 0.02, 0.98)
    r <- .pps_m1_roots(t, a, b, sM, s, Delta, lower = lower)
    expect_lte(nrow(r), 2L)
    zt <- if (lower) -stats::qnorm(t) else stats::qnorm(t)
    if (nrow(r)) {
      expect_true(all(abs(.pps_m1_z(r$rho, a, b, sM, s, Delta) - zt) < 1e-8))
      expect_true(all(abs(r$rho) < 1))
    }
    g <- .pps_m1_z(rr, a, b, sM, s, Delta) - zt
    brk <- which(diff(sign(g)) != 0)
    for (k in brk) {
      expect_true(any(r$rho >= rr[k] - 1e-9 & r$rho <= rr[k + 1] + 1e-9))
    }
  }
})

test_that("the leading coefficient A = 0 gives a single verified linear root", {
  # A = 0 when a*Delta = 2 |z_t| sM; take sM = 1, a*Delta = 1, z_t = 0.5.
  t <- stats::pnorm(0.5)
  r <- .pps_m1_roots(t, a = 1, b = 0.6, sM = 1, s = 0.8, Delta = 1)
  expect_equal(nrow(r), 1L)
  expect_equal(.pps_m1_z(r$rho, 1, 0.6, 1, 0.8, 1), 0.5, tolerance = 1e-9)
})

test_that("levels outside the attainable range have no roots", {
  r <- .pps_m1_roots(0.999, a = 0.2, b = 0.2, sM = 1, s = 1, Delta = 1)
  expect_equal(nrow(r), 0L)
  expect_named(r, c("rho", "crosses"))
})

test_that("extreme levels use qnorm directly and stay verified", {
  pars <- list(a = 100, b = 1, sM = 0.01, s = 1, Delta = 1)
  for (lower in c(FALSE, TRUE)) {
    r <- do.call(.pps_m1_roots, c(list(t = 1e-20), pars, list(lower = lower)))
    zt <- if (lower) -stats::qnorm(1e-20) else stats::qnorm(1e-20)
    expect_gt(nrow(r), 0L)
    expect_true(all(abs(do.call(.pps_m1_z, c(list(rho = r$rho), pars)) - zt) < 1e-6))
  }
})

test_that("attainable range: attained extremum and non-attained limit", {
  set.seed(33)
  for (i in 1:40) {
    a <- stats::rnorm(1); b <- stats::rnorm(1)
    Delta <- sample(c(1, 2, -1), 1)
    sM <- stats::runif(1, 0.3, 2); s <- stats::runif(1, 0.3, 2)
    beta <- b * sM
    E <- sign(a * Delta * beta) * abs(a * Delta) *
      sqrt((beta^2 + s^2) / (beta^2 + 2 * s^2)) / (sqrt(2) * sM)
    u1 <- -s / beta
    expect_equal(.pps_m1_zu(u1, a, b, sM, s, Delta), E, tolerance = 1e-12)
    u <- c(-10^seq(-3, 8, length.out = 4000), 10^seq(-3, 8, length.out = 4000), 0)
    zz <- .pps_m1_zu(u, a, b, sM, s, Delta)
    if (E > 0) expect_lte(max(zz), E + 1e-12) else expect_gte(min(zz), E - 1e-12)
    L <- -sign(E) * abs(a * Delta) / (2 * sM)
    expect_equal(.pps_m1_zu(sign(E) * sign(a * Delta) * 1e9, a, b, sM, s, Delta), L,
                 tolerance = 1e-6)
    rg <- .pps_m1_range(a, b, sM, s, Delta)
    pz <- sort(stats::pnorm(c(E, L)))
    expect_equal(c(rg$lower, rg$upper), pz, tolerance = 1e-12)
    expect_gt(rg$lower, 0)
    expect_lt(rg$upper, 1)
    # attained end is the closed one, the limit is open
    if (E > 0) {
      expect_equal(c(rg$lower_closed, rg$upper_closed), c(FALSE, TRUE))
    } else {
      expect_equal(c(rg$lower_closed, rg$upper_closed), c(TRUE, FALSE))
    }
  }
})

test_that("attainable range: beta = 0, a*Delta = 0 and the lower mapping", {
  rg0 <- .pps_m1_range(a = 1, b = 0, sM = 1, s = 1, Delta = 1)
  expect_equal(c(rg0$lower, rg0$upper),
               stats::pnorm(c(-0.5, 0.5)), tolerance = 1e-12)
  expect_equal(c(rg0$lower_closed, rg0$upper_closed), c(FALSE, FALSE))
  flat <- .pps_m1_range(a = 0, b = 0.5, sM = 1, s = 1, Delta = 1)
  expect_equal(c(flat$lower, flat$upper), c(0.5, 0.5))
  expect_equal(c(flat$lower_closed, flat$upper_closed), c(TRUE, TRUE))
  hi <- .pps_m1_range(0.5, 0.4, 1, 1, 1)
  lo <- .pps_m1_range(0.5, 0.4, 1, 1, 1, lower = TRUE)
  expect_equal(c(lo$lower, lo$upper), 1 - c(hi$upper, hi$lower), tolerance = 1e-14)
  expect_equal(c(lo$lower_closed, lo$upper_closed),
               c(hi$upper_closed, hi$lower_closed))
})

test_that("a level at the attained extremum is a tangent root (crosses = FALSE)", {
  # a = b = sM = s = Delta = 1: beta = 1, E = sqrt(2/3) / sqrt(2) at u = -1.
  E <- sqrt(2 / 3) / sqrt(2)
  tang <- .pps_m1_roots(stats::pnorm(E), 1, 1, 1, 1, 1)
  expect_gte(nrow(tang), 1L)
  expect_false(any(tang$crosses))
  expect_equal(mean(tang$rho), -1 / sqrt(2), tolerance = 1e-5)
  # just below the extremum: two genuine crossings; just above: none
  two <- .pps_m1_roots(stats::pnorm(E - 0.02), 1, 1, 1, 1, 1)
  expect_equal(nrow(two), 2L)
  expect_true(all(two$crosses))
  expect_equal(nrow(.pps_m1_roots(stats::pnorm(E + 0.02), 1, 1, 1, 1, 1)), 0L)
})
