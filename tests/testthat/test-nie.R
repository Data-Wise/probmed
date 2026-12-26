# Natural indirect effect on the response scale (#191). Spec: tasks/SPEC-191-195-nie-and-methods-2026-12-22.md.
# The oracle below shares no code with R/nie.R.

nie_binary <- probmed:::.nie_binary
nie_risk <- probmed:::.nie_risk

# E[g(v + s Z)] by stats::integrate(): over Z for moderate slopes, over the outcome's latent variable for steep ones.
oracle_risk <- function(v, s, link) {
  g <- if (link == "logit") stats::plogis else stats::pnorm
  if (s == 0) return(g(v))
  if (s <= 30) {
    f <- function(z) g(v + s * z) * stats::dnorm(z)
    range <- 10
    cuts <- -v / s + c(-10, 0, 10) / max(s, 1)
  } else if (link == "logit") {
    f <- function(l) stats::pnorm((v - l) / s) * stats::dlogis(l)
    range <- 40
    cuts <- c(-10, 0, 10)
  } else {
    f <- function(w) stats::pnorm((v - w) / s) * stats::dnorm(w)
    range <- 10
    cuts <- 0
  }
  cuts <- sort(unique(c(-range, cuts[abs(cuts) < range], range)))
  sum(vapply(seq_along(cuts)[-1], function(i) {
    stats::integrate(f, cuts[i - 1], cuts[i], rel.tol = 1e-12, abs.tol = 1e-15, subdivisions = 2000L)$value
  }, 0))
}

# The NIE of one model, row by row, from its definition.
oracle_nie <- function(a, b, c_prime, x_ref, x_value, sigma_m, link_m, link_y, lp_m, lp_y) {
  inv <- function(link, v) switch(link, logit = stats::plogis(v), probit = stats::pnorm(v), identity = v)
  arm <- function(t, r) {
    if (link_m == "identity") {
      return(oracle_risk(lp_y[r] + c_prime * x_value + b * (lp_m[r] + a * t), abs(b) * sigma_m, link_y))
    }
    p <- inv(link_m, lp_m[r] + a * t)
    (1 - p) * inv(link_y, lp_y[r] + c_prime * x_value) + p * inv(link_y, lp_y[r] + c_prime * x_value + b)
  }
  rows <- seq_along(lp_m)
  mean(vapply(rows, function(r) arm(x_value, r) - arm(x_ref, r), 0))
}

fam <- function(link) if (link == "identity") stats::gaussian() else stats::binomial(link)
contrasts_x <- list(c(0, 1), c(1, 0), c(0, 2), c(1, 3))
lp_m <- c(-1.1, -0.2, 0.4, 1.3, 0)
lp_y <- c(0.9, -1.4, 0.3, 0.1, -0.6)

test_that("the averaged risk agrees with integrate() at every slope, link and position", {
  slopes <- c(0, 0.01, 1, 10, 10.01, 30, 300, 300 + 1e-8, 301, 1e4, 1e8)
  for (link in c("logit", "probit")) {
    for (s in slopes) {
      for (mu in c(-1, 0, 1)) {
        v <- if (s == 0) mu else mu * s
        tol <- if (link == "probit" || s == 0) 1e-12 else if (s <= 300) 1e-8 else 2e-10
        expect_lt(abs(nie_risk(v, s, link) - oracle_risk(v, s, link)), tol, label = paste(link, s, mu))
      }
    }
  }
})

test_that("the trapezoid rule uses the stated number of panels", {
  expect_identical(vapply(c(0.01, 10, 10.01, 30, 300), probmed:::.nie_panels, 0), c(170, 170, 171, 510, 5100))
})

test_that("wrong versions of the logit rule are outside the tolerance", {
  s <- 300 + 1e-8
  for (mu in c(-1, 1)) {
    truth <- oracle_risk(mu * s, s, "logit")
    term <- pi^2 / (6 * s^2) * mu * stats::dnorm(mu)
    for (wrong in list(0, -term, 0.9 * term)) {
      expect_gt(abs(stats::pnorm(mu) - wrong - truth), 2e-10 * 100)
    }
  }
  z <- seq(-5, 5, length.out = 171)
  w <- stats::dnorm(z) * (z[2] - z[1]) * c(0.5, rep(1, 169), 0.5)
  expect_gt(abs(sum(stats::plogis(1 + z) * w) - oracle_risk(1, 1, "logit")), 1e-8 * 10)
})

test_that("all four family pairs agree with the oracle, with covariates in both models", {
  for (link_m in c("identity", "logit", "probit")) {
    for (link_y in c("identity", "logit", "probit")) {
      if (link_m == "identity" && link_y == "identity") next
      for (x in contrasts_x) {
        for (b in c(-1.2, 0.8)) {
          got <- nie_binary(0.7, b, 0.5, x[1], x[2], sigma_m = 1.3, family_y = fam(link_y), family_m = fam(link_m),
                            i_y = 99, i_m = 99, lp_m0 = lp_m, lp_y0 = lp_y)
          want <- oracle_nie(0.7, b, 0.5, x[1], x[2], 1.3, link_m, link_y, lp_m, lp_y)
          tol <- if (link_m == "identity" && link_y == "logit") 1e-8 else 1e-12
          expect_lt(abs(got - want), tol, label = paste(link_m, link_y, x[1], x[2], b))
          expect_null(names(got))
        }
      }
    }
  }
})

test_that("without covariates the intercepts are used, once", {
  for (link_m in c("identity", "logit")) {
    got <- nie_binary(0.7, 0.8, 0.5, 0, 1, 1.3, stats::binomial(), fam(link_m), i_y = -0.4, i_m = 0.6)
    expect_lt(abs(got - oracle_nie(0.7, 0.8, 0.5, 0, 1, 1.3, link_m, "logit", 0.6, -0.4)), 1e-8)
  }
})

test_that("steep slopes agree with the oracle for whole models", {
  for (link_y in c("logit", "probit")) {
    for (b in c(10, -30, 300, -(300 + 1e-8), 1e4, 1e8)) {
      got <- nie_binary(0.5, b, 0.5, 0, 1, 1, fam(link_y), stats::gaussian(), lp_m0 = lp_m, lp_y0 = lp_y)
      want <- oracle_nie(0.5, b, 0.5, 0, 1, 1, "identity", link_y, lp_m, lp_y)
      expect_lt(abs(got - want), if (abs(b) <= 300) 2e-8 else 4e-10, label = paste(link_y, b))
    }
  }
})

test_that("shortcuts that are not the NIE differ from it", {
  # The mean of products is not the product of means.
  nie <- nie_binary(0.7, 0.8, 0.5, 0, 1, NA, stats::binomial(), stats::binomial(), lp_m0 = lp_m, lp_y0 = lp_y)
  dm <- stats::plogis(lp_m + 0.7) - stats::plogis(lp_m)
  dy <- stats::plogis(lp_y + 0.5 + 0.8) - stats::plogis(lp_y + 0.5)
  expect_equal(nie, mean(dm * dy), tolerance = 1e-14)
  expect_gt(abs(nie - mean(dm) * mean(dy)), 1e-5)
  # The treatment is held at x, not at x*, in the outcome model.
  dy_ref <- stats::plogis(lp_y + 0.8) - stats::plogis(lp_y)
  expect_gt(abs(nie - mean(dm * dy_ref)), 1e-5)
  # Binary mediator, Gaussian outcome: neither a * b nor 2 * P_med - 1.
  nie <- nie_binary(0.7, 0.8, 0.5, 0, 1, NA, stats::gaussian(), stats::binomial(), lp_m0 = lp_m, lp_y0 = lp_y)
  p_med <- mean(vapply(lp_m, function(l) {
    p1 <- stats::plogis(l + 0.7)
    p0 <- stats::plogis(l)
    p1 * (1 - p0) * stats::pnorm(0.8 / sqrt(2)) + p0 * (1 - p1) * stats::pnorm(-0.8 / sqrt(2)) +
      0.5 * (p1 * p0 + (1 - p1) * (1 - p0))
  }, 0))
  expect_gt(abs(nie - 0.7 * 0.8), 0.1)
  expect_gt(abs(nie - (2 * p_med - 1)), 0.01)
})

test_that("no contrast gives exactly +0, and values that are not finite give NA", {
  for (link_m in c("identity", "logit")) {
    for (b in c(-1, 1)) {
      z <- nie_binary(0.7, b, 0.5, 1, 1, 1.3, if (link_m == "logit") stats::gaussian() else stats::binomial(), fam(link_m))
      expect_identical(1 / z, Inf)
    }
  }
  for (link in c("logit", "probit")) {
    expect_identical(nie_binary(1, 1e300, 0, 0, 1, 1e10, fam(link), stats::gaussian()), NA_real_)
    # Large but finite slopes do not overflow in s^2.
    expect_equal(nie_binary(1, 1e200, 0, 0, 1, 1, fam(link), stats::gaussian()), stats::pnorm(1) - 0.5, tolerance = 1e-12)
  }
})

test_that("rows are averaged in blocks without changing the value", {
  set.seed(1)
  l_m <- stats::rnorm(2500)
  l_y <- stats::rnorm(2500)
  f <- function(rows) nie_binary(0.4, 40, 0.2, 0, 1, 1, stats::binomial(), stats::gaussian(), lp_m0 = l_m[rows], lp_y0 = l_y[rows])
  expect_gt(2500 * (probmed:::.nie_panels(40) + 1), 1e6)
  parts <- split(seq_len(2500), rep(1:5, each = 500))
  expect_equal(f(1:2500), mean(vapply(parts, f, 0)), tolerance = 1e-13)
})

test_that("another family or link stops", {
  expect_error(nie_binary(1, 1, 0, 0, 1, 1, stats::binomial("cloglog"), stats::gaussian()), "cloglog")
  expect_error(nie_binary(1, 1, 0, 0, 1, 1, stats::gaussian(), stats::binomial("cauchit")), "cauchit")
  expect_error(nie_binary(1, 1, 0, 0, 1, 1, stats::poisson(), stats::gaussian()), "poisson")
})

test_that("each row gets its own risk, in order", {
  v <- c(-2, 0.3, 1.7)
  for (link in c("logit", "probit")) {
    expect_equal(nie_risk(v, 2, link), vapply(v, nie_risk, 0, s = 2, link = link), tolerance = 1e-14)
  }
})

# --- Properties and printing ---------------------------------------------------------------------

nie_data <- function(n = 80, seed = 191) {
  set.seed(seed)
  d <- data.frame(X = rep(0:1, n / 2), C = stats::rnorm(n))
  d$M <- 0.6 * d$X + 0.3 * d$C + stats::rnorm(n)
  d$M2 <- 0.4 * d$X + stats::rnorm(n)
  d$Y <- 0.5 * d$M + 0.3 * d$M2 + 0.2 * d$X + stats::rnorm(n)
  d$Mb <- stats::rbinom(n, 1, stats::plogis(0.9 * d$X + 0.4 * d$C - 0.3))
  d$Yb <- stats::rbinom(n, 1, stats::plogis(0.7 * d$M + 0.3 * d$X + 0.5 * d$C))
  d$Ybb <- stats::rbinom(n, 1, stats::plogis(0.9 * d$Mb + 0.3 * d$X + 0.5 * d$C - 0.5))
  d
}
nie_extract <- function(m = "M", y = "Y", d = nie_data()) {
  binary <- vapply(d[c(m, y)], function(v) all(v %in% 0:1), NA)
  fit <- function(f, v) {
    if (any(binary)) stats::glm(f, if (binary[[v]]) stats::binomial() else stats::gaussian(), d) else stats::lm(f, d)
  }
  medfit::extract_mediation(fit(stats::reformulate(c("X", "C"), m), m),
                            model_y = fit(stats::reformulate(c("X", m, "C"), y), y),
                            treatment = "X", mediator = m, data = d)
}
nie_result <- function(extract = nie_extract(), ..., x_value = 1, diagnostics = list(), method = "parametric_bootstrap") {
  PmedResult(estimate = 0.6, ci_lower = 0.5, ci_upper = 0.7, ci_level = 0.95, method = method,
             ie_estimate = 0.43, ie_ci_lower = 0.1, ie_ci_upper = 0.79, x_ref = 0, x_value = x_value,
             source_extract = extract, converged = TRUE, diagnostics = diagnostics, ...)
}
nie_ok <- list(status = "ok", reason = NA_character_)
shown <- function(x) trimws(utils::capture.output(print(x)), "right")
has <- function(out, text) any(grepl(text, out, fixed = TRUE))

test_that("the NIE properties come last, with defaults, and are validated", {
  expect_identical(utils::tail(names(PmedResult@properties), 5),
                   c("call", "nie_estimate", "nie_ci_lower", "nie_ci_upper", "nie_boot_estimates"))
  r <- nie_result()
  expect_identical(list(r@nie_estimate, r@nie_ci_lower, r@nie_ci_upper, r@nie_boot_estimates),
                   list(NA_real_, NA_real_, NA_real_, numeric(0)))
  expect_error(nie_result(nie_ci_lower = 0.3, nie_ci_upper = 0.2), "nie_ci_lower must be <= nie_ci_upper", fixed = TRUE)
  expect_no_error(nie_result(nie_ci_lower = 0.3, nie_ci_upper = NA_real_))
})

test_that("results saved by older versions still print, summarize and validate", {
  note <- "Note: with several mediators these limits can be too narrow in small samples with strongly correlated mediators (GitHub #248)."
  for (version in c("0.7.1", "0.7.6")) {
    old <- readRDS(test_path("fixtures", paste0("results-probmed-", version, ".rds")))
    for (case in names(old$results)) {
      r <- old$results[[case]]
      expect_false(S7::prop_exists(r, "nie_estimate"))
      expect_identical(probmed:::.nie(r, "nie_estimate"), NA_real_)
      expect_identical(probmed:::.nie(r, "nie_boot_estimates"), numeric(0))
      expect_no_error(S7::validate(r))
      for (f in c("print", "summary")) {
        out <- utils::capture.output(get(f)(r))
        want <- old[[f]][[case]]
        if (case == "parallel_mbco") want <- append(want, note, grep("^Interval status", want))
        expect_identical(out, want, label = paste(version, case, f))
      }
    }
  }
})

test_that("print() shows the NIE and its unit after P_med, then the product", {
  r <- nie_result(nie_extract(y = "Yb"), nie_estimate = 0.0835, nie_ci_lower = 0.021, nie_ci_upper = 0.151,
                  diagnostics = list(nie = nie_ok))
  out <- shown(r)
  from <- grep("^Natural Indirect Effect", out)
  expect_identical(out[from + 0:7], c(
    "Natural Indirect Effect (risk difference):", "Estimate: 0.0835", "95% CI: [ 0.021 ,  0.151 ]", "",
    "Product of Coefficients (fitted scales):", "Estimate: 0.43", "95% CI: [ 0.1 ,  0.79 ]", ""
  ))
  expect_gt(from, grep("^P_med:", out))
  expect_true(has(shown(nie_result(nie_extract("Mb"), nie_estimate = 0.1, diagnostics = list(nie = nie_ok))),
                  "Natural Indirect Effect (outcome scale):"))
})

test_that("the product is hidden only where it repeats the NIE by construction", {
  product <- function(...) has(shown(nie_result(..., nie_ci_lower = 0.1, nie_ci_upper = 0.79)), "Product of Coefficients")
  ok <- list(nie = nie_ok)
  expect_false(product(nie_estimate = 0.43, diagnostics = ok))
  expect_true(product(nie_estimate = 0.86, x_value = 2, diagnostics = ok))
  expect_true(product(nie_extract("Mb"), nie_estimate = 0.43, diagnostics = ok))
  expect_true(product(nie_extract(y = "Yb"), nie_estimate = 0.43, diagnostics = ok))
  expect_true(product(nie_estimate = NA_real_, diagnostics = list(nie = list(status = "nonfinite", reason = "x"))))
})

test_that("print() gives the reason for a missing NIE or interval", {
  r <- nie_result(nie_estimate = 0.43, diagnostics = list(nie = list(status = "bootstrap_incomplete", reason = "why")))
  expect_true("95% CI: not reported (why)" %in% shown(r))
  r <- nie_result(nie_estimate = NA_real_, diagnostics = list(nie = list(status = "nonfinite", reason = "why")))
  out <- shown(r)
  expect_identical(out[grep("^Natural", out) + 1:2], c("Estimate: NA", "95% CI: not reported (why)"))
  # The plug-in has no level and, normally, no interval line.
  plug <- function(estimate, nie) {
    out <- shown(PmedResult(estimate = 0.6, ci_lower = NA_real_, ci_upper = NA_real_, ci_level = NA_real_, method = "plugin",
                            x_ref = 0, x_value = 1, source_extract = nie_extract(), converged = TRUE, nie_estimate = estimate,
                            diagnostics = list(nie = nie)))
    out[grep("^Natural", out) + 1:2]
  }
  expect_identical(plug(0.43, list(status = "none", reason = NA_character_)), c("Estimate: 0.43", ""))
  expect_identical(plug(NA_real_, list(status = "nonfinite", reason = "why")), c("Estimate: NA", "Not reported: why"))
})
