# Independent Monte Carlo oracle for pmed_probability_sensitivity() (T6 of #75).
#
# The oracle never reuses the b_s / tau inversion under test: worlds are
# simulated directly from known structural parameters. Observational data carry
# correlated structural errors (e_M, e_Y); EVALUATION draws are A5 draws
# (independent worlds, e_Y independent of e_M within a world), matching the
# manuscript's two-draw probability. Spec: docs/specs/SPEC-pmed-probability-
# sensitivity-2026-12-11.md, "Testing strategy" items 3 and 4.
#
# Tolerances: n_draw = 4e6 gives MC SE <= 0.00025, so 0.001 is 4 SE (layer i and
# Method 2); the refit layer (ii) uses 0.004 (about 11 SD of the OLS-refit error
# at N = 1e6). Positive controls must differ from the truth by at least 0.01.

skip_on_cran()

TOL_I <- 0.001
TOL_II <- 0.004
N_DRAW <- 4e6

# P(D > 0) from n draws, in 4 chunks to bound memory
mc_prob <- function(draw_d, n = N_DRAW, chunks = 4L) {
  k <- 0
  per <- n / chunks
  for (i in seq_len(chunks)) k <- k + sum(draw_d(per) > 0)
  k / n
}

# Method 1 truth: structural world, A5 evaluation draws
direct_m1 <- function(a, b_s, sM, tau, Delta, within_rho = 0) {
  mc_prob(function(m) {
    zm1 <- stats::rnorm(m)
    zm2 <- stats::rnorm(m)
    zy1 <- stats::rnorm(m)
    zy2 <- stats::rnorm(m)
    ey1 <- within_rho * zm1 + sqrt(1 - within_rho^2) * zy1
    ey2 <- within_rho * zm2 + sqrt(1 - within_rho^2) * zy2
    b_s * (a * Delta + sM * (zm1 - zm2)) + tau * (ey1 - ey2)
  })
}

# Method 2 truth: fitted marginals, correlated cross-world error pairs
direct_m2 <- function(a, b, sM, s, Delta, rho_m, rho_y) {
  mc_prob(function(m) {
    zm1 <- stats::rnorm(m)
    zm2 <- rho_m * zm1 + sqrt(1 - rho_m^2) * stats::rnorm(m)
    zy1 <- stats::rnorm(m)
    zy2 <- rho_y * zy1 + sqrt(1 - rho_y^2) * stats::rnorm(m)
    b * (a * Delta + sM * (zm1 - zm2)) + s * (zy1 - zy2)
  })
}

# Population OLS limits implied by structural (b_s, tau, rho)
pop_ols <- function(b_s, tau, sM, rho) {
  list(b = b_s + rho * tau / sM, s = tau * sqrt(1 - rho^2))
}

oracle_sets <- list(
  list(a = 1, b_s = 0.6, sM = 1, tau = 0.8, rho = 0.5, Delta = 1),
  list(a = -0.7, b_s = 0.9, sM = 1.3, tau = 0.6, rho = -0.4, Delta = 1),
  list(a = 0.5, b_s = 0.4, sM = 0.8, tau = 1.1, rho = 0.3, Delta = 2)
)

test_that("Method 1 (layer i): formula at population OLS limits equals the direct draw", {
  set.seed(6101)
  for (st in oracle_sets) {
    ols <- pop_ols(st$b_s, st$tau, st$sM, st$rho)
    truth <- direct_m1(st$a, st$b_s, st$sM, st$tau, st$Delta)
    got <- .pps_m1_p(st$rho, st$a, ols$b, st$sM, ols$s, st$Delta)
    expect_lt(abs(got - truth), TOL_I)
    # lower order: the oracle for 1 - P
    got_lo <- .pps_m1_p(st$rho, st$a, ols$b, st$sM, ols$s, st$Delta, lower = TRUE)
    expect_lt(abs(got_lo - (1 - truth)), TOL_I)
  }
})

test_that("Method 1 (layer ii): data with correlated errors, OLS refit, exported function", {
  set.seed(6102)
  N <- 1e6
  for (k in c(1L, 3L)) {
    st <- oracle_sets[[k]]
    X <- if (st$Delta == 1) stats::rbinom(N, 1, 0.5) else stats::rnorm(N)
    zm <- stats::rnorm(N)
    zy <- stats::rnorm(N)
    M <- st$a * X + st$sM * zm
    Y <- 0.2 * X + st$b_s * M + st$tau * (st$rho * zm + sqrt(1 - st$rho^2) * zy)
    d <- data.frame(X = X, M = M, Y = Y)
    ex <- extract_mediation(
      stats::lm(M ~ X, data = d), treatment = "X", mediator = "M",
      model_y = stats::lm(Y ~ X + M, data = d), data = d
    )
    r <- pmed_probability_sensitivity(ex, rho = st$rho, x_ref = 0, x_value = st$Delta)
    truth <- direct_m1(st$a, st$b_s, st$sM, st$tau, st$Delta)
    expect_lt(abs(r@scenarios$p_med - truth), TOL_II)
    # the fitted reference is the rho = 0 value, not the truth under confounding
    p <- .pps_prepare(ex, 0, st$Delta)
    expect_equal(r@reference$closed_form,
                 .pps_m1_p0(p$a, p$b, p$sM, p$s, st$Delta))
  }
})

test_that("Method 1 roots: the direct draw at each root equals the level", {
  set.seed(6103)
  st <- oracle_sets[[1]]
  ols <- pop_ols(st$b_s, st$tau, st$sM, st$rho)
  for (lvl in c(0.5, 0.6)) {
    roots <- .pps_m1_roots(lvl, st$a, ols$b, st$sM, ols$s, st$Delta)
    expect_gt(nrow(roots), 0L)
    for (rho in roots$rho) {
      tau_r <- ols$s / sqrt(1 - rho^2)
      b_r <- ols$b - rho * tau_r / st$sM
      expect_lt(abs(direct_m1(st$a, b_r, st$sM, tau_r, st$Delta) - lvl), TOL_I)
    }
  }
  # a wrong root (sign flipped) is far from the level
  rs <- .pps_m1_roots(0.5, st$a, ols$b, st$sM, ols$s, st$Delta)$rho
  tau_w <- ols$s / sqrt(1 - rs^2)
  b_w <- ols$b + rs * tau_w / st$sM
  expect_gt(abs(direct_m1(st$a, b_w, st$sM, tau_w, st$Delta) - 0.5), 0.01)
})

test_that("Method 2: formula equals the paired-draw simulation", {
  set.seed(6201)
  pts <- list(c(0, 0), c(-0.5, 0.75), c(0.9, -0.6), c(1, 0.5), c(-1, -1), c(0.3, 0.99))
  for (st in oracle_sets) {
    ols <- pop_ols(st$b_s, st$tau, st$sM, st$rho)
    for (pt in pts) {
      truth <- direct_m2(st$a, ols$b, st$sM, ols$s, st$Delta, pt[1], pt[2])
      got <- .pps_m2_p(pt[1], pt[2], st$a, ols$b, st$sM, ols$s, st$Delta)
      expect_lt(abs(got - truth), TOL_I)
      got_lo <- .pps_m2_p(pt[1], pt[2], st$a, ols$b, st$sM, ols$s, st$Delta, lower = TRUE)
      expect_lt(abs(got_lo - (1 - truth)), TOL_I)
    }
  }
})

test_that("Method 2 end to end: refit data with independent errors, scenarios grid", {
  set.seed(6202)
  N <- 1e6
  X <- stats::rbinom(N, 1, 0.5)
  M <- 1 * X + 1 * stats::rnorm(N)
  Y <- 0.2 * X + 0.8 * M + 0.7 * stats::rnorm(N)
  d <- data.frame(X = X, M = M, Y = Y)
  ex <- extract_mediation(
    stats::lm(M ~ X, data = d), treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M, data = d), data = d
  )
  sc <- data.frame(rho_m = c(-0.5, 0.9, 0), rho_y = c(0.75, -0.6, 0))
  r <- pmed_probability_sensitivity(ex, method = "gaussian_cross_world", scenarios = sc)
  for (i in seq_len(nrow(sc))) {
    truth <- direct_m2(1, 0.8, 1, 0.7, 1, sc$rho_m[i], sc$rho_y[i])
    expect_lt(abs(r@scenarios$p_med[i] - truth), TOL_II)
  }
})

test_that("Method 2 level curve points have the level by direct simulation", {
  set.seed(6203)
  st <- oracle_sets[[1]]
  ols <- pop_ols(st$b_s, st$tau, st$sM, st$rho)
  rm <- c(-0.5, 0.5, 0.9)
  cv <- .pps_m2_curve(0.7, rm, st$a, ols$b, st$sM, ols$s, st$Delta)
  expect_identical(cv$status, "curve")
  ok <- !is.na(cv$curve$rho_y)
  expect_gt(sum(ok), 0L)
  for (i in which(ok)) {
    truth <- direct_m2(st$a, ols$b, st$sM, ols$s, st$Delta, cv$curve$rho_m[i], cv$curve$rho_y[i])
    expect_lt(abs(truth - 0.7), TOL_I)
  }
  # Codex rev-3 false crossing: the squared equation alone returns
  # (rho_m, rho_y) = (1, 0.5) for t = Phi(-1), but the true level there is Phi(1).
  false_pt <- direct_m2(1, 1, 1, 1, 1, 1, 0.5)
  expect_gt(abs(false_pt - stats::pnorm(-1)), 0.5)
})

# ---- positive controls: wrong implementations must be rejected by the oracle ----

test_that("positive controls: the oracle rejects wrong Method 1 variants", {
  set.seed(6301)
  st <- oracle_sets[[1]]
  ols <- pop_ols(st$b_s, st$tau, st$sM, st$rho)
  truth <- direct_m1(st$a, st$b_s, st$sM, st$tau, st$Delta)
  correct <- .pps_m1_p(st$rho, st$a, ols$b, st$sM, ols$s, st$Delta)
  expect_lt(abs(correct - truth), TOL_I)
  # flipped rho sign
  flipped <- .pps_m1_p(-st$rho, st$a, ols$b, st$sM, ols$s, st$Delta)
  expect_gt(abs(flipped - truth), 0.01)
  # fixed-b, s variant: the independence reference ignores rho entirely
  fixed <- .pps_m1_p0(st$a, ols$b, st$sM, ols$s, st$Delta)
  expect_gt(abs(fixed - truth), 0.01)
  # revision-2 variant: within-world coupling. The simulator with within-world
  # correlation in the evaluation draws targets it, and it differs from the A5 value.
  coupled <- direct_m1(st$a, st$b_s, st$sM, st$tau, st$Delta, within_rho = st$rho)
  rev2 <- stats::pnorm(st$a * st$Delta * st$b_s /
                         sqrt(2 * (st$b_s^2 * st$sM^2 + st$tau^2 + 2 * st$b_s * st$rho * st$tau * st$sM)))
  expect_lt(abs(coupled - rev2), TOL_I)
  expect_gt(abs(coupled - truth), 0.01)
  # lower order not flipped
  expect_gt(abs(correct - (1 - truth)), 0.01)
})

test_that("positive controls: contrast ignored, Method 2 correlations swapped", {
  set.seed(6302)
  st <- oracle_sets[[3]]  # contrast of 2
  ols <- pop_ols(st$b_s, st$tau, st$sM, st$rho)
  truth <- direct_m1(st$a, st$b_s, st$sM, st$tau, st$Delta)
  expect_lt(abs(.pps_m1_p(st$rho, st$a, ols$b, st$sM, ols$s, st$Delta) - truth), TOL_I)
  delta_ignored <- .pps_m1_p(st$rho, st$a, ols$b, st$sM, ols$s, 1)
  expect_gt(abs(delta_ignored - truth), 0.01)
  # Method 2 with rho_m and rho_y swapped
  st1 <- oracle_sets[[1]]
  o1 <- pop_ols(st1$b_s, st1$tau, st1$sM, st1$rho)
  truth2 <- direct_m2(st1$a, o1$b, st1$sM, o1$s, st1$Delta, -0.5, 0.75)
  expect_lt(abs(.pps_m2_p(-0.5, 0.75, st1$a, o1$b, st1$sM, o1$s, st1$Delta) - truth2), TOL_I)
  swapped <- .pps_m2_p(0.75, -0.5, st1$a, o1$b, st1$sM, o1$s, st1$Delta)
  expect_gt(abs(swapped - truth2), 0.01)
})
