# MBCO limits for one mediator against oracles that share no code with the package: the likelihood
# ratio computed from sums of squares, minimized (P_med) or bounded (indirect effect) here.

limit_stats <- function(d) {
  fm <- stats::lm(M ~ X, d)
  fy <- stats::lm(Y ~ X + M, d)
  list(n = nrow(d), a = stats::coef(fm)[["X"]], b = stats::coef(fy)[["M"]],
       sx = sum(stats::resid(stats::lm(X ~ 1, d))^2), sm = sum(stats::resid(fm)^2), ry = sum(stats::resid(fy)^2))
}

# Smallest likelihood ratio at a given P_med (contrast 0 to 1), over b and both variances.
pmed_lr <- function(d, p) {
  s <- limit_stats(d)
  q <- stats::qnorm(p)
  sb <- sqrt(s$ry / s$sm)
  f <- function(w) {
    b <- w[1] * sb
    vm <- s$sm / s$n * exp(w[2])
    vy <- s$ry / s$n * exp(w[3])
    a <- q * sqrt(2 * (b^2 * vm + vy)) / b
    v <- s$n * (w[2] + w[3] - 2 + (1 + (a - s$a)^2 * s$sx / s$sm) * exp(-w[2]) + (1 + (w[1] - s$b / sb)^2) * exp(-w[3]))
    if (is.finite(v)) v else 1e10
  }
  v0 <- s$b / sb
  starts <- c(v0 * c(1, 1.3, 0.7, 0.3, 0.1, 0.02, -0.3), sign(v0) * c(0.5, 0.1, 0.01))
  min(vapply(starts, function(v) {
    o <- stats::nlminb(c(v, 0, 0), f, control = list(rel.tol = 1e-14, eval.max = 5000, iter.max = 2000))
    stats::nlminb(o$par, f, control = list(rel.tol = 1e-15, eval.max = 5000, iter.max = 2000))$objective
  }, numeric(1)))
}

# Largest and smallest a * b with a likelihood ratio at or below the cutoff.
ie_region <- function(d, level = 0.95) {
  s <- limit_stats(d)
  cut <- stats::qchisq(level, 1) / s$n
  f <- function(t, dir) {
    y <- sqrt(expm1(cut)) * sin(t)
    a <- s$a + y * sqrt(s$sm / s$sx)
    dir * a * s$b + abs(a) * sqrt(pmax(expm1(cut - log1p(y^2)), 0) * s$ry / s$sm)
  }
  t <- seq(-pi / 2, pi / 2, length.out = 2001)
  vapply(c(lower = -1, upper = 1), function(dir) {
    v <- f(t, dir)
    i <- which(v >= c(-Inf, v[-2001]) & v >= c(v[-1], -Inf))
    dir * max(vapply(i, function(k) {
      stats::optimize(f, t[c(max(k - 1, 1), min(k + 1, 2001))], dir = dir, maximum = TRUE, tol = 1e-12)$objective
    }, numeric(1)))
  }, numeric(1))
}

limit_fit <- function(d, ...) {
  ex <- medfit::extract_mediation(stats::lm(M ~ X, d), model_y = stats::lm(Y ~ X + M, d),
                                  treatment = "X", mediator = "M", data = d)
  pmed(ex, method = "mbco", ...)
}

cutoff <- stats::qchisq(0.95, 1)

expect_pmed_limits <- function(d, info) {
  res <- limit_fit(d)
  expect_identical(res@diagnostics$pmed$status, "ok", info = info)
  for (p in c(res@ci_lower, res@ci_upper)) expect_equal(pmed_lr(d, p), cutoff, tolerance = 1e-4, info = info)
}

expect_ie_limits <- function(d, info) {
  res <- limit_fit(d)
  want <- ie_region(d)
  expect_identical(res@diagnostics$ie$status, "ok", info = info)
  expect_true(res@diagnostics$ie$verified, info = info)
  expect_lt(max(abs(c(res@ie_ci_lower, res@ie_ci_upper) - want)) / diff(want), 1e-6, label = info)
}

# Data of the 2026-12-25 reviews. `units` multiply M and Y.
review_data <- function(i, units = c(1, 1)) {
  set.seed(31e5 + i)
  n <- c(10, 15, 20, 40, 80, 150, 300, 500)[i %% 8 + 1]
  X <- if (i %% 2) sample(rep(0:1, length.out = n)) else stats::rnorm(n)
  C <- stats::rnorm(n)
  h <- stats::runif(2, 0, 5) / sqrt(n) * sample(c(-1, 1), 2, TRUE) * (if (i %% 2) c(2, 1) else 1)
  stopifnot(i %% 3 != 0) # the others use the covariate
  M <- h[1] * X + stats::rnorm(n)
  data.frame(X, M = units[1] * M, Y = units[2] * (0.2 * X + h[2] * M + stats::rnorm(n)))
}

unit_variance_data <- function() {
  set.seed(4)
  X <- stats::rnorm(8)
  e <- stats::resid(stats::lm(stats::rnorm(8) ~ X))
  M <- 0.6 * X + e / sqrt(mean(e^2)) * sqrt(1 + 1e-9)
  data.frame(X, M, Y = 0.45 * M + stats::rnorm(8))
}

# Orthogonal design with chosen path estimates, sum(X^2) = sxx and unit mean-square residuals.
orthogonal_data <- function(a, b, sxx = 99) {
  X <- rep(c(-1, 1), 50) * sqrt(sxx / 100)
  e <- rep(c(-1, -1, 1, 1), 25)
  M <- a * X + e
  data.frame(X, M, Y = b * M + sign(X) * e)
}

# --- P_med ---

test_that("the optimizer moves from a starting value near 0", {
  o <- probmed:::.mbco_optim(1e-16, function(x) (x - 2)^2)
  expect_equal(o$par, 2, tolerance = 1e-5)
})

test_that("P_med limits are right when the mediator's residual variance is almost 1", {
  d <- unit_variance_data()
  expect_pmed_limits(d, "original units")
  other <- limit_fit(transform(d, M = 1.7 * M, Y = 2.3 * Y))
  res <- limit_fit(d)
  expect_equal(c(res@ci_lower, res@ci_upper), c(other@ci_lower, other@ci_upper), tolerance = 1e-6)
})

test_that("P_med limits do not depend on small units of the outcome", {
  expect_pmed_limits(review_data(376, c(1, 0.01)), "case 376")
  # The equal step without the unit-free floor misses this one.
  expect_pmed_limits(review_data(248, c(100, 0.01)), "case 248")
})

test_that("standardized data with a weak first path keep their P_med interval", {
  set.seed(915)
  n <- 5000
  X <- stats::rnorm(n)
  M <- 0.02 * X + stats::rnorm(n)
  Y <- 0.4 * M + 0.1 * X + stats::rnorm(n)
  expect_pmed_limits(as.data.frame(scale(data.frame(X, M, Y))), "standardized")
})

# --- Indirect effect (#248) ---

test_that("indirect-effect limits at the exact double null match the closed form", {
  res <- limit_fit(orthogonal_data(0, 0))
  want <- sqrt(100 * 100 / (99 * 100)) * expm1(cutoff / 200)
  expect_equal(c(res@ie_ci_lower, res@ie_ci_upper), c(-want, want), tolerance = 1e-8)
  expect_identical(res@diagnostics$ie$status, "ok")
})

test_that("indirect-effect limits are right for small paths", {
  expect_ie_limits(orthogonal_data(0.001, 0.001), "paths of 0.001")
  expect_ie_limits(orthogonal_data(-0.01, 0.01), "opposite signs")
  # Two solutions compete at this lower limit; the wrong one gives 0.000419.
  d <- orthogonal_data(0.2, 0.2)
  expect_ie_limits(d, "paths of 0.2")
  expect_equal(limit_fit(d)@ie_ci_lower, 0.000221257602, tolerance = 1e-6)
})

test_that("indirect-effect limits are right in the review cases that failed", {
  expect_ie_limits(review_data(280, c(1, 0.01)), "case 280")
  expect_ie_limits(review_data(406, c(0.01, 1)), "case 406")
})

test_that("indirect-effect limits follow the units and signs of the data", {
  d <- review_data(136)
  res <- limit_fit(d)
  got <- limit_fit(transform(d, X = -2 * X, M = 50 * M, Y = 0.1 * Y))
  expect_equal(c(got@ie_ci_lower, got@ie_ci_upper), rev(c(res@ie_ci_lower, res@ie_ci_upper)) * 0.1 / -2,
               tolerance = 1e-8)
})

test_that("a disagreement of the two calculations withholds the limits", {
  ex <- medfit::extract_mediation(stats::lm(M ~ X, orthogonal_data(0.3, 0.3)),
                                  model_y = stats::lm(Y ~ X + M, orthogonal_data(0.3, 0.3)),
                                  treatment = "X", mediator = "M", data = orthogonal_data(0.3, 0.3))
  prep <- probmed:::.mbco_prep(ex, 0, 1)
  expect_true(probmed:::.mbco_ie_limits(prep, cutoff)$verified)
  right <- probmed:::.ie_lr_min
  testthat::local_mocked_bindings(.ie_lr_min = function(...) 1.01 * right(...), .package = "probmed")
  out <- probmed:::.mbco_ie_limits(prep, cutoff)
  expect_identical(out$status, "failed")
  expect_match(out$reason, "disagree")
  expect_true(all(is.na(out$bounds)))
})

test_that("a perfect fit keeps the estimate and gives no interval, with one reason", {
  X <- rep(c(-1, 1), 50)
  M <- 0.25 * X + rep(c(-1, -1, 1, 1), 25)
  noise <- rep(c(-1, 1, 1, -1), 25)
  for (Y in list(0.5 * M, 0.5 * M + 1e-15 * noise)) {
    d <- data.frame(X, M, Y)
    res <- suppressWarnings(limit_fit(d))
    expect_equal(res@estimate, stats::pnorm(0.25 * 0.5 / sqrt(2 * 0.25)), tolerance = 1e-6)
    expect_true(all(is.na(c(res@ci_lower, res@ci_upper, res@ie_ci_lower, res@ie_ci_upper))))
    expect_false(res@converged)
    for (part in res@diagnostics[c("pmed", "ie")]) {
      expect_identical(part$status, "failed")
      expect_false(part$verified)
      expect_identical(unname(part$endpoint_status), c("failed", "failed"))
      expect_identical(nrow(part$components), 0L)
      expect_match(part$reason, "rounding level")
    }
    expect_output(print(res))
  }
  # Small but real noise is not a perfect fit.
  expect_identical(limit_fit(data.frame(X, M, Y = 0.5 * M + 1e-6 * noise))@diagnostics$ie$status, "ok")
})

test_that("an SEM path fixed at a value stops instead of giving limits for a free path", {
  skip_if_not_installed("lavaan")
  # Matched mediator scores: the free estimate of a is 0 too, so the refit check passes.
  set.seed(859)
  X <- rep(0:1, each = 50)
  M <- rep(round(stats::rnorm(50, 50, 9)), 2)
  d <- data.frame(X, M, Y = round(60 + 3 * X + stats::rnorm(100, 0, 12)))
  run <- function(model) {
    fit <- lavaan::sem(model, d, meanstructure = TRUE)
    suppressWarnings(pmed(medfit::extract_mediation(fit, treatment = "X", mediator = "M", outcome = "Y"),
                          method = "mbco"))
  }
  expect_error(run("M ~ 0*X\nY ~ M + X"), "fixes the path of the treatment to the mediator", fixed = TRUE)
  expect_error(run("M ~ X\nY ~ 0*M + X"), "fixes the path of the mediator to the outcome", fixed = TRUE)
  expect_true(run("M ~ X\nY ~ M + X")@diagnostics$ie$verified)
})

test_that("a small treatment contrast keeps its P_med interval", {
  # The interval is so narrow that a root located to 1e-9 misses the likelihood-ratio cutoff.
  set.seed(915)
  n <- 5000
  X <- stats::rnorm(n)
  M <- 0.02 * X + stats::rnorm(n)
  d <- as.data.frame(scale(data.frame(X, M, Y = 0.02 * M + 0.1 * X + stats::rnorm(n))))
  for (step in c(0.01, 0.25)) {
    res <- pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M", method = "mbco", x_value = step)
    expect_true(res@converged, info = paste(step))
    # P_med is close to linear in a small contrast.
    full <- pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M", method = "mbco")
    expect_equal((c(res@ci_lower, res@ci_upper) - 0.5) / step, c(full@ci_lower, full@ci_upper) - 0.5, tolerance = 1e-4)
  }
})
