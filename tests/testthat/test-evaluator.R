# Exact P_med by default (#190). Spec: tasks/SPEC-190-exact-pmed-2026-12-26.md.

ev_boot <- c("parametric_bootstrap", "nonparametric_bootstrap", "model_bootstrap")

ev_data <- function(n = 80, seed = 190) {
  set.seed(seed)
  d <- data.frame(X = rep(0:1, n / 2), C = stats::rnorm(n))
  d$M <- 0.6 * d$X + 0.3 * d$C + stats::rnorm(n)
  d$Mb <- stats::rbinom(n, 1, stats::plogis(0.9 * d$X + 0.4 * d$C - 0.3))
  d$Y <- 0.5 * d$M + 0.2 * d$X + 0.3 * d$C + stats::rnorm(n)
  d$Yb <- stats::rbinom(n, 1, stats::plogis(0.7 * d$M + 0.3 * d$X + 0.4 * d$C))
  d
}
# medfit takes two lm() or two glm() fits.
ev_extract <- function(m = "M", y = "Y", d = ev_data(), link = "logit", xm = FALSE) {
  binary <- vapply(d[c(m, y)], function(v) all(v %in% 0:1), NA)
  fit <- function(terms, v) {
    f <- stats::reformulate(terms, v)
    if (!any(binary)) return(stats::lm(f, d))
    stats::glm(f, if (binary[[v]]) stats::binomial(link) else stats::gaussian(), d)
  }
  medfit::extract_mediation(fit(c("X", "C"), m), model_y = fit(c("X", m, if (xm) paste0("X:", m), "C"), y),
                            treatment = "X", mediator = m, data = d)
}

# --- Arithmetic that comes first (section 6) -----------------------------------------------------------------------

test_that("integer coefficients and treatment levels do not overflow", {
  big <- 1500000000L
  core <- probmed:::.pmed_core_simple
  same <- function(f, ...) {
    int <- expect_no_warning(f(...))
    expect_identical(int, do.call(f, lapply(list(...), function(v) if (is.integer(v)) as.double(v) else v)))
    expect_true(all(is.finite(int)))
  }
  seeded <- function(...) {
    set.seed(1)
    core(..., n_sim = 200)
  }
  same(seeded, a = 2L, b = 1, c_prime = 0, x_ref = 0L, x_value = big)
  same(seeded, a = 2L, b = 1, c_prime = 0, x_ref = big, x_value = 0L)
  same(seeded, a = 1, b = 1, c_prime = 2L, x_ref = 0L, x_value = big)
  same(probmed:::.b_eff, slope = 1L, inter = 2L, h = big)
  nie <- function(...) probmed:::.nie_binary(..., sigma_m = 1, family_y = stats::binomial(), family_m = stats::gaussian())
  same(nie, a = 2L, b = 1e-10, c_prime = 0, x_ref = 0L, x_value = big)
  same(nie, a = 2L, b = 1e-10, c_prime = 0, x_ref = big, x_value = 0L)
  same(nie, a = 1e-9, b = 1, c_prime = 2L, x_ref = 0L, x_value = big)
})

test_that("the product of two integer paths does not overflow", {
  ex <- ev_extract()
  ex@a_path <- 100000L
  ex@b_path <- 100000L
  expect_identical(expect_no_warning(probmed:::.nie_fit(ex, 0, 1)), 1e10)
  expect_identical(expect_no_warning(probmed:::.pmed_plugin(ex, 0, 1, n_sim = 10, seed = 1)@ie_estimate), 1e10)
  par <- extract_parallel(generate_parallel_data(n = 100, seed = 8))
  par@a_paths[] <- 100000L
  storage.mode(par@a_paths) <- "integer"
  par@b_paths[] <- 100000L
  storage.mode(par@b_paths) <- "integer"
  expect_identical(expect_no_warning(probmed:::.nie_fit(par, 0, 1)), length(par@a_paths) * 1e10)
})

test_that("an n_sim whose pairs cannot be counted stops before the seed", {
  ex <- ev_extract()
  set.seed(3)
  before <- .Random.seed
  for (n in list(30000000L, 3e7, 21474837)) {
    expect_error(pmed(ex, method = "model_bootstrap", n_boot = 2L, n_sim = n, seed = 1), "at most 21474836", fixed = TRUE)
  }
  expect_identical(.Random.seed, before)
  # 21474836 passes the check; it is not run.
  expect_null(probmed:::.pair_count_stop(21474836, "model_bootstrap"))
  expect_null(probmed:::.pair_count_stop(3e7, "plugin"))
})

test_that("a family whose inverse link is not the one of its name stops before the seed", {
  changed <- stats::binomial()
  changed$linkinv <- function(eta) stats::pnorm(eta)
  none <- stats::binomial()
  none$linkinv <- NULL
  y <- ev_extract("M", "Yb")
  m <- ev_extract("Mb", "Y")
  set.seed(3)
  before <- .Random.seed
  for (family in list(changed, none)) {
    y@family_y <- family
    m@family_m <- family
    for (method in c("plugin", ev_boot)) {
      expect_error(pmed(y, method = method, n_boot = 2L, seed = 1), "outcome.*inverse link")
      expect_error(pmed(m, method = method, n_boot = 2L, seed = 1), "mediator.*inverse link")
    }
  }
  expect_identical(.Random.seed, before)
  for (family in list(NULL, stats::gaussian(), list(family = "gaussian", link = "identity"), stats::binomial(),
                      stats::binomial("probit"), stats::binomial(stats::make.link("probit")))) {
    expect_true(probmed:::.standard_inverse_link(family))
  }
})

# --- Formulas (section 3) ------------------------------------------------------------------------------------------
# Oracles: numerical integration and enumeration from raw coefficients, no package code.

# Gaussian: average over the difference of the two mediator errors.
or_gauss <- function(a, theta, sm, sy, D) {
  stats::integrate(function(u) stats::pnorm((a * theta * D + theta * u) / (sqrt(2) * sy)) * stats::dnorm(u, sd = sqrt(2) * sm),
                   -12 * sm, 12 * sm, rel.tol = 1e-12, subdivisions = 1000L)$value
}
# Binary mediator, Gaussian outcome: the four mediator states of each row.
or_states <- function(q1, q0, b, sy) {
  p <- function(k) stats::pnorm(b * k / (sqrt(2) * sy))
  mean(q1 * (1 - q0) * p(1) + q0 * (1 - q1) * p(-1) + (q1 * q0 + (1 - q1) * (1 - q0)) * p(0))
}
# P(v + s Z > L), with L logistic or normal: the risk averaged over the mediator error, also for steep slopes.
or_risk <- function(v, s, link) {
  if (s == 0) return(if (link == "logit") stats::plogis(v) else stats::pnorm(v))
  dens <- if (link == "logit") stats::dlogis else stats::dnorm
  f <- function(l) stats::pnorm((v - l) / s) * dens(l)
  sum(vapply(list(c(-40, -5), c(-5, 0), c(0, 5), c(5, 40)), function(r) {
    stats::integrate(f, r[1], r[2], rel.tol = 1e-12, subdivisions = 2000L)$value
  }, 0))
}
inv <- function(link) if (link == "logit") stats::plogis else stats::pnorm

ev_exact <- function(...) probmed:::.pmed_exact(...)
bin <- function(link = "logit") stats::binomial(link)

test_that("Gaussian models: the formula equals numerical integration", {
  for (sd in list(c(0.6, 1.7), c(1.7, 0.6))) {
    for (theta in c(0.4, -0.7, 0.01)) {
      for (D in c(1, 2, -1)) {
        p <- ev_exact(0.5, theta, 9, 3, 3 + D, sigma_y = sd[2], sigma_m = sd[1], i_y = 4, i_m = 5)
        expect_equal(p[["pmed"]], or_gauss(0.5, theta, sd[1], sd[2], D), tolerance = 1e-9)
        expect_identical(p[["nie"]], NA_real_)
      }
    }
  }
})

test_that("Gaussian models: zero slopes, zero SDs and huge values", {
  g <- function(a, theta, sm, sy, D = 1) ev_exact(a, theta, 0, 0, D, sigma_y = sy, sigma_m = sm)[["pmed"]]
  for (z in list(c(0, 1, 1), c(1, 0, 1), c(1, 1, 0))) {
    expect_identical(g(z[1], z[2], 1, 1, z[3]), 0.5)
    expect_identical(g(z[1], z[2], 0, 0, z[3]), 0.5)
  }
  expect_identical(c(g(1, 2, 0, 0), g(-1, 2, 0, 0), g(1, -2, 0, 0), g(1, 2, 0, 0, -1)), c(1, 0, 0, 0))
  expect_equal(g(1, 1e160, 1, 1), stats::pnorm(1 / sqrt(2)), tolerance = 1e-14)
  expect_equal(g(1, 1e-160, 1, 1e-160), stats::pnorm(1 / sqrt(4)), tolerance = 1e-14)
  expect_equal(g(1e160, 1, 1e160, 1), stats::pnorm(1 / sqrt(2)), tolerance = 1e-14)
  expect_identical(g(1e200, 1e200, 1e200, 1), NA_real_)
  for (missing in list(NA_real_, NULL)) expect_identical(ev_exact(1, 1, 0, 0, 1, sigma_y = missing, sigma_m = 1)[["pmed"]], NA_real_)
})

test_that("a binary mediator with a Gaussian outcome equals the four states", {
  m <- c(-1, 0.3, 2)
  for (link in c("logit", "probit")) {
    for (b in c(1, -0.4, 0)) {
      for (x in list(c(0, 1), c(1, 0), c(-1, 2))) {
        p <- ev_exact(0.8, b, 5, x[1], x[2], sigma_y = 1.3, sigma_m = NA, family_m = bin(link), lp_m0 = m, lp_y0 = c(1, 2, 3))
        q <- function(t) inv(link)(m + 0.8 * t)
        expect_equal(p[["pmed"]], or_states(q(x[2]), q(x[1]), b, 1.3), tolerance = 1e-14)
        expect_equal(p[["nie"]], b * mean(q(x[2]) - q(x[1])), tolerance = 1e-14)
      }
    }
  }
  # q1 = 0.8 and q0 = 0.2.
  one <- function(b, sy) {
    ev_exact(2 * stats::qlogis(0.8), b, 0, 0, 1, sigma_y = sy, sigma_m = NA, family_m = bin(), i_m = stats::qlogis(0.2))[["pmed"]]
  }
  expect_equal(one(1, 1), 0.6561499633, tolerance = 1e-10)
  expect_equal(c(one(1, 0), one(-1, 0), one(0, 0)), c(0.8, 0.2, 0.5), tolerance = 1e-14)
})

test_that("a binary outcome equals row-level risks, also for steep slopes", {
  m <- c(-1, 0.3, 2)
  y <- c(0.5, -1.2, 0.1)
  for (link in c("logit", "probit")) {
    for (b in c(0.7, -2, 0, 299, 301)) {
      s <- abs(b) * 1.1
      p <- ev_exact(0.8, b, 0.4, 0, 1, sigma_y = NA, sigma_m = 1.1, family_y = bin(link), lp_m0 = m, lp_y0 = y)
      r <- function(t) mapply(function(mm, yy) or_risk(yy + 0.4 + b * (mm + 0.8 * t), s, link), m, y)
      expect_equal(p[["pmed"]], (1 + mean(r(1) - r(0))) / 2, tolerance = 1e-8)
      expect_identical(p[["pmed"]], (1 + p[["nie"]]) / 2)
      bb <- ev_exact(0.8, b, 0.4, 0, 1, sigma_y = NA, sigma_m = NA, family_y = bin(link), family_m = bin(link), lp_m0 = m, lp_y0 = y)
      f <- inv(link)
      expect_equal(bb[["pmed"]], (1 + mean((f(m + 0.8) - f(m)) * (f(y + 0.4 + b) - f(y + 0.4)))) / 2, tolerance = 1e-14)
    }
  }
})

test_that("rows are multiplied before they are averaged", {
  # Mediator differences .8 and .2 with risk differences .1 and .7.
  lp <- function(p) stats::qlogis(p)
  # One common a and b, so the differences are made with the row intercepts.
  a <- 2 * lp(0.9)
  b <- 2 * lp(0.85)
  m <- c(lp(0.1), stats::uniroot(function(v) stats::plogis(v + a) - stats::plogis(v) - 0.2, c(0, 20), tol = 1e-12)$root)
  y <- c(stats::uniroot(function(v) stats::plogis(v + b) - stats::plogis(v) - 0.1, c(0, 20), tol = 1e-12)$root, lp(0.15))
  p <- ev_exact(a, b, 0, 0, 1, sigma_y = NA, sigma_m = NA, family_y = bin(), family_m = bin(), lp_m0 = m, lp_y0 = y)
  expect_equal(p[["pmed"]], 0.555, tolerance = 1e-10)
})

test_that("P_med is above one half exactly when the NIE is positive", {
  set.seed(4)
  for (i in 1:60) {
    v <- stats::rnorm(3) * sample(c(1, 0.01), 1)
    lp <- list(stats::rnorm(4), stats::rnorm(4))
    for (fy in list(NULL, bin())) {
      for (fm in list(NULL, bin())) {
        p <- ev_exact(v[1], v[2], v[3], 0, 1, sigma_y = 0.8, sigma_m = 1.2, family_y = fy, family_m = fm, lp_m0 = lp[[1]], lp_y0 = lp[[2]])
        expect_identical(sign(p[["pmed"]] - 0.5), sign(v[1] * v[2]))
      }
    }
  }
})

test_that("the formulas agree with simulation for every family pair", {
  skip_on_cran()
  n <- 4e6
  for (fy in list(NULL, bin("probit"))) {
    for (fm in list(NULL, bin())) {
      args <- list(a = 0.9, b = -0.8, c_prime = 0.5, x_ref = 1, x_value = -0.5, sigma_y = 0.6, sigma_m = 1.7,
                   family_y = fy, family_m = fm, lp_m0 = c(-1, 0.4, 1.5), lp_y0 = c(0.3, 1, -0.9))
      set.seed(12)
      simulated <- do.call(probmed:::.pmed_core_simple, c(args, n_sim = n))
      expect_lt(abs(simulated - do.call(ev_exact, args)[["pmed"]]), 4 * sqrt(0.25 / n))
    }
  }
})

test_that("a value just outside [0, 1] is set to the bound, and a larger departure is not a value", {
  f <- probmed:::.pmed_in_range
  expect_identical(vapply(c(-1e-9, 1 + 1e-9, 0.3, -1e-6, 1 + 1e-6, NaN, Inf), f, 0), c(0, 1, 0.3, NA, NA, NA, NA))
})
