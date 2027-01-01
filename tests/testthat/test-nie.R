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
  for (version in c("0.7.1", "0.7.6", "0.8.0", "0.11.1")) {
    old <- readRDS(test_path("fixtures", paste0("results-probmed-", version, ".rds")))
    expect_identical(old$version, version)
    for (case in names(old$results)) {
      r <- old$results[[case]]
      # 0.8.0 introduced the NIE, and 0.9.0 the record of the evaluator.
      has_nie <- version %in% c("0.8.0", "0.11.1")
      expect_identical(is.null(r@diagnostics$evaluator), version != "0.11.1")
      expect_identical(S7::prop_exists(r, "nie_estimate"), has_nie)
      if (!has_nie) {
        expect_identical(probmed:::.nie(r, "nie_estimate"), NA_real_)
        expect_identical(probmed:::.nie(r, "nie_boot_estimates"), numeric(0))
      }
      expect_no_error(S7::validate(r))
      for (f in c("print", "summary")) {
        # S7 1.0 keeps a placeholder that is not a function under these names in the namespace.
        out <- utils::capture.output(get(f, mode = "function")(r))
        want <- old[[f]][[case]]
        if (case == "parallel_mbco" && !has_nie) want <- append(want, note, grep("^Interval status", want))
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

# --- Gaussian models: the stored indirect effect times the contrast ---------------------------------

boot_methods <- c("parametric_bootstrap", "nonparametric_bootstrap", "model_bootstrap")
run_nie <- function(extract, method, x = c(0, 1), ..., n_boot = 30L) {
  pmed(extract, method = method, x_ref = x[1], x_value = x[2], seed = 1, n_boot = n_boot, ...)
}
# The rule written out: estimate, draws and bounds times D, bounds exchanged for D < 0.
expect_scaled <- function(r, D) {
  ci <- c(r@ie_ci_lower, r@ie_ci_upper) * D
  if (D < 0) ci <- rev(ci)
  same <- function(got, want) {
    expect_equal(got, unname(want), tolerance = 1e-14)
    expect_null(names(got))
    expect_true(all(1 / got[got %in% 0] > 0))
  }
  same(r@nie_estimate, r@ie_estimate * D)
  same(r@nie_boot_estimates, r@ie_boot_estimates * D)
  same(c(r@nie_ci_lower, r@nie_ci_upper), ci)
}

test_that("one Gaussian mediator: the NIE is the indirect effect times the contrast", {
  ex <- nie_extract()
  for (x in list(c(0, 1), c(0, 2), c(2, 1), c(1, 1))) {
    D <- x[2] - x[1]
    for (method in c("plugin", boot_methods)) {
      r <- run_nie(ex, method, x)
      expect_scaled(r, D)
      expect_identical(r@diagnostics$nie, list(status = if (method == "plugin") "none" else "ok", reason = NA_character_))
      expect_length(r@nie_boot_estimates, if (method == "plugin") 0L else 30L)
      if (method != "plugin") expect_lte(r@nie_ci_lower, r@nie_ci_upper)
    }
    expect_equal(run_nie(ex, "plugin", x)@nie_estimate, ex@a_path * ex@b_path * D, tolerance = 1e-14)
  }
})

test_that("with X:M the NIE uses the slope at the held level, and print() names it", {
  d <- xm_dgp(n = 300)
  p <- xm_fit_parts(d)
  for (x in xm_contrasts) {
    for (held in c("x_value", "x_ref")) {
      h <- xm_held(x, held)
      r <- xm_pmed(d, x, held)
      want <- p$a * (p$b + p$d * h) * (x[["x_value"]] - x[["x_ref"]])
      expect_equal(r@nie_estimate, want, tolerance = 1e-10)
      expect_true(paste0("Natural Indirect Effect (outcome scale) at h = ", h, ":") %in% shown(r))
      for (method in c(boot_methods, "mbco")) {
        expect_scaled(xm_pmed(d, x, held, method = method, n_boot = 20L, seed = 1), x[["x_value"]] - x[["x_ref"]])
      }
    }
  }
})

test_that("one-mediator MBCO: the NIE interval follows the limits of the indirect effect", {
  ex <- nie_extract()
  for (x in list(c(0, 1), c(0, 2), c(2, 1))) {
    r <- run_nie(ex, "mbco", x)
    expect_scaled(r, x[2] - x[1])
    expect_true(is.finite(r@nie_ci_lower) && r@nie_ci_lower < r@nie_ci_upper)
    expect_identical(r@nie_boot_estimates, numeric(0))
    expect_identical(r@diagnostics$nie, list(status = "ok", reason = NA_character_))
  }
  expect_error(run_nie(ex, "mbco", c(1, 1)))
  # The limits of the indirect effect fail, those of P_med do not.
  r <- with_mocked_bindings(run_nie(ex, "mbco"), .mbco_ie_limits = function(...) .ie_result(reason = "why"), .package = "probmed")
  expect_true(is.finite(r@ci_lower) && r@converged)
  expect_identical(c(r@nie_ci_lower, r@nie_ci_upper), c(NA_real_, NA_real_))
  expect_identical(r@nie_estimate, r@ie_estimate)
  expect_identical(r@diagnostics$nie, list(status = "failed", reason = "why"))
  expect_true("95% CI: not reported (why)" %in% shown(r))
  # The other way round.
  real <- probmed:::.mbco_invert_verified
  r <- with_mocked_bindings(run_nie(ex, "mbco"), .mbco_invert_verified = function(est, excess, ...) real(NA_real_, excess, ...),
                            .package = "probmed")
  expect_true(is.na(r@ci_lower) && !r@converged)
  expect_true(is.finite(r@nie_ci_lower))
  expect_identical(r@diagnostics$nie$status, "ok")
  # Limits without a recorded reason, missing or finite.
  for (limits in list(list(status = "failed", verified = FALSE, bounds = c(lower = NA_real_, upper = NA_real_)),
                      list(status = "truncated", verified = FALSE, bounds = c(lower = -1, upper = 2)))) {
    r <- with_mocked_bindings(run_nie(ex, "mbco"), .mbco_ie_limits = function(...) limits, .package = "probmed")
    expect_identical(r@diagnostics$nie, list(status = limits$status, reason = "the limits were not verified"))
    expect_identical(c(r@nie_ci_lower, r@nie_ci_upper), unname(limits$bounds))
  }
})

test_that("parallel mediators: the NIE is the total indirect effect, also for MBCO with its interval", {
  ex <- extract_parallel(generate_parallel_data(n = 120, seed = 8))
  total <- sum(ex@a_paths * ex@b_paths)
  for (x in list(c(0, 1), c(2, 0), c(1, 1))) {
    D <- x[2] - x[1]
    for (method in c("plugin", boot_methods[1:2])) {
      r <- run_nie(ex, method, x)
      expect_scaled(r, D)
      expect_identical(r@diagnostics$nie$status, if (method == "plugin") "none" else "ok")
    }
    expect_equal(run_nie(ex, "plugin", x)@nie_estimate, total * D, tolerance = 1e-14)
  }
  expect_error(run_nie(ex, "mbco", c(1, 1)))
  for (x in list(c(0, 1), c(0, 3), c(2, 0))) {
    D <- x[2] - x[1]
    r <- run_nie(ex, "mbco", x)
    expect_identical(r@diagnostics$ie$status, "ok")
    expect_equal(r@nie_estimate, total * D, tolerance = 1e-8)
    limits <- D * c(r@ie_ci_lower, r@ie_ci_upper)
    expect_true(all(is.finite(limits)))
    expect_identical(c(r@nie_ci_lower, r@nie_ci_upper), sort(limits))
    expect_identical(r@diagnostics$nie, list(status = "ok", reason = NA_character_))
    out <- shown(r)
    expect_false(has(out, "too narrow|not reported"))
    # The product repeats the NIE for a contrast of 1.
    expect_identical("Product of Coefficients (fitted scales):" %in% out, D != 1)
  }
})

test_that("with parallel MBCO either interval can be missing alone, and every method says why", {
  skip_if_not_installed("nloptr")
  ex <- extract_parallel(generate_parallel_data(n = 120, seed = 8))
  real <- .pl_limits
  why <- .pl_reasons[["search_limit"]]
  for (p_ok in c(TRUE, FALSE)) for (ie_ok in c(TRUE, FALSE)) {
    info <- paste("P_med", p_ok, "indirect effect", ie_ok)
    r <- with_mocked_bindings(run_nie(ex, "mbco"), .pl_limits = function(..., contrast = NULL) {
      ok <- if (is.null(contrast)) ie_ok else p_ok
      if (ok) real(..., contrast = contrast) else .pl_result("search_limit", cells = 3001L)
    }, .package = "probmed")
    expect_identical(r@converged, p_ok, info = info)
    expect_identical(is.finite(c(r@ci_lower, r@ci_upper, r@ie_ci_lower, r@ie_ci_upper, r@nie_ci_lower, r@nie_ci_upper)),
                     c(p_ok, p_ok, ie_ok, ie_ok, ie_ok, ie_ok), info = info)
    # The estimates do not depend on the search.
    expect_true(all(is.finite(c(r@estimate, r@ie_estimate, r@nie_estimate))), info = info)
    expect_identical(r@diagnostics$nie, list(status = if (ie_ok) "ok" else "failed", reason = if (ie_ok) NA_character_ else why))
    p_text <- paste0("P_med interval not reported: ", why)
    nie_text <- paste0("95% CI: not reported (", why, ")")
    for (f in c("print", "summary")) {
      out <- utils::capture.output(get(f, mode = "function")(r))
      expect_identical(any(startsWith(out, p_text)), !p_ok, info = info)
      expect_identical(nie_text %in% out, !ie_ok, info = info)
      expect_identical(sum(grepl("Product of Coefficients", out)), 0L, info = info)
    }
    said <- function(expr) {
      w <- testthat::capture_warnings(expr)
      expect_lte(length(w), 1L)
      c(p = any(grepl("P_med interval is not reported: ", w)), nie = any(grepl("natural indirect effect is not reported: ", w)))
    }
    expect_identical(said(stats::confint(r)), c(p = !p_ok, nie = !ie_ok), info = info)
    expect_identical(said(stats::confint(r, "p_med")), c(p = !p_ok, nie = FALSE), info = info)
    expect_identical(said(stats::confint(r, "nie")), c(p = FALSE, nie = !ie_ok), info = info)
    expect_identical(said(as.data.frame(r)), c(p = !p_ok, nie = !ie_ok), info = info)
  }
})

test_that("an incomplete bootstrap gives the plug-in NIE, no interval and a reason", {
  ex <- nie_extract()
  real <- probmed:::.mb_draw
  fail <- function(k) {
    i <- 0
    function(...) {
      i <<- i + 1
      out <- real(...)
      if (i <= k) out$reason <- "separated"
      out
    }
  }
  r <- with_mocked_bindings(run_nie(ex, "model_bootstrap", c(0, 2), n_boot = 100L), .mb_draw = fail(2), .package = "probmed")
  expect_identical(is.na(r@nie_boot_estimates), rep(c(TRUE, FALSE), c(2, 98)))
  expect_equal(r@nie_estimate, 2 * ex@a_path * ex@b_path, tolerance = 1e-12)
  expect_identical(c(r@nie_ci_lower, r@nie_ci_upper), c(NA_real_, NA_real_))
  expect_identical(r@diagnostics$nie, list(status = "bootstrap_incomplete", reason = "fewer than 99% valid draws"))
  r <- with_mocked_bindings(run_nie(ex, "model_bootstrap", c(0, 2), n_boot = 100L), .mb_draw = fail(1), .package = "probmed")
  expect_scaled(r, 2)
  expect_identical(r@diagnostics$nie$status, "ok")
})

test_that("an NIE that overflows after scaling is NA, with a reason, and the rest stays", {
  attach_nie <- probmed:::.attach_nie
  ex <- nie_extract()
  r <- run_nie(ex, "parametric_bootstrap")
  bad <- r
  bad@ie_boot_estimates[3] <- 1e300
  out <- attach_nie(bad, ex, 0, 1e10)
  expect_identical(which(is.na(out@nie_boot_estimates)), 3L)
  expect_equal(out@nie_estimate, ex@a_path * ex@b_path * 1e10, tolerance = 1e-14)
  expect_identical(c(out@nie_ci_lower, out@nie_ci_upper), c(NA_real_, NA_real_))
  expect_identical(out@diagnostics$nie, list(status = "nonfinite", reason = "the NIE of a draw is not finite"))
  expect_identical(out@boot_estimates, r@boot_estimates)
  # A parallel model has its own formula at the fit.
  two <- extract_parallel(generate_parallel_data(n = 60, seed = 8))
  bad <- run_nie(two, "parametric_bootstrap")
  bad@ie_boot_estimates[3] <- 1e300
  expect_equal(attach_nie(bad, two, 0, 1e10)@nie_estimate, sum(two@a_paths * two@b_paths) * 1e10, tolerance = 1e-14)
  # A negative effect without a contrast is 0, not -0.
  bad@ie_estimate <- bad@ie_ci_lower <- -1
  bad@ie_boot_estimates <- c(-1, NA)
  bad@boot_estimates <- c(0.5, NA)
  out <- attach_nie(bad, two, 1, 1)
  expect_identical(1 / c(out@nie_estimate, out@nie_ci_lower, out@nie_ci_upper, out@nie_boot_estimates), c(Inf, Inf, Inf, Inf, NA))
  # One limit of MBCO.
  m <- run_nie(ex, "mbco")
  m@ie_ci_upper <- 1e300
  out <- attach_nie(m, ex, 0, 1e10)
  expect_equal(out@nie_estimate, m@ie_estimate * 1e10)
  expect_identical(c(out@nie_ci_lower, out@nie_ci_upper), c(NA_real_, NA_real_))
  expect_identical(out@diagnostics$nie, list(status = "nonfinite", reason = "the NIE is not finite"))
  # The estimate of the plug-in.
  p <- run_nie(ex, "plugin")
  p@ie_estimate <- 1e300
  out <- attach_nie(p, ex, 0, 1e10)
  expect_identical(out@nie_estimate, NA_real_)
  expect_identical(out@diagnostics$nie$status, "nonfinite")
})

# --- Binary models: the same quantity for every draw, over the original rows ---------------------

binary_cases <- list(list(m = "Mb", y = "Y"), list(m = "Mb", y = "Ybb"), list(m = "M", y = "Yb"))
# The oracle's value for one pair of fitted equations, given as coefficient vectors named by column.
oracle_model <- function(cm, cy, sigma_m, case, x, d) {
  link <- function(v) if (all(d[[v]] %in% 0:1)) "logit" else "identity"
  oracle_nie(cm[["X"]], cy[[case$m]], cy[["X"]], x[1], x[2], sigma_m, link(case$m), link(case$y),
             cm[["(Intercept)"]] + cm[["C"]] * d$C, cy[["(Intercept)"]] + cy[["C"]] * d$C)
}
glm_fits <- function(case, d) {
  fam_of <- function(v) if (all(d[[v]] %in% 0:1)) stats::binomial() else stats::gaussian()
  list(m = stats::glm(stats::reformulate(c("X", "C"), case$m), fam_of(case$m), d),
       y = stats::glm(stats::reformulate(c("X", case$m, "C"), case$y), fam_of(case$y), d))
}
oracle_fits <- function(f, case, x, d) {
  oracle_model(stats::coef(f$m), stats::coef(f$y), stats::sigma(f$m), case, x, d)
}
percentiles <- function(v) stats::quantile(v, c(0.025, 0.975), names = FALSE)

test_that("binary plug-in: the NIE equals the oracle at the fit", {
  d <- nie_data(60)
  for (case in binary_cases) {
    for (x in list(c(0, 1), c(2, 1), c(1, 1))) {
      r <- run_nie(nie_extract(case$m, case$y, d), "plugin", x)
      expect_lt(abs(r@nie_estimate - oracle_fits(glm_fits(case, d), case, x, d)), 1e-8)
      expect_identical(r@nie_boot_estimates, numeric(0))
      expect_identical(r@diagnostics$nie, list(status = "none", reason = NA_character_))
    }
    expect_identical(1 / r@nie_estimate, Inf)
  }
})

test_that("parametric bootstrap: every draw equals the oracle at its own coefficients", {
  d <- nie_data(40)
  for (case in binary_cases) {
    ex <- nie_extract(case$m, case$y, d)
    r <- run_nie(ex, "parametric_bootstrap", c(0, 2), n_boot = 8L)
    set.seed(1)
    theta <- .draw_coefs(8, ex@estimates, ex@vcov)
    part <- function(i, p) {
      v <- theta[i, startsWith(colnames(theta), p)]
      stats::setNames(v, substring(names(v), nchar(p) + 1L))
    }
    # A Gaussian mediator's residual SD is drawn after the coefficients.
    df <- 40 - sum(startsWith(colnames(theta), "m_"))
    sm <- if (is.null(ex@sigma_m)) rep(NA_real_, 8) else ex@sigma_m * sqrt(stats::rchisq(8, df) / df)
    want <- vapply(1:8, function(i) oracle_model(part(i, "m_"), part(i, "y_"), sm[i], case, c(0, 2), d), 0)
    expect_lt(max(abs(r@nie_boot_estimates - want)), 1e-8)
    expect_gt(min(abs(diff(want))), 1e-6)
    expect_equal(r@nie_estimate, mean(r@nie_boot_estimates), tolerance = 1e-14)
    expect_equal(c(r@nie_ci_lower, r@nie_ci_upper), percentiles(r@nie_boot_estimates), tolerance = 1e-14)
    expect_identical(r@diagnostics$nie$status, "ok")
  }
})

test_that("nonparametric bootstrap: refitted coefficients, original rows", {
  d <- nie_data(80)
  for (case in binary_cases) {
    ex <- nie_extract(case$m, case$y, d)
    # The resampled rows are the only random numbers.
    r <- run_nie(ex, "nonparametric_bootstrap", n_boot = 5L)
    set.seed(1)
    rows <- lapply(1:5, function(i) sample(1:80, 80, replace = TRUE))
    fits <- lapply(rows, function(i) glm_fits(case, d[i, ]))
    want <- vapply(fits, oracle_fits, 0, case = case, x = c(0, 1), d = d)
    expect_lt(max(abs(r@nie_boot_estimates - want)), 2e-8)
    resampled <- vapply(1:5, function(i) oracle_fits(fits[[i]], case, c(0, 1), d[rows[[i]], ]), 0)
    if (case$y != "Y") expect_gt(max(abs(resampled - want)), 1e-5)
    expect_equal(r@nie_estimate, mean(want), tolerance = 1e-6)
    expect_equal(c(r@nie_ci_lower, r@nie_ci_upper), percentiles(want), tolerance = 1e-6)
  }
})

test_that("model bootstrap: each draw's own fit, and the estimate at the original fit", {
  d <- nie_data(80)
  gap <- numeric(0)
  for (case in binary_cases) {
    ex <- nie_extract(case$m, case$y, d)
    drawn <- list()
    real <- probmed:::.mb_draw
    r <- with_mocked_bindings(run_nie(ex, "model_bootstrap", c(1, 0), n_boot = 6L), .mb_draw = function(...) {
      drawn[[length(drawn) + 1L]] <<- real(...)
      drawn[[length(drawn)]]
    }, .package = "probmed")
    want <- vapply(drawn, function(f) oracle_model(f$coef_m, f$coef_y, f$sigma_m_hat, case, c(1, 0), d), 0)
    expect_lt(max(abs(r@nie_boot_estimates - want)), 1e-8)
    expect_equal(c(r@nie_ci_lower, r@nie_ci_upper), percentiles(want), tolerance = 1e-6)
    expect_lt(abs(r@nie_estimate - oracle_fits(glm_fits(case, d), case, c(1, 0), d)), 1e-8)
    gap <- c(gap, abs(r@nie_estimate - mean(want)))
  }
  # The two rules for the estimate can be told apart here.
  expect_gt(max(gap), 1e-4)
})

test_that("valid draws: 990 of 1000 give an interval, 989 do not, and none gives the plug-in", {
  d <- nie_data(60)
  case <- list(m = "Mb", y = "Ybb")
  ex <- nie_extract(case$m, case$y, d)
  fit <- run_nie(ex, "plugin")@nie_estimate
  good <- probmed:::.mb_draw
  one <- NULL
  run <- function(k, n_boot = 1000L) {
    i <- 0
    with_mocked_bindings(run_nie(ex, "model_bootstrap", n_boot = n_boot), .mb_draw = function(...) {
      i <<- i + 1
      if (is.null(one)) one <<- good(...)
      out <- one
      out$coef_m[["X"]] <- out$coef_m[["X"]] + i / 1000
      if (i <= k) out$reason <- "separated"
      out
    }, .package = "probmed")
  }
  r <- run(10)
  expect_identical(sum(is.na(r@nie_boot_estimates)), 10L)
  expect_equal(c(r@nie_ci_lower, r@nie_ci_upper), percentiles(r@nie_boot_estimates[11:1000]), tolerance = 1e-14)
  for (k in c(11, 1000)) {
    r <- run(k)
    expect_identical(sum(is.na(r@nie_boot_estimates)), as.integer(k))
    expect_identical(c(r@nie_ci_lower, r@nie_ci_upper), c(NA_real_, NA_real_))
    expect_identical(r@nie_estimate, fit)
    expect_identical(r@diagnostics$nie, list(status = "bootstrap_incomplete", reason = "fewer than 99% valid draws"))
  }
})

test_that("an incomplete nonparametric bootstrap reports the NIE at the fit", {
  ex <- nie_extract("Mb", "Ybb", nie_data(60))
  i <- 0
  second_fails <- function(name) {
    real <- getFromNamespace(name, "probmed")
    i <<- 0
    function(...) {
      i <<- i + 1
      if (i == 2) real(...) * NA else real(...)
    }
  }
  runs <- list(
    exact = with_mocked_bindings(run_nie(ex, "nonparametric_bootstrap"), .pmed_exact = second_fails(".pmed_exact"),
                                 .package = "probmed"),
    simulate = with_mocked_bindings(run_nie(ex, "nonparametric_bootstrap", n_sim = 50, evaluator = "simulate"),
                                    .pmed_core_simple = second_fails(".pmed_core_simple"), .package = "probmed")
  )
  for (r in runs) {
    expect_identical(which(is.na(r@nie_boot_estimates)), 2L)
    expect_identical(r@nie_estimate, run_nie(ex, "plugin")@nie_estimate)
    expect_identical(r@diagnostics$nie$status, "bootstrap_incomplete")
  }
})

test_that("with simulation, one draw whose NIE alone is not finite withholds the NIE interval only", {
  ex <- nie_extract("M", "Yb", nie_data(80))
  for (method in boot_methods) {
    ok <- run_nie(ex, method, n_sim = 50, n_boot = 20L, evaluator = "simulate")
    i <- 0
    real <- probmed:::.nie_binary
    r <- with_mocked_bindings(run_nie(ex, method, n_sim = 50, n_boot = 20L, evaluator = "simulate"), .nie_binary = function(...) {
      i <<- i + 1
      if (i == 4) NA_real_ else real(...)
    }, .package = "probmed")
    expect_identical(which(is.na(r@nie_boot_estimates)), 4L)
    expect_identical(r@nie_boot_estimates[-4], ok@nie_boot_estimates[-4])
    expect_identical(c(r@nie_ci_lower, r@nie_ci_upper), c(NA_real_, NA_real_))
    expect_identical(r@nie_estimate, run_nie(ex, "plugin")@nie_estimate)
    expect_identical(r@diagnostics$nie, list(status = "nonfinite", reason = "the NIE of a draw is not finite"))
    for (p in c("estimate", "ci_lower", "ci_upper", "boot_estimates", "ie_estimate", "ie_ci_lower", "ie_ci_upper")) {
      expect_identical(S7::prop(r, p), S7::prop(ok, p))
    }
  }
})

test_that("the NIE uses no random numbers", {
  for (case in binary_cases) {
    ex <- nie_extract(case$m, case$y, nie_data(80))
    for (method in c("plugin", boot_methods)) {
      state <- function(value) {
        run <- function() {
          run_nie(ex, method, n_boot = 3L)
          stats::runif(1)
        }
        if (value) run() else with_mocked_bindings(run(), .nie_binary = function(...) 0, .package = "probmed")
      }
      expect_identical(state(TRUE), state(FALSE))
    }
  }
})

test_that("for a binary outcome the exact NIE agrees with 2 * P_med - 1 of a simulated P_med", {
  n_sim <- 1e6
  for (case in binary_cases[2:3]) {
    d <- nie_data(80)
    r <- run_nie(nie_extract(case$m, case$y, d), "plugin", n_sim = n_sim, evaluator = "simulate")
    f <- glm_fits(case, d)
    risk <- function(t, r) {
      cy <- stats::coef(f$y)
      cm <- stats::coef(f$m)
      u <- cy[["(Intercept)"]] + cy[["C"]] * d$C[r] + cy[["X"]]
      m <- cm[["(Intercept)"]] + cm[["C"]] * d$C[r] + cm[["X"]] * t
      if (case$m == "M") oracle_risk(u + cy[["M"]] * m, abs(cy[["M"]]) * stats::sigma(f$m), "logit") else {
        stats::plogis(m) * stats::plogis(u + cy[["Mb"]]) + (1 - stats::plogis(m)) * stats::plogis(u)
      }
    }
    p1 <- vapply(1:80, risk, 0, t = 1)
    p0 <- vapply(1:80, risk, 0, t = 0)
    differ <- mean(p1 * (1 - p0) + p0 * (1 - p1))
    # Standard error of 2 * P_med - 1, the mean of n_sim scores of -1, 0 or 1.
    se <- sqrt((differ - r@nie_estimate^2) / n_sim)
    expect_lt(abs(2 * r@estimate - 1 - r@nie_estimate), 4 * se)
    expect_gt(abs(r@nie_estimate), 20 * se)
  }
})

test_that("binary models without covariates use each fit's own intercepts", {
  d <- nie_data(80)
  for (case in binary_cases) {
    fam_of <- function(v) if (all(d[[v]] %in% 0:1)) stats::binomial() else stats::gaussian()
    fits <- function(d) {
      list(m = stats::glm(stats::reformulate("X", case$m), fam_of(case$m), d),
           y = stats::glm(stats::reformulate(c("X", case$m), case$y), fam_of(case$y), d))
    }
    oracle <- function(cm, cy, sigma_m) {
      link <- function(v) if (fam_of(v)$family == "binomial") "logit" else "identity"
      oracle_nie(cm[["X"]], cy[[case$m]], cy[["X"]], 0, 1, sigma_m, link(case$m), link(case$y), cm[["(Intercept)"]], cy[["(Intercept)"]])
    }
    of_fits <- function(f) oracle(stats::coef(f$m), stats::coef(f$y), stats::sigma(f$m))
    f <- fits(d)
    ex <- medfit::extract_mediation(f$m, model_y = f$y, treatment = "X", mediator = case$m, data = d)
    expect_lt(abs(run_nie(ex, "plugin")@nie_estimate - of_fits(f)), 1e-8)
    # Parametric.
    r <- run_nie(ex, "parametric_bootstrap", n_boot = 4L)
    set.seed(1)
    theta <- .draw_coefs(4, ex@estimates, ex@vcov)
    strip <- function(v, p) {
      v <- v[startsWith(names(v), p)]
      stats::setNames(v, substring(names(v), nchar(p) + 1L))
    }
    # A Gaussian mediator's residual SD is drawn after the coefficients.
    sm <- if (is.null(ex@sigma_m)) rep(NA_real_, 4) else ex@sigma_m * sqrt(stats::rchisq(4, 78) / 78)
    want <- vapply(1:4, function(i) oracle(strip(theta[i, ], "m_"), strip(theta[i, ], "y_"), sm[i]), 0)
    expect_lt(max(abs(r@nie_boot_estimates - want)), 1e-8)
    # Nonparametric.
    r <- run_nie(ex, "nonparametric_bootstrap", n_boot = 4L)
    set.seed(1)
    want <- vapply(1:4, function(i) of_fits(fits(d[sample(1:80, 80, replace = TRUE), ])), 0)
    expect_lt(max(abs(r@nie_boot_estimates - want)), 2e-8)
    # Model bootstrap.
    drawn <- list()
    real <- probmed:::.mb_draw
    r <- with_mocked_bindings(run_nie(ex, "model_bootstrap", n_boot = 4L), .mb_draw = function(...) {
      drawn[[length(drawn) + 1L]] <<- real(...)
      drawn[[length(drawn)]]
    }, .package = "probmed")
    expect_lt(max(abs(r@nie_boot_estimates - vapply(drawn, function(f) oracle(f$coef_m, f$coef_y, f$sigma_m_hat), 0))), 1e-8)
  }
})

test_that("a binary plug-in whose NIE is not finite gives NA and the reason, or stops when P_med comes from it", {
  ex <- nie_extract("M", "Yb")
  local_mocked_bindings(.nie_binary = function(...) NA_real_, .package = "probmed")
  expect_error(run_nie(ex, "plugin"), "cannot compute P_med from this fit")
  r <- run_nie(ex, "plugin", n_sim = 10, evaluator = "simulate")
  expect_identical(r@nie_estimate, NA_real_)
  expect_identical(r@diagnostics$nie, list(status = "nonfinite", reason = "the NIE is not finite"))
  expect_true("Not reported: the NIE is not finite" %in% shown(r))
})

# --- Added after the code review --------------------------------------------------------------------

test_that("the interval and its printed label follow ci_level", {
  for (ex in list(nie_extract("Mb", "Ybb"), nie_extract())) {
    for (method in boot_methods) {
      r <- run_nie(ex, method, n_boot = 40L, ci_level = 0.8)
      expect_equal(c(r@nie_ci_lower, r@nie_ci_upper), stats::quantile(r@nie_boot_estimates, c(0.1, 0.9), names = FALSE), tolerance = 1e-14)
      out <- shown(r)
      expect_match(out[grep("^Natural", out) + 2], "^80% CI: \\[")
    }
  }
})

test_that("a reversed unit contrast still shows the product, whose sign differs", {
  r <- run_nie(nie_extract(), "plugin", c(1, 0))
  expect_equal(r@nie_estimate, -r@ie_estimate)
  expect_true(has(shown(r), "Product of Coefficients"))
})

test_that("probit models run through pmed() with the probit rule", {
  d <- nie_data(80)
  for (covariate in c(TRUE, FALSE)) {
    rhs <- if (covariate) "C"
    for (case in binary_cases) {
      link <- function(v) if (all(d[[v]] %in% 0:1)) "probit" else "identity"
      f <- list(m = stats::glm(stats::reformulate(c("X", rhs), case$m), fam(link(case$m)), d),
                y = stats::glm(stats::reformulate(c("X", case$m, rhs), case$y), fam(link(case$y)), d))
      ex <- medfit::extract_mediation(f$m, model_y = f$y, treatment = "X", mediator = case$m, data = d)
      cm <- c(stats::coef(f$m), if (!covariate) c(C = 0))
      cy <- c(stats::coef(f$y), if (!covariate) c(C = 0))
      want <- oracle_nie(cm[["X"]], cy[[case$m]], cy[["X"]], 0, 1, stats::sigma(f$m), link(case$m), link(case$y),
                         cm[["(Intercept)"]] + cm[["C"]] * d$C, cy[["(Intercept)"]] + cy[["C"]] * d$C)
      expect_lt(abs(run_nie(ex, "plugin")@nie_estimate - want), 1e-12)
    }
  }
})

test_that("too few valid draws is the reason that counts, also when a draw is not finite", {
  ex <- nie_extract()
  r <- run_nie(ex, "nonparametric_bootstrap")
  r@ie_boot_estimates[1] <- 1e300
  r@diagnostics$interval_status <- "bootstrap_incomplete"
  expect_identical(probmed:::.attach_nie(r, ex, 0, 1e10)@diagnostics$nie$status, "bootstrap_incomplete")
})

test_that("with X:M the formula at the fit uses the held level when a draw is not finite", {
  d <- xm_dgp(n = 300)
  p <- xm_fit_parts(d)
  r <- xm_pmed(d, xm_contrasts$B, "x_value", method = "parametric_bootstrap", n_boot = 10L, seed = 1)
  r@ie_boot_estimates[1] <- Inf
  out <- probmed:::.attach_nie(r, r@source_extract, 0, 2)
  expect_equal(out@nie_estimate, p$a * (p$b + 2 * p$d) * 2, tolerance = 1e-10)
})

test_that("hand-built results print without a contrast or a medfit extract", {
  for (source in list(NULL, "text", list(1))) {
    r <- PmedResult(estimate = 0.6, ci_lower = NA_real_, ci_upper = NA_real_, ci_level = NA_real_, method = "plugin",
                    converged = TRUE, ie_estimate = 0.2, nie_estimate = 0.2, source_extract = source)
    out <- shown(r)
    expect_true("Natural Indirect Effect (outcome scale):" %in% out)
    expect_true(has(out, "Product of Coefficients"))
  }
})

test_that("extreme linear predictors do not break the logit rule", {
  for (v in c(-800, -300, 300, 800)) {
    for (s in c(1, 40, 90)) expect_lt(abs(nie_risk(v, s, "logit") - oracle_risk(v, s, "logit")), 1e-8)
  }
})

test_that("integer treatment levels far apart give the results of the same double levels", {
  # Their difference does not fit in an R integer.
  int <- c(-1500000000L, 1500000000L)
  same <- function(run) {
    for (x in list(int, rev(int))) {
      got <- expect_no_warning(run(x))
      want <- run(as.double(x))
      expect_identical(c(got@x_ref, got@x_value), x)
      props <- setdiff(S7::prop_names(want), c("x_ref", "x_value", "call", "source_extract"))
      expect_identical(S7::props(got)[props], S7::props(want)[props])
    }
  }
  methods <- c("plugin", boot_methods, if (requireNamespace("nloptr", quietly = TRUE)) "mbco")
  for (method in methods) same(function(x) run_nie(nie_extract(), method, x, n_boot = 5L))
  for (method in c("plugin", boot_methods)) {
    same(function(x) run_nie(nie_extract("M", "Yb"), method, x, n_boot = 5L))
  }
  parallel <- extract_parallel(generate_parallel_data(n = 100, seed = 8))
  for (method in setdiff(methods, "model_bootstrap")) same(function(x) run_nie(parallel, method, x, n_boot = 5L))
  expect_identical(probmed:::.pps_prepare(nie_extract(), int[1], int[2])$Delta, 3e9)
})

test_that("integer treatment levels far apart also work where only a warning or a fallback shows it", {
  int <- c(-1500000000L, 1500000000L)
  expect_no_warning(utils::capture.output(print(run_nie(nie_extract(), "plugin", int))))
  # The fallback estimate, used when a draw is not finite.
  for (extract in list(nie_extract(), extract_parallel(generate_parallel_data(n = 100, seed = 8)))) {
    value <- expect_no_warning(probmed:::.nie_fit(extract, int[1], int[2]))
    expect_true(is.finite(value))
    expect_identical(value, probmed:::.nie_fit(extract, -1.5e9, 1.5e9))
  }
})

test_that("without simulation, P_med of a binary outcome fails with the NIE it comes from", {
  ex <- nie_extract("M", "Yb", nie_data(80))
  real <- probmed:::.nie_binary
  for (method in boot_methods) {
    # The model bootstrap evaluates the fit first.
    bad <- if (method == "model_bootstrap") 5 else 4
    i <- 0
    run <- function() {
      with_mocked_bindings(run_nie(ex, method, n_boot = 20L), .nie_binary = function(...) {
        i <<- i + 1
        if (i == bad) NA_real_ else real(...)
      }, .package = "probmed")
    }
    if (method == "parametric_bootstrap") {
      expect_error(run(), "non-finite")
      next
    }
    r <- run()
    expect_identical(which(is.na(r@boot_estimates)), 4L)
    expect_identical(which(is.na(r@nie_boot_estimates)), 4L)
    expect_identical(r@diagnostics$failures[["nonfinite"]], 1L)
    expect_identical(c(r@ci_lower, r@nie_ci_lower), c(NA_real_, NA_real_))
  }
})
