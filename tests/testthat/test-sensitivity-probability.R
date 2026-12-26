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
  attr(dat, "medfit_weights") <- rep(2, nrow(dat))
  ex@data <- dat
  expect_error(.pps_prepare(ex), "weight")
})

test_that("real weighted lm and glm fits are rejected (medfit stores no weights)", {
  d <- pps_data()
  d$W <- stats::runif(nrow(d), 0.2, 4)
  ex_lm <- extract_mediation(
    stats::lm(M ~ X + C, data = d, weights = W), treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M + C, data = d, weights = W), data = d
  )
  expect_error(pmed_probability_sensitivity(ex_lm), "unweighted")
  ex_glm <- extract_mediation(
    stats::glm(M ~ X + C, data = d, weights = W), treatment = "X", mediator = "M",
    model_y = stats::glm(Y ~ X + M + C, data = d, weights = W), data = d
  )
  expect_error(pmed_probability_sensitivity(ex_glm), "unweighted")
})

test_that("unweighted fits pass and are recorded as verified; no data is unverified", {
  ex <- pps_extract()
  s <- pmed_probability_sensitivity(ex)
  expect_true(s@diagnostics$unweighted_verified)
  expect_true(.refit_agreement(ex)$status)
  ex@data <- NULL
  expect_true(is.na(.refit_agreement(ex)$status))
  expect_false(pmed_probability_sensitivity(ex)@diagnostics$unweighted_verified)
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
  ex@data <- NULL  # hand-edited slot: skip the unweighted-refit check
  expect_error(.pps_prepare(ex), "sigma_m|residual")
  ex <- pps_extract()
  ex@sigma_y <- 0
  ex@data <- NULL  # hand-edited slot: skip the unweighted-refit check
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
    a <- stats::rnorm(1)
    b <- stats::rnorm(1)
    sM <- stats::runif(1, 0.3, 2)
    s <- stats::runif(1, 0.3, 2)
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
    a <- stats::rnorm(1)
    b <- stats::rnorm(1)
    Delta <- sample(c(1, 2, 0.5, -1), 1)
    sM <- stats::runif(1, 0.3, 2)
    s <- stats::runif(1, 0.3, 2)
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
    a <- stats::rnorm(1)
    b <- stats::rnorm(1)
    Delta <- sample(c(1, 2, -1), 1)
    sM <- stats::runif(1, 0.3, 2)
    s <- stats::runif(1, 0.3, 2)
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

# ==============================================================================
# T3: Method 2 (gaussian_cross_world) math
# ==============================================================================

# Manuscript eq. `a5-var` (pmed.qmd, a5-sensitivity-calc chunk), Delta = 1.
ms_a5 <- function(rhoM, rhoY, a, b, sM, sY) {
  VarD <- 2 * b^2 * sM^2 * (1 - rhoM) + 2 * sY^2 * (1 - rhoY)
  stats::pnorm(a * b / sqrt(VarD))
}

test_that("Method 2 reproduces manuscript eq. a5-var to 1e-12", {
  g <- seq(-0.95, 0.95, by = 0.05)
  grid <- expand.grid(rho_m = g, rho_y = g)
  for (pars in list(c(0.5, 0.4, 1, 1), c(-0.7, 0.9, 1.3, 0.6), c(0.2, -0.5, 0.4, 2))) {
    got <- .pps_m2_p(grid$rho_m, grid$rho_y, a = pars[1], b = pars[2],
                     sM = pars[3], s = pars[4], Delta = 1)
    expect_equal(got, ms_a5(grid$rho_m, grid$rho_y, pars[1], pars[2], pars[3], pars[4]),
                 tolerance = 1e-12)
  }
})

test_that("(0, 0) is the independence reference and Delta enters via mu", {
  expect_equal(.pps_m2_p(0, 0, 0.3, 0.8, 1.2, 0.9, Delta = 2),
               .pps_m1_p0(0.3, 0.8, 1.2, 0.9, Delta = 2), tolerance = 1e-12)
  rm <- c(-0.5, 0.2, 0.9)
  ry <- c(0.3, -0.8, 0.1)
  v <- 2 * 0.6^2 * 1.1^2 * (1 - rm) + 2 * 0.8^2 * (1 - ry)
  expect_equal(.pps_m2_p(rm, ry, 0.4, 0.6, 1.1, 0.8, Delta = -1.5),
               stats::pnorm(0.4 * 0.6 * -1.5 / sqrt(v)), tolerance = 1e-12)
})

test_that("degenerate set is rho_y = 1 and (rho_m = 1 or b = 0)", {
  g <- c(-1, -0.5, 0, 0.5, 1)
  grid <- expand.grid(rho_m = g, rho_y = g)
  for (b in c(0.7, 0)) {
    got <- .pps_m2_degenerate(grid$rho_m, grid$rho_y, b, sM = 1, s = 1)
    want <- grid$rho_y == 1 & (grid$rho_m == 1 | b == 0)
    expect_identical(got, want)
  }
})

test_that("degenerate points return 1 / 0 / 0.5 by the sign of mu", {
  expect_identical(.pps_m2_p(1, 1, a = 0.5, b = 0.4, sM = 1, s = 1, Delta = 1), 1)
  expect_identical(.pps_m2_p(1, 1, a = -0.5, b = 0.4, sM = 1, s = 1, Delta = 1), 0)
  expect_identical(.pps_m2_p(1, 1, a = 0, b = 0.4, sM = 1, s = 1, Delta = 1), 0.5)
  # b = 0, rho_y = 1: mu = 0 so the tie rule gives 0.5 for any rho_m
  expect_identical(.pps_m2_p(c(-1, 0, 1), c(1, 1, 1), 0.5, 0, 1, 1, 1), rep(0.5, 3))
  # lower order complements, degenerate points included
  expect_identical(.pps_m2_p(1, 1, 0.5, 0.4, 1, 1, 1, lower = TRUE), 0)
  expect_identical(.pps_m2_p(1, 1, -0.5, 0.4, 1, 1, 1, lower = TRUE), 1)
  expect_identical(.pps_m2_p(1, 1, 0, 0.4, 1, 1, 1, lower = TRUE), 0.5)
  g <- c(-1, -0.4, 0.3, 1)
  grid <- expand.grid(rho_m = g, rho_y = g)
  expect_equal(.pps_m2_p(grid$rho_m, grid$rho_y, 0.5, 0.4, 1, 1, 1, lower = TRUE),
               1 - .pps_m2_p(grid$rho_m, grid$rho_y, 0.5, 0.4, 1, 1, 1),
               tolerance = 1e-14)
})

test_that("mu = 0 makes the whole square 0.5", {
  g <- seq(-1, 1, length.out = 9)
  grid <- expand.grid(rho_m = g, rho_y = g)
  for (pars in list(c(0, 0.7, 1, 1, 1), c(0.5, 0, 1, 1, 1), c(0.5, 0.7, 1, 1, 0))) {
    got <- .pps_m2_p(grid$rho_m, grid$rho_y, pars[1], pars[2], pars[3], pars[4], pars[5])
    expect_identical(got, rep(0.5, nrow(grid)))
  }
})

test_that("P - 0.5 keeps the sign of mu over the whole square", {
  g <- seq(-1, 1, length.out = 41)
  grid <- expand.grid(rho_m = g, rho_y = g)
  set.seed(41)
  for (i in 1:30) {
    a <- stats::rnorm(1)
    b <- stats::rnorm(1)
    Delta <- sample(c(1, 2, -1), 1)
    p <- .pps_m2_p(grid$rho_m, grid$rho_y, a, b, stats::runif(1, 0.3, 2),
                   stats::runif(1, 0.3, 2), Delta)
    expect_true(all(sign(p - 0.5) == sign(a * b * Delta)))
  }
})

test_that("inputs are validated", {
  expect_error(.pps_m2_p(1.2, 0, 0.5, 0.4, 1, 1, 1), "rho")
  expect_error(.pps_m2_p(0, NA_real_, 0.5, 0.4, 1, 1, 1), "rho")
  expect_error(.pps_m2_p(c(0, 0.5), c(0, 0.5, 1), 0.5, 0.4, 1, 1, 1), "length")
  expect_error(.pps_m2_p(0, 0, 0.5, 0.4, 0, 1, 1), "sM")
  expect_error(.pps_m2_p(0, 0, 0.5, 0.4, 1, 0, 1), "s")
})

test_that("attainable range matches the closed form and the grid extremes", {
  g <- seq(-1, 1, length.out = 81)
  grid <- expand.grid(rho_m = g, rho_y = g)
  set.seed(42)
  for (i in 1:30) {
    a <- stats::rnorm(1)
    b <- stats::rnorm(1)
    Delta <- sample(c(1, 2, -1), 1)
    sM <- stats::runif(1, 0.3, 2)
    s <- stats::runif(1, 0.3, 2)
    mu <- a * b * Delta
    rg <- .pps_m2_range(a, b, sM, s, Delta)
    p <- .pps_m2_p(grid$rho_m, grid$rho_y, a, b, sM, s, Delta)
    edge <- stats::pnorm(mu / (2 * sqrt(b^2 * sM^2 + s^2)))
    if (mu > 0) {
      expect_equal(c(rg$lower, rg$upper), c(edge, 1), tolerance = 1e-12)
    } else {
      expect_equal(c(rg$lower, rg$upper), c(0, edge), tolerance = 1e-12)
    }
    expect_equal(c(rg$lower_closed, rg$upper_closed), c(TRUE, TRUE))
    expect_equal(c(min(p), max(p)), c(rg$lower, rg$upper), tolerance = 1e-12)
    lo <- .pps_m2_range(a, b, sM, s, Delta, lower = TRUE)
    expect_equal(c(lo$lower, lo$upper), 1 - c(rg$upper, rg$lower), tolerance = 1e-14)
  }
  flat <- .pps_m2_range(0, 0.5, 1, 1, 1)
  expect_equal(c(flat$lower, flat$upper), c(0.5, 0.5))
})

test_that("the level curve needs sign(mu) = sign(z_t): no false crossings", {
  # Codex rev-3 blocker: a = Delta = b = sM = s = 1, t = Phi(-1) reported
  # (rho_m, rho_y) = (1, 0.5), where P is really Phi(1).
  cv <- .pps_m2_curve(stats::pnorm(-1), rho_m = 1, a = 1, b = 1, sM = 1, s = 1, Delta = 1)
  expect_identical(cv$status, "empty")
  expect_true(all(is.na(cv$curve$rho_y)))
  # Fable rev-3: v = (mu / z_t)^2 also solves level 1 - t (mu = 0.6, t = 0.35)
  cv2 <- .pps_m2_curve(0.35, rho_m = seq(-1, 1, 0.1), a = 0.6, b = 1, sM = 1, s = 1, Delta = 1)
  expect_identical(cv2$status, "empty")
  expect_true(all(is.na(cv2$curve$rho_y)))
})

test_that("level-curve points lie on the level; off-domain solutions are NA", {
  set.seed(43)
  rm <- seq(-1, 1, by = 0.05)
  for (i in 1:60) {
    a <- stats::rnorm(1)
    b <- stats::rnorm(1)
    Delta <- sample(c(1, 2, -1), 1)
    sM <- stats::runif(1, 0.3, 2)
    s <- stats::runif(1, 0.3, 2)
    lower <- stats::runif(1) < 0.5
    t <- stats::runif(1, 0.03, 0.97)
    cv <- .pps_m2_curve(t, rm, a, b, sM, s, Delta, lower = lower)
    expect_identical(cv$curve$rho_m, rm)
    ok <- !is.na(cv$curve$rho_y)
    expect_true(all(abs(cv$curve$rho_y[ok]) <= 1 + 1e-12))
    if (any(ok)) {
      p <- .pps_m2_p(cv$curve$rho_m[ok], pmin(1, pmax(-1, cv$curve$rho_y[ok])),
                     a, b, sM, s, Delta, lower = lower)
      expect_equal(p, rep(t, sum(ok)), tolerance = 1e-8)
    }
    # brute force: along each rho_m a sign change of P - t exists iff a point is returned
    ry <- seq(-1, 1, length.out = 4001)
    for (k in which(!ok)) {
      pk <- .pps_m2_p(rep(rm[k], length(ry)), ry, a, b, sM, s, Delta, lower = lower)
      expect_true(all(pk > t) || all(pk < t) || cv$status == "empty")
    }
    for (k in which(ok)) {
      pk <- .pps_m2_p(rep(rm[k], length(ry)), ry, a, b, sM, s, Delta, lower = lower)
      expect_true(any(diff(sign(pk - t)) != 0))
    }
  }
})

test_that("mu = 0: empty for t != 0.5, whole domain at 0.5; mu != 0 at 0.5 is empty", {
  rm <- seq(-1, 1, by = 0.5)
  expect_identical(.pps_m2_curve(0.3, rm, 0, 0.7, 1, 1, 1)$status, "empty")
  expect_identical(.pps_m2_curve(0.5, rm, 0, 0.7, 1, 1, 1)$status, "whole_domain")
  expect_identical(.pps_m2_curve(0.5, rm, 0.5, 0.7, 1, 1, 1)$status, "empty")
})

test_that("extreme levels use qnorm directly", {
  # a = b = sM = s = Delta = 1: mu = 1, v <= 8, so z_t near 9 needs v near 0.012.
  rm <- seq(-1, 1, by = 0.25)
  for (lower in c(FALSE, TRUE)) {
    # lower order reaches 1e-20 directly; 1 - 1e-20 would round to 1
    t <- if (lower) 1e-20 else 1 - 1e-12
    cv <- .pps_m2_curve(t, rm, 1, 1, 1, 1, 1, lower = lower)
    ok <- !is.na(cv$curve$rho_y)
    expect_true(any(ok))
    zt <- if (lower) -stats::qnorm(t) else stats::qnorm(t)
    v <- 2 * (1 - rm[ok]) + 2 * (1 - cv$curve$rho_y[ok])
    expect_equal(1 / sqrt(v), rep(zt, sum(ok)), tolerance = 1e-8)
  }
})

# ==============================================================================
# T4: exported function, result object, crossings, ranges, print
# ==============================================================================

pps_res <- function(x_ref = 0, x_value = 1, d = pps_data()) {
  pmed(Y ~ X + M + C, formula_m = M ~ X + C, data = d, treatment = "X",
       mediator = "M", method = "plugin", x_ref = x_ref, x_value = x_value,
       n_sim = 2000, seed = 1)
}

test_that("Method 1 returns the documented object", {
  ex <- pps_extract()
  p <- .pps_prepare(ex)
  r <- pmed_probability_sensitivity(ex, method = "residual_correlation")
  expect_s7_class(r, PmedProbabilitySensitivity)
  expect_identical(r@method, "residual_correlation")
  expect_identical(r@held_arm, 1L)
  expect_identical(r@outcome_order, "higher")
  expect_equal(r@threshold, 0.5)
  expect_named(r@scenarios, c("rho", "p_med", "degenerate"))
  expect_equal(r@scenarios$rho, seq(-0.6, 0.6, by = 0.01))
  expect_equal(r@scenarios$p_med,
               .pps_m1_p(r@scenarios$rho, p$a, p$b, p$sM, p$s, p$Delta))
  expect_false(any(r@scenarios$degenerate))
  expect_equal(r@reference$closed_form, .pps_m1_p0(p$a, p$b, p$sM, p$s, p$Delta))
  expect_null(r@reference$fit_estimate)
  expect_equal(r@contrast$Delta, 1)
  expect_equal(r@contrast$mu, p$a * p$b)
  expect_equal(r@range_evaluated$lower, min(r@scenarios$p_med))
  expect_equal(r@range_evaluated$upper, max(r@scenarios$p_med))
  expect_equal(r@range_attainable[c("lower", "upper")],
               .pps_m1_range(p$a, p$b, p$sM, p$s, p$Delta)[c("lower", "upper")])
  expect_equal(r@crossings$rho, p$b * p$sM / sqrt((p$b * p$sM)^2 + p$s^2))
  expect_true(r@crossings$crosses)
  expect_false(r@diagnostics$identically_at_threshold)
})

test_that("crossings carry in_grid for the supplied rho grid", {
  ex <- pps_extract()
  p <- .pps_prepare(ex)
  rs <- p$b * p$sM / sqrt((p$b * p$sM)^2 + p$s^2)
  wide <- pmed_probability_sensitivity(ex, rho = seq(-0.95, 0.95, by = 0.05))
  narrow <- pmed_probability_sensitivity(ex, rho = seq(rs + 0.05, rs + 0.3, by = 0.01))
  expect_true(wide@crossings$in_grid || abs(rs) > 0.95)
  expect_false(narrow@crossings$in_grid)
  expect_equal(narrow@crossings$rho, rs)
})

test_that("lower order maps the scale, the threshold and the flags", {
  ex <- pps_extract()
  hi <- pmed_probability_sensitivity(ex, threshold = 0.45)
  lo <- pmed_probability_sensitivity(ex, outcome_order = "lower", threshold = 0.55)
  expect_gt(nrow(hi@crossings), 0L)
  expect_equal(lo@scenarios$p_med, 1 - hi@scenarios$p_med, tolerance = 1e-14)
  expect_equal(lo@reference$closed_form, 1 - hi@reference$closed_form, tolerance = 1e-14)
  expect_equal(lo@crossings$rho, hi@crossings$rho, tolerance = 1e-9)
  expect_equal(c(lo@range_attainable$lower, lo@range_attainable$upper),
               1 - c(hi@range_attainable$upper, hi@range_attainable$lower),
               tolerance = 1e-14)
  expect_equal(c(lo@range_attainable$lower_closed, lo@range_attainable$upper_closed),
               c(hi@range_attainable$upper_closed, hi@range_attainable$lower_closed))
  expect_identical(lo@outcome_order, "lower")
})

test_that("a * Delta = 0 is flat: identically_at_threshold only at threshold 0.5", {
  ex <- pps_extract()
  ex@a_path <- 0
  ex@data <- NULL  # hand-edited slot: skip the unweighted-refit check
  at <- pmed_probability_sensitivity(ex)
  expect_true(at@diagnostics$identically_at_threshold)
  expect_equal(nrow(at@crossings), 0L)
  expect_true(all(at@scenarios$p_med == 0.5))
  off <- pmed_probability_sensitivity(ex, threshold = 0.3)
  expect_false(off@diagnostics$identically_at_threshold)
  expect_equal(nrow(off@crossings), 0L)
})

test_that("Method 2 returns the documented object", {
  ex <- pps_extract()
  p <- .pps_prepare(ex)
  r <- pmed_probability_sensitivity(ex, method = "gaussian_cross_world")
  expect_named(r@scenarios, c("rho_m", "rho_y", "p_med", "degenerate"))
  expect_equal(nrow(r@scenarios), 441L)
  expect_equal(r@scenarios$p_med,
               .pps_m2_p(r@scenarios$rho_m, r@scenarios$rho_y, p$a, p$b, p$sM, p$s, p$Delta))
  expect_equal(sum(r@scenarios$degenerate), 1L)
  expect_true(r@scenarios$degenerate[r@scenarios$rho_m == 1 & r@scenarios$rho_y == 1])
  expect_equal(r@reference$closed_form, .pps_m1_p0(p$a, p$b, p$sM, p$s, p$Delta))
  expect_equal(nrow(r@crossings), 0L)
  expect_identical(r@diagnostics$level_set_status, "empty")
  expect_equal(c(r@range_attainable$lower, r@range_attainable$upper),
               unlist(.pps_m2_range(p$a, p$b, p$sM, p$s, p$Delta)[c("lower", "upper")]),
               ignore_attr = TRUE)
  expect_equal(r@range_evaluated$upper, 1)
})

test_that("Method 2 crossings lie on a level inside the attainable range", {
  ex <- pps_extract()
  p <- .pps_prepare(ex)
  rg <- .pps_m2_range(p$a, p$b, p$sM, p$s, p$Delta)
  lvl <- (rg$lower + 0.5 * (rg$upper - rg$lower)) # strictly inside, on the mu sign side
  lvl <- if (p$mu > 0) max(lvl, 0.5 + 1e-3) else min(lvl, 0.5 - 1e-3)
  r <- pmed_probability_sensitivity(ex, method = "gaussian_cross_world", threshold = lvl)
  expect_identical(r@diagnostics$level_set_status, "curve")
  expect_gt(nrow(r@crossings), 0L)
  expect_named(r@crossings, c("rho_m", "rho_y", "in_grid", "crosses"))
  pp <- .pps_m2_p(r@crossings$rho_m, r@crossings$rho_y, p$a, p$b, p$sM, p$s, p$Delta)
  expect_equal(pp, rep(lvl, nrow(r@crossings)), tolerance = 1e-8)
  expect_true(all(r@crossings$crosses))
})

test_that("Method 2: mu = 0 gives the whole domain at 0.5", {
  ex <- pps_extract()
  ex@b_path <- 0
  ex@data <- NULL  # hand-edited slot: skip the unweighted-refit check
  r <- pmed_probability_sensitivity(ex, method = "gaussian_cross_world")
  expect_true(r@diagnostics$identically_at_threshold)
  expect_identical(r@diagnostics$level_set_status, "whole_domain")
  expect_true(all(r@scenarios$p_med == 0.5))
  expect_equal(nrow(r@crossings), 0L)
})

test_that("rho and scenarios are checked against the method", {
  ex <- pps_extract()
  expect_error(pmed_probability_sensitivity(ex, method = "gaussian_cross_world",
                                            rho = c(-0.1, 0.1)), "rho")
  expect_error(pmed_probability_sensitivity(ex, method = "residual_correlation",
                                            scenarios = data.frame(rho_m = 0, rho_y = 0)),
               "scenarios")
  sc <- data.frame(rho_m = c(-0.5, 0.5), rho_y = c(0.2, -0.2))
  r <- pmed_probability_sensitivity(ex, method = "gaussian_cross_world", scenarios = sc)
  expect_equal(r@scenarios[c("rho_m", "rho_y")], sc, ignore_attr = TRUE)
})

test_that("PmedResult supplies its contrast; MediationData takes x_ref/x_value", {
  res <- pps_res(x_ref = 0, x_value = 2)
  r1 <- pmed_probability_sensitivity(res)
  expect_equal(r1@contrast$Delta, 2)
  expect_equal(r1@contrast$x_value, 2)
  r2 <- pmed_probability_sensitivity(res@source_extract, x_ref = 0, x_value = 2)
  expect_equal(r2@scenarios$p_med, r1@scenarios$p_med)
  expect_error(pmed_probability_sensitivity(res, x_value = 3), "PmedResult")
  expect_error(pmed_probability_sensitivity(res@source_extract, bogus = 1), "bogus")
  expect_error(pmed_probability_sensitivity(list()), "PmedResult")
  # held_arm picks the held value and does not change the Gaussian numbers
  h0 <- pmed_probability_sensitivity(res, held_arm = 0L)
  expect_identical(h0@held_arm, 0L)
  expect_equal(h0@contrast$held_value, 0)
  expect_equal(r1@contrast$held_value, 2)
  expect_equal(h0@scenarios$p_med, r1@scenarios$p_med)
})

test_that("fit_estimate is informational and mapped to the reported scale", {
  res <- pps_res()
  hi <- pmed_probability_sensitivity(res)
  lo <- pmed_probability_sensitivity(res, outcome_order = "lower")
  expect_equal(hi@reference$fit_estimate$estimate, res@estimate)
  expect_equal(lo@reference$fit_estimate$estimate, 1 - res@estimate)
  expect_identical(hi@reference$fit_estimate$method, "plugin")
})

test_that("the closed-form reference agrees with a large plugin run", {
  d <- pps_data(n = 400, seed = 8)
  for (xv in c(1, 2)) {
    res <- pmed(Y ~ X + M + C, formula_m = M ~ X + C, data = d, treatment = "X",
                mediator = "M", method = "plugin", x_ref = 0, x_value = xv,
                n_sim = 1e6, seed = 3)
    r <- pmed_probability_sensitivity(res)
    # MC SE <= 0.5 / sqrt(1e6) = 0.0005; 4 SE = 0.002
    expect_lt(abs(r@reference$closed_form - res@estimate), 0.002)
  }
})

test_that("print states what is held or relaxed and the scenario caveats", {
  ex <- pps_extract()
  o1 <- paste(utils::capture.output(print(pmed_probability_sensitivity(ex))), collapse = "\n")
  expect_match(o1, "residual correlation", ignore.case = TRUE)
  expect_match(o1, "A5")
  expect_match(o1, "not identified", ignore.case = TRUE)
  expect_match(o1, "sampling uncertainty", ignore.case = TRUE)
  expect_match(o1, "not a complete joint", ignore.case = TRUE)
  r2 <- pmed_probability_sensitivity(ex, method = "gaussian_cross_world")
  o2 <- paste(utils::capture.output(print(r2)), collapse = "\n")
  expect_match(o2, "cross-world", ignore.case = TRUE)
  expect_match(o2, "relaxed", ignore.case = TRUE)
  expect_match(o2, "not identified", ignore.case = TRUE)
  expect_match(o1, "attainable", ignore.case = TRUE)
})

test_that("invisible return from print", {
  r <- pmed_probability_sensitivity(pps_extract())
  utils::capture.output(vis <- withVisible(print(r)))
  expect_identical(vis$visible, FALSE)
})

# ==============================================================================
# T5: plot() methods (base graphics)
# ==============================================================================

with_null_device <- function(code) {
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off(), add = TRUE)
  force(code)
}

pps_m1 <- function(...) pmed_probability_sensitivity(pps_extract(), ...)
pps_m2 <- function(...) {
  pmed_probability_sensitivity(pps_extract(), method = "gaussian_cross_world", ...)
}

test_that("plot() runs for every applicable type and returns x invisibly", {
  r1 <- pps_m1()
  r2 <- pps_m2()
  for (obj_type in list(list(r1, "trace"), list(r1, "range"),
                        list(r2, "trace"), list(r2, "contour"), list(r2, "range"))) {
    with_null_device({
      vis <- withVisible(plot(obj_type[[1]], type = obj_type[[2]]))
    })
    expect_false(vis$visible)
    expect_identical(vis$value, obj_type[[1]])
  }
  with_null_device(expect_no_error(plot(r1)))            # default type
  with_null_device(expect_no_error(plot(pps_m1(outcome_order = "lower"), type = "trace")))
})

test_that("type is validated and contour needs Method 2", {
  r1 <- pps_m1()
  with_null_device({
    expect_error(plot(r1, type = "heat"), "type")
    expect_error(plot(r1, type = "contour"), "gaussian_cross_world")
  })
})

test_that("contour requires a complete rectangular grid", {
  bad <- data.frame(rho_m = c(-0.5, 0, 0.5, 0.2), rho_y = c(0, 0.3, -0.3, 0.9))
  r <- pps_m2(scenarios = bad)
  with_null_device(expect_error(plot(r, type = "contour"), "regular grid"))
  ok <- expand.grid(rho_m = c(-1, -0.2, 0.3, 1), rho_y = c(-0.9, 0, 0.4, 0.6, 1))
  with_null_device(expect_no_error(plot(pps_m2(scenarios = ok), type = "contour")))
  # a single value per axis cannot form a contour
  one <- data.frame(rho_m = c(0, 0), rho_y = c(0, 0.5))
  with_null_device(expect_error(plot(pps_m2(scenarios = one), type = "contour"), "regular grid"))
})

test_that("plot spec: stored threshold, neutral 0.5, reference and footer", {
  for (thr in c(0.5, 0.45)) {
    r1 <- pps_m1(threshold = thr)
    r2 <- pps_m2(threshold = thr)
    for (spec in list(.pps_plot_spec(r1, "trace"), .pps_plot_spec(r1, "range"),
                      .pps_plot_spec(r2, "trace"), .pps_plot_spec(r2, "contour"),
                      .pps_plot_spec(r2, "range"))) {
      expect_equal(spec$levels$threshold, thr)
      expect_equal(spec$levels$neutral, 0.5)
      expect_match(spec$footer, "sensitivity range", ignore.case = TRUE)
      expect_match(spec$footer, "sampling uncertainty", ignore.case = TRUE)
    }
  }
  expect_equal(.pps_plot_spec(pps_m1(), "trace")$levels$reference,
               pps_m1()@reference$closed_form)
  expect_match(.pps_plot_spec(pps_m1(), "trace")$title, "A5")
  expect_match(.pps_plot_spec(pps_m2(), "trace")$title, "A5 relaxed")
})

test_that("Method 1 trace spec holds the scenario curve and in-grid crossings", {
  r <- pps_m1(rho = seq(-0.2, 0.2, by = 0.01), threshold = 0.5)
  sp <- .pps_plot_spec(r, "trace")
  expect_equal(sp$curves[[1]]$x, r@scenarios$rho)
  expect_equal(sp$curves[[1]]$y, r@scenarios$p_med)
  expect_equal(sp$reference$x, 0)
  expect_equal(sp$reference$y, r@reference$closed_form)
  # rho* (about 0.30 here) lies outside this grid: not drawn, but noted
  expect_equal(nrow(sp$crossing_points), 0L)
  expect_match(paste(sp$notes, collapse = " "), "outside the plotted")
  wide <- .pps_plot_spec(pps_m1(rho = seq(-0.9, 0.9, by = 0.01)), "trace")
  expect_equal(nrow(wide$crossing_points), 1L)
  expect_equal(wide$crossing_points$y, 0.5)
  # lower order plots the reported scale
  lo <- pps_m1(outcome_order = "lower")
  expect_equal(.pps_plot_spec(lo, "trace")$curves[[1]]$y, lo@scenarios$p_med)
})

test_that("Method 2 trace spec draws the two one-at-a-time slices", {
  r <- pps_m2()
  sp <- .pps_plot_spec(r, "trace")
  expect_length(sp$curves, 2L)
  p <- .pps_prepare(pps_extract())
  x <- sp$curves[[1]]$x
  expect_equal(sp$curves[[1]]$y, .pps_m2_p(x, 0, p$a, p$b, p$sM, p$s, p$Delta))
  expect_equal(sp$curves[[2]]$y, .pps_m2_p(0, x, p$a, p$b, p$sM, p$s, p$Delta))
  expect_equal(sp$curves[[1]]$y[x == 0], r@reference$closed_form)
  expect_equal(sp$curves[[2]]$y[x == 0], r@reference$closed_form)
})

test_that("contour spec is the scenario matrix with the level curve and reference", {
  r <- pps_m2(threshold = 0.56)
  sp <- .pps_plot_spec(r, "contour")
  expect_equal(sp$x, sort(unique(r@scenarios$rho_m)))
  expect_equal(sp$y, sort(unique(r@scenarios$rho_y)))
  i <- 7
  j <- 15
  hit <- r@scenarios$rho_m == sp$x[i] & r@scenarios$rho_y == sp$y[j]
  expect_equal(sp$z[i, j], r@scenarios$p_med[hit])
  expect_equal(sp$curve$rho_m, r@crossings$rho_m)
  expect_equal(sp$curve$rho_y, r@crossings$rho_y)
  expect_equal(c(sp$reference$x, sp$reference$y), c(0, 0))
})

test_that("range spec carries both ranges and open/closed markers", {
  r <- pps_m1()
  sp <- .pps_plot_spec(r, "range")
  expect_equal(sp$ranges$attainable[c("lower", "upper")], r@range_attainable[c("lower", "upper")])
  expect_equal(sp$ranges$evaluated[c("lower", "upper")], r@range_evaluated[c("lower", "upper")])
  # closed ends are filled (pch 16), non-attained ends open (pch 1)
  att <- r@range_attainable
  expect_equal(sp$markers$attainable$lower, if (att$lower_closed) 16L else 1L)
  expect_equal(sp$markers$attainable$upper, if (att$upper_closed) 16L else 1L)
  expect_equal(sp$markers$evaluated, list(lower = 16L, upper = 16L))
})

test_that("flat results still plot (identically at the threshold)", {
  ex <- pps_extract()
  ex@a_path <- 0
  ex@data <- NULL  # hand-edited slot: skip the unweighted-refit check
  r <- pmed_probability_sensitivity(ex)
  with_null_device({
    for (ty in c("trace", "range")) expect_no_error(plot(r, type = ty))
  })
  sp <- .pps_plot_spec(r, "trace")
  expect_gt(diff(sp$ylim), 0)
  expect_match(paste(sp$notes, collapse = " "), "whole domain", ignore.case = TRUE)
})

test_that("the drawn threshold is the stored threshold", {
  seen <- list()
  testthat::local_mocked_bindings(
    abline = function(h = NULL, v = NULL, ...) {
      seen[[length(seen) + 1L]] <<- list(h = h, v = v)
      invisible(NULL)
    },
    .package = "graphics"
  )
  r <- pps_m1(threshold = 0.45)
  with_null_device(plot(r, type = "trace"))
  hs <- unlist(lapply(seen, `[[`, "h"))
  expect_true(0.45 %in% hs)
  expect_true(0.5 %in% hs)
  seen <- list()
  with_null_device(plot(r, type = "range"))
  vs <- unlist(lapply(seen, `[[`, "v"))
  expect_true(0.45 %in% vs)
  expect_true(0.5 %in% vs)
})

test_that("Method 2 trace under lower order plots 1 - P", {
  hi <- .pps_plot_spec(pps_m2(), "trace")
  lo <- .pps_plot_spec(pps_m2(outcome_order = "lower"), "trace")
  for (k in 1:2) {
    expect_equal(lo$curves[[k]]$y, 1 - hi$curves[[k]]$y, tolerance = 1e-14)
  }
  expect_equal(lo$levels$reference, 1 - hi$levels$reference, tolerance = 1e-14)
})

test_that("contour rejects a duplicated scenario row even on a complete grid", {
  ok <- expand.grid(rho_m = c(-1, 0, 1), rho_y = c(-1, 0.5, 1))
  dup <- rbind(ok, ok[1, ])
  with_null_device(expect_error(plot(pps_m2(scenarios = dup), type = "contour"),
                                "regular grid"))
})

# --- adversarial-review regressions -------------------------------------------

test_that("Method 1 roots survive a tiny s / (|b| sM) ratio", {
  for (args in list(c(0.6, 1, 1, 1, 1e-6, 1), c(0.6, 1, 1e3, 1, 1, 1),
                    c(0.6, 1, 1, 1, 1e-5, 1))) {
    r <- do.call(.pps_m1_roots, as.list(args))
    expect_equal(nrow(r), 1L)
    z <- .pps_m1_z(r$rho, args[2], args[3], args[4], args[5], args[6])
    expect_equal(z, stats::qnorm(args[1]), tolerance = 1e-3)
  }
})

test_that("a tangent root is reported once", {
  rg <- .pps_m1_range(1, 1, 1, 1, 1)
  r <- .pps_m1_roots(rg$upper, 1, 1, 1, 1, 1)
  expect_equal(nrow(r), 1L)
  expect_false(r$crosses)
})

test_that("magnitudes that overflow the closed forms are rejected, not mis-computed", {
  expect_error(.pps_m1_p(0.3, 1, 1e200, 1, 1, 1), "1e50")
  expect_error(.pps_m1_p(0.3, 1, 1, 1, 1e200, 1), "1e50")
  expect_error(.pps_m1_roots(0.6, 1e160, 1, 1, 1, 1), "1e50")
  expect_error(.pps_m1_p(0.3, 1, 1, 1, 1e-200, 1), "1e50")
})

test_that("matrix rho is rejected", {
  expect_error(.pps_validate_args("residual_correlation",
                                  rho = matrix(c(0.1, 0.2, 0.3, 0.4), 2)), "rho")
})

test_that("unsorted rho is drawn in increasing order", {
  s <- pmed_probability_sensitivity(pps_extract(), rho = c(0.5, -0.5, 0.2, 0))
  sp <- .pps_plot_spec(s)
  expect_equal(sp$curves[[1]]$x, c(-0.5, 0, 0.2, 0.5))
  expect_equal(sp$curves[[1]]$y,
               .pps_m1_p(c(-0.5, 0, 0.2, 0.5), s@diagnostics$params$a,
                         s@diagnostics$params$b, s@diagnostics$params$sM,
                         s@diagnostics$params$s, s@contrast$Delta))
})

test_that("the S7 validator rejects a default-constructed or hollow object", {
  expect_error(PmedProbabilitySensitivity(method = "residual_correlation",
                                          held_arm = 1L, outcome_order = "higher"),
               "scenarios")
  s <- pmed_probability_sensitivity(pps_extract())
  expect_error({ s@scenarios <- data.frame(zz = 1) }, "scenarios")
  expect_error({ s@contrast <- list() }, "contrast")
})

test_that("Method 2 print does not claim a domain-wide miss from a coarse grid", {
  s <- pmed_probability_sensitivity(
    pps_extract(), method = "gaussian_cross_world",
    scenarios = data.frame(rho_m = 0, rho_y = 0), threshold = 0.95
  )
  txt <- paste(utils::capture.output(print(s)), collapse = "\n")
  if (identical(s@diagnostics$level_set_status, "empty")) {
    expect_match(txt, "No scenario in the domain")
  } else {
    expect_false(grepl("No scenario in the domain", txt, fixed = TRUE))
    expect_match(txt, "supplied rho_m")
  }
})

test_that("Method 2 trace uses Delta and marks threshold crossings", {
  ex <- pps_extract()
  s <- pmed_probability_sensitivity(ex, method = "gaussian_cross_world",
                                    x_ref = 0, x_value = 2, threshold = 0.6)
  sp <- .pps_plot_spec(s)
  prm <- s@diagnostics$params
  expect_equal(s@contrast$Delta, 2)
  expect_equal(sp$curves[[1]]$y,
               .pps_m2_p(sp$curves[[1]]$x, 0, prm$a, prm$b, prm$sM, prm$s, 2))
  cp <- sp$crossing_points
  expect_gt(nrow(cp), 0L)
  expect_true(all(cp$y == 0.6))
  ## each marked x lies on a curve at the threshold
  on_curve <- vapply(seq_len(nrow(cp)), function(i) {
    any(abs(c(.pps_m2_p(cp$x[i], 0, prm$a, prm$b, prm$sM, prm$s, 2),
              .pps_m2_p(0, cp$x[i], prm$a, prm$b, prm$sM, prm$s, 2)) - 0.6) < 5e-3)
  }, logical(1))
  expect_true(all(on_curve))
})

test_that("Method 2 in_grid means rho_y inside the supplied rho_y range", {
  ex <- pps_extract()
  sc <- expand.grid(rho_m = seq(-1, 1, by = 0.5), rho_y = seq(-0.2, 0.4, by = 0.1))
  s <- pmed_probability_sensitivity(ex, method = "gaussian_cross_world",
                                    scenarios = sc, threshold = 0.55)
  cr <- s@crossings
  expect_gt(nrow(cr), 0L)
  expect_equal(cr$in_grid, cr$rho_y >= -0.2 & cr$rho_y <= 0.4)
  expect_true(any(cr$in_grid) && any(!cr$in_grid))
})

# ---- Codex review regressions (gpt-6.2-sol) ----------------------------------

test_that("terms that are not raw columns do not bypass the unweighted check", {
  set.seed(7)
  d <- data.frame(X = stats::rnorm(100), C = stats::rnorm(100))
  d$M <- d$X + stats::rnorm(100)
  d$Y <- d$M + stats::rnorm(100)
  ym <- stats::lm(Y ~ X + M + I(C^2), d)
  ex <- function(m) {
    extract_mediation(m, treatment = "X", mediator = "M", model_y = ym, data = d)
  }
  ## weights plus a transformed term
  expect_error(
    pmed_probability_sensitivity(
      ex(stats::lm(M ~ X + I(C^2), d, weights = exp(X)))),
    "unweighted")
  ## a treatment-dependent offset is not an ordinary least-squares fit either (a
  ## column, because medfit after 0.27.0 refuses offset(X) itself, medfit #798)
  d$o <- d$X
  expect_error(
    pmed_probability_sensitivity(ex(stats::lm(M ~ X + I(C^2) + offset(o), d))),
    "unweighted")
  ## the genuine unweighted fit with a transformed term is accepted and verified
  ok <- pmed_probability_sensitivity(ex(stats::lm(M ~ X + I(C^2), d)))
  expect_true(ok@diagnostics$unweighted_verified)
})

test_that("Method 1 never reports a root outside (-1, 1) or off the level", {
  ## rho* = beta / sqrt(beta^2 + s^2) rounds to 1 here: not representable
  r <- .pps_m1_roots(0.5, 1, 1, 1, 1e-9, 1)
  expect_true(all(abs(r$rho) < 1))
  ## the reported rho is within one representable step of the true root
  zt <- stats::qnorm(0.6)
  r <- .pps_m1_roots(0.6, 1, 1, 1, 1e-6, 1)
  expect_equal(nrow(r), 1L)
  step <- 2.3e-16
  z_lo <- .pps_m1_z(r$rho - step, 1, 1, 1, 1e-6, 1) - zt
  z_hi <- .pps_m1_z(min(r$rho + step, 1 - 1e-16), 1, 1, 1, 1e-6, 1) - zt
  expect_lte(z_lo * z_hi, 0)
})

test_that("lower-tail reference and ranges do not cancel to zero", {
  expect_gt(.pps_m1_p0(1, 1, 1, 1, 30, lower = TRUE), 0)
  expect_equal(.pps_m1_p0(1, 1, 1, 1, 30, lower = TRUE),
               stats::pnorm(-30 / 2), tolerance = 1e-10)
  rg <- .pps_m2_range(1, 1, 1, 1, 30, lower = TRUE)
  expect_gt(rg$upper, 0)
  expect_equal(rg$upper, stats::pnorm(-30 / (2 * sqrt(2))), tolerance = 1e-10)
  expect_equal(rg$lower, 0)
  ## negative mu mirrors it
  rn <- .pps_m2_range(-1, 1, 1, 1, 30, lower = TRUE)
  expect_equal(rn$upper, 1)
  expect_equal(rn$lower, stats::pnorm(30 / (2 * sqrt(2))), tolerance = 1e-10)
  ## end to end: the attainable upper end covers every evaluated scenario
  set.seed(7)
  d <- data.frame(X = stats::rnorm(100))
  d$M <- d$X + stats::rnorm(100)
  d$Y <- d$M + stats::rnorm(100)
  f <- extract_mediation(stats::lm(M ~ X, d), treatment = "X", mediator = "M",
                         model_y = stats::lm(Y ~ X + M, d), data = d)
  s <- pmed_probability_sensitivity(
    f, method = "gaussian_cross_world", outcome_order = "lower", x_value = 30,
    scenarios = data.frame(rho_m = c(-1, 0), rho_y = c(-1, 0)))
  expect_gte(s@range_attainable$upper, max(s@scenarios$p_med))
  expect_gt(s@reference$closed_form, 0)
})

test_that("Method 1 keeps two real roots that are close but not tangent", {
  tt <- stats::pnorm(sqrt(1 / 3))
  ## E = sqrt(1/3) for a = b = sM = s = Delta = 1: the exact maximum is tangent
  tan <- .pps_m1_roots(tt, 1, 1, 1, 1, 1)
  expect_equal(nrow(tan), 1L)
  expect_false(tan$crosses)
  ## a level just below the maximum has two simple, distinct roots
  for (eps in c(1e-10, 1e-12)) {
    two <- .pps_m1_roots(tt - eps, 1, 1, 1, 1, 1)
    expect_equal(nrow(two), 2L)
    expect_true(all(two$crosses))
  }
})

test_that("Method 2 variance does not underflow through b^2 * sM^2", {
  expect_equal(.pps_m2_p(0, 1, 1e50, 1e-170, 1e50, 1, 1), stats::pnorm(1 / sqrt(2)))
  expect_false(.pps_m2_degenerate(0, 1, 1e-170, 1e50, 1))
  rg <- .pps_m2_range(1e50, 1e-170, 1e50, 1, 1)
  expect_equal(rg$lower, stats::pnorm(1e-120 / (2 * sqrt(1 + 1e-240))))
})

test_that("Method 2 keeps a level-curve root on the boundary", {
  cv <- .pps_m2_curve(stats::pnorm(1 / sqrt(8)), -1, 1, 1, 1, 1, 1)
  expect_equal(cv$curve$rho_y, -1)
})

test_that("Method 2 trace reports a crossing that falls exactly on a sample", {
  set.seed(3)
  d <- data.frame(X = stats::rnorm(100))
  d$M <- d$X + stats::rnorm(100)
  d$Y <- d$M + stats::rnorm(100)
  f <- extract_mediation(stats::lm(M ~ X, d), treatment = "X", mediator = "M",
                         model_y = stats::lm(Y ~ X + M, d), data = d)
  p0 <- pmed_probability_sensitivity(f, method = "gaussian_cross_world")
  q <- p0@diagnostics$params
  ## the level is exactly the value the plotted curves take at x = 0
  lev <- .pps_m2_p(0, 0, q$a, q$b, q$sM, q$s, p0@contrast$Delta)
  s <- pmed_probability_sensitivity(f, method = "gaussian_cross_world",
                                    threshold = lev)
  sp <- .pps_plot_spec(s, "trace")
  expect_gte(sum(sp$crossing_points$x == 0), 1L)
})

test_that("results reject missing range flags and matrix scenario columns", {
  d <- data.frame(X = stats::rnorm(60))
  d$M <- d$X + stats::rnorm(60)
  d$Y <- d$M + stats::rnorm(60)
  f <- extract_mediation(stats::lm(M ~ X, d), treatment = "X", mediator = "M",
                         model_y = stats::lm(Y ~ X + M, d), data = d)
  s <- pmed_probability_sensitivity(f)
  ra <- s@range_attainable
  ra$lower_closed <- NA
  expect_error(s@range_attainable <- ra, "lower_closed")
  ev <- s@range_evaluated
  ev$upper_closed <- c(TRUE, FALSE)
  expect_error(s@range_evaluated <- ev, "upper_closed")
  expect_error(
    pmed_probability_sensitivity(f, method = "gaussian_cross_world",
      scenarios = data.frame(rho_m = I(matrix(0, 2, 2)), rho_y = c(0, 0))),
    "finite numeric")
})

test_that("class A endpoints match reference probabilities in both tails", {
  bounds <- function(a, s, ...) .pps_class_a_range(a, 1, 1, s, 1, ...)
  expect_equal(round(.pps_m2_range(1, 1, 1, sqrt(3), 1)$lower, 4), 0.5987)
  expect_equal(round(bounds(1, sqrt(3))$lower, 4), 0.1974)
  expect_equal(round(bounds(-0.843, sqrt(17.13^2 - 1))$upper, 4), 0.9804)
  expect_equal(round(bounds(2 * stats::qnorm(0.5049) * sqrt(2), 1)$lower, 4), 0.0098)
  for (x in c(1e-17, 1e-170)) {
    expect_equal(bounds(2 * sqrt(2) * x, 1)$lower / x, sqrt(2 / pi))
  }
  recovered <- .pps_class_a_range(1e-300, 1e-30, 1, 1, 1e50)
  expect_equal(recovered$lower / 1e-280, 1 / sqrt(2 * pi))
  expect_equal(bounds(18 * sqrt(2), 1, lower = TRUE)$upper / (2 * stats::pnorm(-9)), 1)
})

test_that("range signs survive underflow and outcome reversal", {
  for (lower in c(FALSE, TRUE)) {
    for (a in c(0, 1e-200, 1e-7, -1)) {
      for (b in c(0, 1e-200, 1e-7, 1)) {
        for (delta in c(-1, 1)) {
          r <- .pps_class_a_range(a, b, 1, 1, delta, lower)
          g <- .pps_m2_range(a, b, 1, 1, delta, lower)
          direction <- sign(a) * sign(b) * delta * if (lower) -1 else 1
          expect_identical(r$lower_closed, direction < 0)
          expect_identical(r$upper_closed, direction > 0)
          expect_true(g$lower > r$lower || (g$lower == r$lower && r$lower_closed))
          expect_true(g$upper < r$upper || (g$upper == r$upper && r$upper_closed))
          if (direction == 0) {
            expect_equal(c(r$lower, r$upper, g$lower, g$upper), c(0, 1, 0.5, 0.5))
          }
        }
      }
    }
  }
})

test_that("tiny coefficients keep Gaussian corners and crossings distinct", {
  tiny <- 1e-200
  expect_equal(.pps_m2_p(1, 1, tiny, tiny, 1, 1, 1), 1)
  expect_equal(.pps_m2_p(1, 1, -tiny, tiny, 1, 1, 1), 0)
  expect_equal(.pps_m2_curve(0.5, 1, tiny, tiny, 1, 1, 1)$status, "empty")
  expect_false(.pps_m2_degenerate(0, 1, tiny, 1, 1))
  expect_equal(.pps_m2_p(0, 1, 1, tiny, 1, 1, 1), stats::pnorm(1 / sqrt(2)))
})

test_that("class A is method specific and validates both endpoints", {
  ex <- pps_extract()
  m <- pmed_probability_sensitivity(ex)
  expect_identical(m@range_class_a, list())
  g <- pmed_probability_sensitivity(ex, method = "gaussian_cross_world")
  a <- g@range_class_a
  expect_identical(a$class, "A")
  expect_error(m@range_class_a <- a, "range_class_a")
  expect_error(g@range_class_a <- list(), "range_class_a")
  for (bad in list(list(lower = -1), list(upper = Inf), list(lower = NA_real_),
                   list(lower = 1, upper = 0), list(lower_closed = NA),
                   list(upper_closed = 1), list(class = "B"))) {
    expect_error(g@range_class_a <- utils::modifyList(a, bad), "range_class_a")
  }
  cat <- sensitivity_catalog()
  expect_identical(cat$method[grepl("class_a_range", cat$outputs)], "gaussian_cross_world")
  expect_output(print(g), "Gaussian dependence family")
  expect_output(print(g), "class A")
  expect_output(print(g), "reversal")
  g@range_class_a <- utils::modifyList(a, list(lower = 0.5, log_width = log(0.5)))
  expect_false(any(grepl("reversal", utils::capture.output(print(g)))))
  ex@b_path <- 0
  ex@data <- NULL
  g <- pmed_probability_sensitivity(ex, method = "gaussian_cross_world")
  expect_output(print(g), "0.5 throughout")
  sp <- .pps_plot_spec(g, "range")
  expect_equal(sp$markers$class_a, list(lower = 1L, upper = 1L))
  expect_equal(sp$ranges$attainable$lower, 0.5)
  expect_equal(sp$xlim, c(0, 1))
})

pps_fixed <- function(a, b = 1, lower = FALSE) {
  ex <- pps_extract()
  ex@data <- NULL
  ex@a_path <- a
  ex@b_path <- b
  ex@sigma_m <- 1
  ex@sigma_y <- sqrt(3)
  pmed_probability_sensitivity(ex, method = "gaussian_cross_world",
                               outcome_order = if (lower) "lower" else "higher")
}

test_that("narrow ranges retain their widths even when both endpoints round together", {
  for (x in c(4.1, 8.3, 10, 40)) {
    for (lower in c(TRUE, FALSE)) {
      g <- pps_fixed(4 * x, lower = lower)
      a <- g@range_class_a
      expect_equal(a$log_width, log(2) + stats::pnorm(-x, log.p = TRUE))
      expect_gt(a$log_width, g@diagnostics$gaussian_log_width)
      expect_equal(g@diagnostics$gaussian_log_width, stats::pnorm(-x, log.p = TRUE))
      out <- grep("Attainable range", utils::capture.output(print(g)), value = TRUE)
      expect_length(out, 2)
      expect_false(any(grepl("1.0000, 1.0000|0.0000, 0.0000", out)))
      if (x == 40) expect_true(all(grepl("exp(", out, fixed = TRUE)))
      if (x >= 10) expect_match(.pps_plot_spec(g, "range")$notes, "precision")
    }
  }
  g <- pps_fixed(40)
  a <- g@range_class_a
  a$log_width <- -100
  expect_error(g@range_class_a <- a, "range_class_a")
  expect_match(.pps_fmt_range(.pps_class_a_range(1e-17, 1, 1, 1, 1)), "e-18")
})

test_that("class A rejects empty or incompatible intervals and spurious saturation", {
  g <- pps_fixed(1)
  for (bad in list(list(lower = 0.3, upper = 0.3), list(lower = 0.9, upper = 0.95),
                   list(lower = g@range_attainable$lower), list(lower = 1),
                   list(upper_closed = FALSE), list(log_width = NA_real_), list(log_width = -1))) {
    expect_error(g@range_class_a <- utils::modifyList(g@range_class_a, bad), "range_class_a")
  }
  h <- pps_fixed(1, lower = TRUE)
  a <- h@range_class_a
  a$upper <- h@range_attainable$upper
  a$log_width <- log(a$upper)
  expect_error(h@range_class_a <- a, "range_class_a")
})

test_that("class A prints the right endpoints and marks each end independently", {
  for (lower in c(FALSE, TRUE)) {
    g <- pps_fixed(1, lower = lower)
    out <- utils::capture.output(print(g))
    expected <- if (lower) "[0.0000, 0.8026)" else "(0.1974, 1.0000]"
    label <- "  Attainable range (class A, joint A2 retained and both A5 restrictions relaxed): "
    expect_identical(grep("Attainable range .*class A", out, value = TRUE), paste0(label, expected))
    marks <- .pps_plot_spec(g, "range")$markers$class_a
    expect_identical(marks, if (lower) list(lower = 16L, upper = 1L) else list(lower = 1L, upper = 16L))
    a <- g@range_class_a
    if (lower) a$upper <- 0.5 else a$lower <- 0.5
    a$log_width <- log(0.5)
    g@range_class_a <- a
    expect_false(any(grepl("reversal", utils::capture.output(print(g)))))
  }
})

test_that("tiny nonzero shifts are distinguished from a zero shift in print", {
  g <- pps_fixed(1e-200, 1e-200)
  expect_true(g@diagnostics$shift_underflow)
  out <- utils::capture.output(print(g))
  expect_true("  The shift is nonzero but rounds to zero. Scenario probabilities can round to 0.5." %in% out)
  expect_false(any(grepl("0.5 throughout", out, fixed = TRUE)))
  expect_output(print(g), "reversal")
  expect_false(pps_fixed(0)@diagnostics$shift_underflow)
})

test_that("legacy Gaussian objects still print and draw their original ranges", {
  g <- pps_fixed(1)
  attr(g, "range_class_a") <- NULL
  expect_output(print(g), "Gaussian dependence family")
  expect_false(any(grepl("class A", utils::capture.output(print(g)))))
  expect_named(.pps_plot_spec(g, "range")$ranges, c("attainable", "evaluated"))
})

test_that("equivalent tail calculations can differ by several rounding units", {
  for (lower in c(FALSE, TRUE)) {
    g <- pps_fixed(5.77736466070637, lower = lower)
    a <- g@range_class_a
    expect_equal(exp(a$log_width), a$upper - a$lower)
  }
})

test_that("Gaussian scenarios attain the reported endpoint and stay inside it", {
  # Fixed doubles isolate both rounding directions from platform-specific lm fits.
  b <- 1.1567833974876838
  sm <- 0.95377626070523946
  s <- 1.0766194997966088
  near <- -1 + .Machine$double.eps / 2
  for (a in c(1.0098558766426353, 1.0098558766426358)) {
    for (delta in c(-30, -1, 1, 30)) {
      for (lower in c(FALSE, TRUE)) {
        bounds <- .pps_m2_range(a, b, sm, s, delta, lower)
        p <- .pps_m2_p(c(-1, near, -1, 0, 1), c(-1, -1, near, 0, 1),
                       a, b, sm, s, delta, lower)
        endpoint <- if (xor(delta < 0, lower)) bounds$upper else bounds$lower
        expect_identical(p[1], endpoint)
        expect_true(all(p >= bounds$lower & p <= bounds$upper))
        z <- a * b * delta / sqrt(2 * ((b * sm)^2 + s^2))
        expect_equal(p[4], stats::pnorm(if (lower) -z else z))
      }
    }
  }
})

test_that("rounding in the normal CDF cannot move a scenario outside its range", {
  # Adjacent z values can round in reverse order after pnorm().
  a <- -0.040173069951231183
  b <- 24.663602466299679
  sm <- 0.33278015197984412
  s <- 0.88218091978543189
  delta <- 7.661094066474239
  rho <- c(-1, -1 + .Machine$double.eps / 2, -1 + .Machine$double.eps)
  for (sign_b in c(-1, 1)) {
    lower <- sign_b < 0
    bounds <- .pps_m2_range(a, sign_b * b, sm, s, delta, lower)
    p <- .pps_m2_p(rho, -1, a, sign_b * b, sm, s, delta, lower)
    expect_identical(p[1], bounds$upper)
    expect_true(all(p <= bounds$upper))
    perfect <- .pps_m2_p(-1, 1, a, sign_b * b, sm, s, delta, lower)
    expect_equal(perfect, stats::pnorm(a * delta / (2 * sm)))
  }
})

test_that("an additive extract with a robust covariance matrix stays eligible", {
  set.seed(11)
  n <- 300
  d <- data.frame(X = stats::rnorm(n), C = stats::rnorm(n))
  d$M <- 0.5 * d$X + 0.2 * d$C + stats::rnorm(n)
  d$Y <- 0.4 * d$M + 0.2 * d$X + 0.2 * d$C + stats::rnorm(n)
  ex <- medfit::extract_mediation(stats::lm(M ~ X + C, d), treatment = "X", mediator = "M",
                                  model_y = stats::lm(Y ~ X + M + C, d), data = d,
                                  vcov_fun = function(m) 1.5 * stats::vcov(m))
  expect_true(isTRUE(.refit_agreement(ex)$status))
  expect_false(isTRUE(.refit_agreement(ex, strict = TRUE)$status))
  expect_no_error(pmed_probability_sensitivity(ex))
})
