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
    expect_error(pmed(ex, method = "model_bootstrap", n_boot = 2L, n_sim = n, evaluator = "simulate", seed = 1), "at most 21474836", fixed = TRUE)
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

test_that("an X:M model with levels -2 and 1 gives the known slopes and effects", {
  # a = .5, b = .4, d = .3: slopes .7 and -.2, NIEs 1.05 and -.30. The data are built to have exactly this fit.
  set.seed(9)
  n <- 60
  X <- rep(c(-2, 0, 1), n / 3)
  em <- stats::resid(stats::lm(stats::rnorm(n) ~ X))
  M <- 0.5 * X + em
  Y <- 0.4 * M + 0.3 * X * M + stats::resid(stats::lm(stats::rnorm(n) ~ X * M))
  d <- data.frame(X, M, Y)
  sm <- stats::sigma(stats::lm(M ~ X, d))
  sy <- stats::sigma(stats::lm(Y ~ X * M, d))
  want <- list(x_value = c(0.7, 1.05), x_ref = c(-0.2, -0.30))
  for (held in names(want)) {
    r <- pmed(Y ~ X * M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M", x_ref = -2, x_value = 1,
              method = "plugin", outcome_treatment = held)
    expect_equal(r@nie_estimate, want[[held]][2], tolerance = 1e-12)
    expect_equal(r@estimate, or_gauss(0.5, want[[held]][1], sm, sy, 3), tolerance = 1e-9)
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
    # s = 300 separates two ways to integrate.
    for (b in c(0.7, -2, 0, 299 / 1.1, 301 / 1.1)) {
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

# --- Whole calls (sections 2 and 4) --------------------------------------------------------------------------------

# P_med of two fitted equations over the rows of `d`, from the oracles above. Coefficients are named by column.
or_pmed <- function(cm, cy, sm, sy, d, x, h = x[2]) {
  med <- intersect(c("M", "Mb"), names(cy))
  xm <- paste0("X:", med)
  theta <- cy[[med]] + if (xm %in% names(cy)) cy[[xm]] * h else 0
  m <- cm[["(Intercept)"]] + cm[["C"]] * d$C
  y <- cy[["(Intercept)"]] + cy[["C"]] * d$C + cy[["X"]] * x[2]
  a <- cm[["X"]]
  if (!is.na(sm) && !is.na(sy)) return(or_gauss(a, theta, sm, sy, x[2] - x[1]))
  q <- function(t) stats::plogis(m + a * t)
  if (!is.na(sy)) return(or_states(q(x[2]), q(x[1]), theta, sy))
  risk <- if (is.na(sm)) {
    function(t) mean(q(t) * stats::plogis(y + theta) + (1 - q(t)) * stats::plogis(y))
  } else {
    function(t) mean(mapply(or_risk, y + theta * (m + a * t), abs(theta) * sm, "logit"))
  }
  (1 + risk(x[2]) - risk(x[1])) / 2
}
split_names <- function(v, side) stats::setNames(v[startsWith(names(v), side)], sub(side, "", grep(paste0("^", side), names(v), value = TRUE)))
ev_cases <- list(list(m = "M", y = "Y"), list(m = "M", y = "Y", xm = TRUE), list(m = "Mb", y = "Y"), list(m = "M", y = "Yb"), list(m = "Mb", y = "Yb"))
ev_sd <- function(fit) if (stats::family(fit)$family == "gaussian") stats::sigma(fit) else NA_real_
ev_models <- function(case, d) {
  fam <- function(v) if (all(d[[v]] %in% 0:1)) stats::binomial() else stats::gaussian()
  list(m = stats::glm(stats::reformulate(c("X", "C"), case$m), fam(case$m), d),
       y = stats::glm(stats::reformulate(c("X", case$m, if (isTRUE(case$xm)) paste0("X:", case$m), "C"), case$y), fam(case$y), d))
}
or_fit <- function(f, d, x, ...) or_pmed(stats::coef(f$m), stats::coef(f$y), ev_sd(f$m), ev_sd(f$y), d, x, ...)
# The nonparametric and the model bootstrap's data, rebuilt with the same random numbers.
or_refits <- function(method, case, d, n_boot, seed, x, ...) {
  f <- ev_models(case, d)
  n <- nrow(d)
  set.seed(seed)
  vapply(seq_len(n_boot), function(i) {
    if (method == "nonparametric_bootstrap") {
      new <- d[sample(1:n, n, replace = TRUE), ]
    } else {
      new <- d
      draw <- function(fit, eta) {
        if (stats::family(fit)$family == "gaussian") eta + stats::rnorm(n, 0, stats::sigma(fit)) else stats::rbinom(n, 1, stats::plogis(eta))
      }
      new[[case$m]] <- draw(f$m, stats::predict(f$m))
      new[[case$y]] <- draw(f$y, stats::predict(f$y, new))
    }
    # The fits come from the new rows; P_med is averaged over the original rows.
    or_fit(ev_models(case, new), d, x, ...)
  }, 0)
}
ev_run <- function(case, d, method, x = c(0, 1), ..., n_boot = 4L, seed = 5) {
  ex <- do.call(ev_extract, c(case, list(d = d)))
  pmed(ex, method = method, x_ref = x[1], x_value = x[2], n_boot = n_boot, seed = seed, ...)
}

test_that("the plug-in is the exact value at the fit, for every model", {
  skip_if_not_installed("lpSolve")
  d <- ev_data()
  for (case in ev_cases) {
    for (x in list(c(0, 1), c(2, -1))) {
      r <- ev_run(case, d, "plugin", x)
      expect_equal(r@estimate, or_fit(ev_models(case, d), d, x), tolerance = 1e-8)
    }
  }
  held <- ev_run(ev_cases[[2]], d, "plugin", c(2, -1), outcome_treatment = "x_ref")
  expect_equal(held@estimate, or_fit(ev_models(ev_cases[[2]], d), d, c(2, -1), h = 2), tolerance = 1e-8)
})

test_that("each parametric draw is the exact value at its own coefficients", {
  skip_if_not_installed("lpSolve")
  d <- ev_data()
  x <- c(1, -1)
  for (case in ev_cases) {
    r <- ev_run(case, d, "parametric_bootstrap", x)
    ex <- r@source_extract
    set.seed(5)
    v <- ex@vcov
    if (!is.null(rownames(v))) v <- v[names(ex@estimates), names(ex@estimates)]
    draws <- .draw_coefs(4, ex@estimates, v)
    # The residual SDs of the Gaussian equations follow, the mediator's first (0.13.0).
    sds <- lapply(ev_models(case, d), function(f) {
      s <- ev_sd(f)
      if (is.na(s)) rep(NA_real_, 4) else s * sqrt(stats::rchisq(4, stats::df.residual(f)) / stats::df.residual(f))
    })
    after <- .Random.seed
    want <- vapply(1:4, function(i) {
      or_pmed(split_names(draws[i, ], "m_"), split_names(draws[i, ], "y_"), sds$m[i], sds$y[i], d, x)
    }, 0)
    expect_equal(r@boot_estimates, unname(want), tolerance = 1e-8)
    expect_equal(r@estimate, mean(want), tolerance = 1e-8)
    expect_equal(unname(c(r@ci_lower, r@ci_upper)), stats::quantile(want, c(0.025, 0.975), names = FALSE), tolerance = 1e-8)
    ev_run(case, d, "parametric_bootstrap", x)
    expect_identical(.Random.seed, after)
  }
})

test_that("each refit draw is the exact value at its own coefficients and residual SDs, over the original rows", {
  skip_if_not_installed("lpSolve")
  # Few rows, so that the SD of a refit differs from the SD of the fit, and the ML SD from the corrected one.
  d <- ev_data(40)
  x <- c(1, -1)
  for (method in ev_boot[2:3]) {
    for (case in ev_cases) {
      r <- ev_run(case, d, method, x)
      want <- or_refits(method, case, d, 4, 5, x)
      expect_equal(r@boot_estimates, want, tolerance = 1e-6)
      point <- if (method == "model_bootstrap") or_fit(ev_models(case, d), d, x) else mean(want)
      expect_equal(r@estimate, point, tolerance = 1e-6)
      expect_equal(unname(c(r@ci_lower, r@ci_upper)), stats::quantile(want, c(0.025, 0.975), names = FALSE), tolerance = 1e-6)
    }
  }
})

test_that("exact paths simulate no pairs, evaluate the NIE once per draw, and do not depend on n_sim", {
  skip_if_not_installed("lpSolve")
  d <- ev_data()
  no <- function(...) stop("pairs were simulated")
  for (case in ev_cases) {
    for (method in c("plugin", ev_boot)) {
      run <- function(...) {
        r <- ev_run(case, d, method, ..., evaluator = "exact")
        list(S7::props(r)[setdiff(S7::prop_names(r), c("call", "source_extract"))], .Random.seed)
      }
      with_mocked_bindings({
        one <- run(n_sim = 1)
        expect_identical(run(n_sim = 12345), one)
      }, .pmed_core_simple = no, .crn_uniforms = no, .package = "probmed")
    }
    if (case$y == "Yb") {
      calls <- 0
      real <- probmed:::.nie_binary
      for (method in ev_boot) {
        calls <- 0
        with_mocked_bindings(ev_run(case, d, method), .nie_binary = function(...) {
          calls <<- calls + 1
          real(...)
        }, .package = "probmed")
        # The model bootstrap also needs the value at the fit, for each of the two estimates.
        expect_lte(calls, 4 + if (method == "model_bootstrap") 2 else 0)
      }
    }
  }
})

test_that("a binary outcome gives P_med = (1 + NIE) / 2 in every number", {
  skip_if_not_installed("lpSolve")
  for (m in c("M", "Mb")) {
    for (method in ev_boot) {
      r <- ev_run(list(m = m, y = "Yb"), ev_data(), method, n_boot = 20L)
      expect_equal(r@boot_estimates, (1 + r@nie_boot_estimates) / 2, tolerance = 1e-15)
      expect_equal(unname(c(r@estimate, r@ci_lower, r@ci_upper)), (1 + c(r@nie_estimate, r@nie_ci_lower, r@nie_ci_upper)) / 2, tolerance = 1e-14)
    }
  }
})

test_that("simulate really simulates, and leaves the indirect effect of the parametric bootstrap alone", {
  skip_if_not_installed("lpSolve")
  d <- ev_data()
  for (case in ev_cases) {
    for (method in c("plugin", ev_boot)) {
      calls <- 0
      values <- numeric(0)
      real <- probmed:::.pmed_core_simple
      s <- with_mocked_bindings(ev_run(case, d, method, n_sim = 60, evaluator = "simulate"), .pmed_core_simple = function(...) {
        calls <<- calls + 1
        value <- real(...)
        values <<- c(values, value)
        value
      }, .package = "probmed")
      expect_identical(calls, switch(method, plugin = 1, model_bootstrap = 6, 4))
      if (method == "plugin") {
        expect_identical(s@estimate, values)
      } else if (method == "model_bootstrap") {
        # The estimate, then the fit on the shared uniforms, then the draws, re-centered with the first two.
        expect_identical(s@estimate, values[1])
        expect_equal(s@boot_estimates, values[3:6] - values[2] + values[1], tolerance = 1e-15)
      } else {
        expect_identical(s@boot_estimates, values)
      }
      expect_identical(s@diagnostics$evaluator, "simulate")
      expect_identical(s@diagnostics$n_sim, 60L)
      e <- ev_run(case, d, method)
      expect_identical(e@diagnostics$evaluator, "exact")
      expect_identical(e@diagnostics$n_sim, NA_integer_)
      expect_false(isTRUE(all.equal(s@estimate, e@estimate)))
      if (method == "parametric_bootstrap") {
        # With a Gaussian mediator and a binary outcome the NIE depends on the mediator's SD, which only the exact
        # calculation draws.
        same <- c("ie_estimate", "ie_ci_lower", "ie_ci_upper", "ie_boot_estimates")
        if (!(case$m == "M" && case$y == "Yb")) same <- c(same, "nie_estimate", "nie_ci_lower", "nie_ci_upper", "nie_boot_estimates")
        for (p in same) {
          expect_identical(S7::prop(s, p), S7::prop(e, p))
        }
      }
    }
  }
})

test_that("an unseeded exact plug-in leaves the stream alone, and equal levels give 0.5", {
  ex <- ev_extract()
  set.seed(8)
  before <- .Random.seed
  r <- pmed(ex, method = "plugin")
  expect_identical(.Random.seed, before)
  pmed(ex, method = "plugin", seed = 8)
  expect_identical(.Random.seed, before)
  for (method in c("plugin", ev_boot)) expect_identical(unname(pmed(ex, method = method, x_ref = 1, x_value = 1, n_boot = 3L, seed = 1)@estimate), 0.5)
})

test_that("all four methods take evaluator, and only its two complete strings", {
  d <- ev_data()
  par <- extract_parallel(generate_parallel_data(n = 100, seed = 8))
  xm <- medfit::extract_mediation(stats::lm(M ~ X + C, d), model_y = stats::lm(Y ~ X * M + C, d), treatment = "X", mediator = "M", data = d)
  calls <- list(
    function(...) pmed(Y ~ X + M + C, formula_m = M ~ X + C, data = d, treatment = "X", mediator = "M", method = "plugin", ...),
    function(...) pmed(ev_extract(d = d), method = "plugin", ...),
    function(...) pmed(xm, method = "plugin", ...),
    function(...) pmed(par, method = "plugin", ...)
  )
  set.seed(8)
  before <- .Random.seed
  for (f in calls) {
    r <- expect_no_message(f())
    expect_identical(r@diagnostics$evaluator, "exact")
    expect_identical(f(evaluator = "exact")@estimate, r@estimate)
    for (bad in list("e", "Exact", "auto", "closed_form", NULL, NA, NA_character_, character(0), c("exact", "simulate"), c("exact", "exact"), 1, TRUE, list("exact"))) {
      expect_error(f(evaluator = bad), "`evaluator` must be", fixed = TRUE)
    }
  }
  expect_identical(.Random.seed, before)
  for (f in calls[1:3]) expect_identical(f(evaluator = "simulate", n_sim = 20)@diagnostics$evaluator, "simulate")
})

test_that("methods that never simulate P_med refuse simulate", {
  skip_if_not_installed("nloptr")
  par <- extract_parallel(generate_parallel_data(n = 100, seed = 8))
  expect_error(pmed(ev_extract(), method = "mbco", evaluator = "simulate"), "never simulates P_med")
  expect_identical(pmed(ev_extract(), method = "mbco")@diagnostics$evaluator, "exact")
  for (method in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco")) {
    expect_error(pmed(par, method = method, evaluator = "simulate"), "never simulates P_med")
  }
})

test_that("with several mediators, a further positional argument is still ignored and evaluator needs its name", {
  par <- extract_parallel(generate_parallel_data(n = 100, seed = 8))
  # In 0.8.0 the eighth value, the place of n_sim in the other methods, had no effect.
  want <- pmed(par, 0, 1, "parametric_bootstrap", 20, 0.95, 1)
  expect_identical(pmed(par, 0, 1, "parametric_bootstrap", 20, 0.95, 1, 5000)@boot_estimates, want@boot_estimates)
  expect_error(pmed(par, method = "plugin", evaluator = "other"), "`evaluator` must be", fixed = TRUE)
})

test_that("n_sim without evaluator gives one message, and only where it used to matter", {
  skip_if_not_installed("lpSolve")
  skip_if_not_installed("nloptr")
  ex <- ev_extract()
  said <- function(...) {
    out <- character(0)
    withCallingHandlers(pmed(...), message = function(m) {
      out <<- c(out, conditionMessage(m))
      invokeRestart("muffleMessage")
    })
    out
  }
  for (method in c("plugin", ev_boot)) {
    m <- said(ex, method = method, n_boot = 3L, n_sim = 10000, seed = 1)
    expect_length(m, 1L)
    expect_match(m, "`n_sim` is not used.*evaluator = \"simulate\"")
    expect_length(said(ex, method = method, n_boot = 3L, seed = 1), 0L)
    for (e in c("exact", "simulate")) expect_length(said(ex, method = method, n_boot = 3L, n_sim = 20, evaluator = e, seed = 1), 0L)
  }
  expect_length(said(ex, method = "mbco", n_sim = 20), 0L)
  par <- extract_parallel(generate_parallel_data(n = 100, seed = 8))
  expect_length(said(par, method = "plugin", n_sim = 20), 0L)
  for (bad in list(0, 1.5, NA, "a")) expect_error(pmed(ex, method = "plugin", n_sim = bad), "`n_sim`")
  d <- ev_data()
  xm <- medfit::extract_mediation(stats::lm(M ~ X + C, d), model_y = stats::lm(Y ~ X * M + C, d), treatment = "X", mediator = "M", data = d)
  expect_length(said(Y ~ X + M + C, formula_m = M ~ X + C, data = d, treatment = "X", mediator = "M", method = "plugin", n_sim = 20), 1L)
  expect_length(said(xm, method = "plugin", n_sim = 20), 1L)
  # The pair count matters only when pairs are simulated.
  for (method in ev_boot) expect_no_warning(pmed(ex, method = method, n_boot = 2L, n_sim = 3e9, evaluator = "exact", seed = 1))
})

# --- Missing or invalid values (the table of section 4) ------------------------------------------------------------

# pmed() with the given calls of .pmed_exact() returning NA, for one part of its value or for both.
ev_failing <- function(ex, method, bad, part = c("pmed", "nie"), ...) {
  real <- probmed:::.pmed_exact
  calls <- 0L
  with_mocked_bindings(pmed(ex, method = method, ...), .pmed_exact = function(...) {
    calls <<- calls + 1L
    out <- real(...)
    if (calls %in% bad) out[part] <- NA_real_
    out
  }, .package = "probmed")
}

test_that("a P_med at the fit that is not finite stops the plug-in, the model bootstrap and the fallback", {
  ex <- ev_extract()
  why <- "cannot compute P_med from this fit"
  expect_error(ev_failing(ex, "plugin", 1L), why)
  expect_error(ev_failing(ex, "model_bootstrap", 1L, n_boot = 4L, seed = 1), why)
  # Two of 100 draws fail, so the estimate comes from call 101, the fit.
  expect_error(ev_failing(ex, "nonparametric_bootstrap", c(3L, 9L, 101L), n_boot = 100L, seed = 1), why)
  # The same in a real case: the product of the paths overflows. pmed() itself stops earlier for an edited extract.
  ex@a_path <- 1e200
  ex@b_path <- 1e200
  expect_error(probmed:::.pmed_plugin(ex, 0, 1), why)
  ex@a_path <- Inf
  ex@b_path <- 0
  expect_error(probmed:::.pmed_plugin(ex, 0, 1), why)
})

test_that("one parametric draw that is not finite stops the call", {
  expect_error(ev_failing(ev_extract(), "parametric_bootstrap", 3L, n_boot = 10L, seed = 1), "non-finite")
})

test_that("an exact nonparametric bootstrap counts its valid draws and leaves the stream after the last resample", {
  d <- ev_data()
  ex <- ev_extract(d = d)
  full <- pmed(ex, method = "nonparametric_bootstrap", n_boot = 100L, seed = 1)
  set.seed(1)
  for (i in 1:100) sample(1:80, size = 80, replace = TRUE)
  after <- .Random.seed
  for (bad in list(integer(0), 50L, c(3L, 99L))) {
    r <- ev_failing(ex, "nonparametric_bootstrap", bad, n_boot = 100L, seed = 1)
    expect_identical(.Random.seed, after)
    expect_identical(r@diagnostics$n_valid, 100L - length(bad))
    expect_identical(which(is.na(r@boot_estimates)), bad)
    expect_identical(r@boot_estimates[setdiff(1:100, bad)], full@boot_estimates[setdiff(1:100, bad)])
    expect_identical(r@diagnostics$failures[["nonfinite"]], length(bad))
    if (length(bad) < 2L) {
      expect_identical(r@estimate, mean(r@boot_estimates, na.rm = TRUE))
      expect_true(r@ci_lower < r@ci_upper)
    } else {
      expect_identical(r@estimate, pmed(ex, method = "plugin")@estimate)
      expect_identical(unname(c(r@ci_lower, r@ci_upper)), c(NA_real_, NA_real_))
      expect_false(r@converged)
    }
  }
  expect_error(ev_failing(ex, "nonparametric_bootstrap", 1:100, n_boot = 100L, seed = 1), "no valid draws")
})

test_that("a missing residual SD stops every method that needs it, and the refits have their own", {
  ex <- ev_extract()
  want <- pmed(ex, method = "nonparametric_bootstrap", n_boot = 10L, seed = 1)
  ex@sigma_y <- NULL
  set.seed(3)
  before <- .Random.seed
  for (method in c("plugin", "parametric_bootstrap", "model_bootstrap")) {
    expect_error(pmed(ex, method = method, n_boot = 10L, seed = 1), "residual")
  }
  expect_identical(.Random.seed, before)
  # Without the check that an extract agrees with its refit, which already stops here.
  boot <- function(n_boot) probmed:::.pmed_nonparametric_boot(ex, 0, 1, n_boot, 0.95, 1)
  got <- boot(10L)
  expect_identical(got@boot_estimates, want@boot_estimates)
  expect_identical(c(got@ci_lower, got@ci_upper), c(want@ci_lower, want@ci_upper))
  real <- probmed:::.pmed_exact
  calls <- 0L
  local_mocked_bindings(.pmed_exact = function(...) {
    calls <<- calls + 1L
    if (calls %in% 1:2) real(...) * NA else real(...)
  }, .package = "probmed")
  expect_error(boot(100L), "needs the residual SD of the outcome model")
})

test_that("with a Gaussian outcome, an NIE that is not finite leaves P_med alone", {
  skip_if_not_installed("lpSolve")
  ex <- ev_extract("Mb", "Y")
  for (method in ev_boot[2:3]) {
    ok <- pmed(ex, method = method, n_boot = 20L, seed = 1)
    r <- ev_failing(ex, method, 5L, "nie", n_boot = 20L, seed = 1)
    for (p in c("estimate", "ci_lower", "ci_upper", "boot_estimates")) expect_identical(S7::prop(r, p), S7::prop(ok, p))
    expect_identical(c(r@nie_ci_lower, r@nie_ci_upper), c(NA_real_, NA_real_))
    expect_identical(r@diagnostics$nie$reason, "the NIE of a draw is not finite")
  }
})

# --- Printing ------------------------------------------------------------------------------------------------------

test_that("print() and summary() say how P_med was computed", {
  skip_if_not_installed("nloptr")
  ex <- ev_extract()
  line <- function(r, f = "print") {
    out <- utils::capture.output(get(f, mode = "function")(r))
    at <- grep("^Inference:", out)
    expect_identical(grep("^P_med: (exact|simulated)", out), at + 1L)
    out[at + 1L]
  }
  par <- pmed(extract_parallel(generate_parallel_data(n = 100, seed = 8)), method = "plugin")
  for (f in c("print", "summary")) {
    for (method in c("plugin", ev_boot, "mbco")) {
      r <- pmed(ex, method = method, n_boot = 3L, seed = 1)
      expect_identical(line(r, f), "P_med: exact")
      if (method == "mbco") next
      r <- pmed(ex, method = method, n_boot = 3L, n_sim = 200000, evaluator = "simulate", seed = 1)
      expect_identical(line(r, f), paste0("P_med: simulated, n_sim = 200000", if (method == "model_bootstrap") ", 100 times as many for the estimate"))
    }
    expect_identical(line(par, f), "P_med: exact")
  }
  r@diagnostics$evaluator <- NULL
  expect_length(grep("^P_med: (exact|simulated)", utils::capture.output(print(r))), 0L)
})
