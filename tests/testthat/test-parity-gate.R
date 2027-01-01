# Parity gate: probmed's single-mediator P_med values against INDEPENDENT
# references. Each heavy assertion says whether it proves accuracy (compared
# with an exact or independently coded reference) or only reproducibility.
#
# Layer A. The data are a seeded Gaussian stand-in for the Imagery experiment
# (n = 369, parameters near the Imagery fit, known truth), generated here
# because RMediation::memory_exp is GPL and cannot be copied into this MIT
# package. The references are in helper-parity.R and use no probmed code.
#
# Tolerances are derived from the reference's own error and fixed before any
# comparison (ADR-005, decision 4); none was tuned to make a test pass.
#
# Sigma convention: the closed form uses the OLS residual SD, sigma(lm) (divisor
# n - p), because that is what medfit hands to probmed. The ML SD (divisor n)
# moves the Imagery value from 0.679028 to 0.679668.

# --- Cheap self-tests of the helpers (always run) ---------------------------

test_that("closed form reproduces the Imagery value with the OLS sigma", {
  k <- parity_imagery_constants()
  ols <- parity_closed_form(k$a, k$b, k$sigma_m_ols, k$sigma_y_ols)
  expect_equal(ols, 0.67902805, tolerance = 1e-8)
  # The same constants with the ML sigma give a different value, so the
  # convention is part of what is pinned.
  sigma_m_ml <- sqrt(k$sse_m / k$n)
  sigma_y_ml <- sqrt(k$sse_y / k$n)
  ml <- parity_closed_form(k$a, k$b, sigma_m_ml, sigma_y_ml)
  expect_equal(ml, 0.679668, tolerance = 1e-6)
  expect_gt(ml - ols, 5e-4)
  # The hard-coded sums of squares agree with the hard-coded residual SDs.
  expect_equal(sqrt(k$sse_m / (k$n - 2)), k$sigma_m_ols, tolerance = 1e-10)
  expect_equal(sqrt(k$sse_y / (k$n - 3)), k$sigma_y_ols, tolerance = 1e-10)
})

test_that("the stand-in is reproducible, balanced and has known truth", {
  p <- parity_standin_params()
  d1 <- parity_generate_standin(2026)
  d2 <- parity_generate_standin(2026)
  expect_identical(d1, d2)
  expect_false(identical(d1, parity_generate_standin(2027)))
  expect_equal(nrow(d1), 369L)
  expect_equal(as.numeric(table(d1$x)), c(181, 188))
  # Exact truth is the closed form on the generating parameters.
  expect_equal(parity_standin_truth(p),
    stats::pnorm(p$a * p$b / sqrt(2 * (p$b^2 * p$sigma_m^2 + p$sigma_y^2))),
    tolerance = 1e-14
  )
  expect_equal(parity_standin_truth(p), 0.678539, tolerance = 1e-6)
  # The fitted slopes sit within 4 standard errors of the generating values.
  fm <- stats::lm(m ~ x, data = d1)
  fy <- stats::lm(y ~ x + m, data = d1)
  z_a <- (stats::coef(fm)[["x"]] - p$a) / sqrt(stats::vcov(fm)["x", "x"])
  z_b <- (stats::coef(fy)[["m"]] - p$b) / sqrt(stats::vcov(fy)["m", "m"])
  expect_lt(abs(z_a), 4)
  expect_lt(abs(z_b), 4)
  expect_true(all(d1$y_high %in% c(0, 1)))
})

test_that("the binary integral reference matches an independent grid quadrature", {
  d <- parity_generate_standin(2026)
  fm <- stats::lm(m ~ x, data = d)
  fy <- stats::glm(y_high ~ x + m, data = d, family = stats::binomial())
  ref <- parity_binary_reference(fm, fy)
  # Trapezoid rule on a fine grid: a different integrator from stats::integrate.
  cm <- stats::coef(fm)
  cy <- stats::coef(fy)
  sd_m <- stats::sigma(fm)
  grid_risk <- function(arm) {
    mu <- cm[["(Intercept)"]] + cm[["x"]] * arm
    m <- seq(mu - 12 * sd_m, mu + 12 * sd_m, length.out = 200001L)
    f <- stats::plogis(cy[["(Intercept)"]] + cy[["x"]] + cy[["m"]] * m) *
      stats::dnorm(m, mu, sd_m)
    sum((f[-1] + f[-length(f)]) / 2) * (m[2] - m[1])
  }
  expect_equal(ref, 0.5 + 0.5 * (grid_risk(1) - grid_risk(0)), tolerance = 1e-9)
  expect_gt(ref, 0.5)
  expect_lt(ref, 1)
})

# --- Slower self-test of the reference solver (about 6 s; runs on CRAN) -----

test_that("independent MBCO solver reproduces the manuscript's Imagery limits", {
  # Baseline: the manuscript's independent code/mbco_pmed.R, run on Imagery
  # (0.64089143, 0.71773741). The solver here works from the Imagery sufficient
  # statistics (numbers only), uses stats::optim and stats::optimize instead of
  # nloptr SBPLX, and differs from the baseline by about 5e-6 and 8e-6.
  # Tolerance 1e-4 is more than 10 times that measured difference.
  s <- parity_suff_stats_imagery()
  ci <- parity_mbco_interval(s)
  expect_lt(abs(ci[["lower"]] - 0.64089143), 1e-4)
  expect_lt(abs(ci[["upper"]] - 0.71773741), 1e-4)
  # Positive control: the profile LR statistic equals the cutoff at both limits.
  ll_free <- parity_mbco_ll_free(s)
  lr <- vapply(ci, function(p) 2 * (ll_free - parity_mbco_profile(s, p)), numeric(1))
  expect_lt(max(abs(unname(lr) - stats::qchisq(0.95, 1))), 1e-6)
})

# --- Heavy tier: Monte Carlo and bootstrap assertions (skipped on CRAN) ------

test_that("plugin matches the Gaussian closed form, exactly and by simulation (accuracy)", {
  skip_on_cran()
  d <- parity_generate_standin(2026)
  g <- parity_fit_gaussian(d)
  n_sim <- 2e6
  ref <- parity_closed_form(g$a, g$b, g$sigma_m, g$sigma_y)
  run <- function(...) {
    pmed(y ~ x + m, formula_m = m ~ x, data = d, treatment = "x", mediator = "m", method = "plugin", ...)
  }
  res <- run()
  # An ML-versus-OLS sigma change inside the plugin moves the value by about
  # 6e-4. This comparison sees it.
  expect_lt(abs(res@estimate - ref), 1e-10)
  # The simulated value has a tolerance of 4 Monte Carlo SE (about 1.3e-3) and
  # does not see it.
  simulated <- run(n_sim = n_sim, seed = 11, evaluator = "simulate")
  expect_lt(abs(simulated@estimate - ref), 4 * sqrt(ref * (1 - ref) / n_sim))
  # The residual SDs handed to the plugin equal sigma(lm).
  expect_lt(abs(res@source_extract@sigma_m - g$sigma_m), 1e-10)
  expect_lt(abs(res@source_extract@sigma_y - g$sigma_y), 1e-10)
  # The reference is also close to the generating truth (sampling error of the
  # fit, about 0.004 here), so it is a sensible target and not just a self-match.
  expect_lt(abs(ref - parity_standin_truth()), 0.02)
})

test_that("binary-outcome plugin matches the exact logistic-normal integral (accuracy)", {
  skip_on_cran()
  d <- parity_generate_standin(2026)
  fm <- stats::lm(m ~ x, data = d)
  fy <- stats::glm(y_high ~ x + m, data = d, family = stats::binomial())
  n_sim <- 2e6
  ref <- parity_binary_reference(fm, fy)
  run <- function(...) {
    pmed(y_high ~ x + m, formula_m = m ~ x, data = d, treatment = "x", mediator = "m",
      family_y = stats::binomial(), method = "plugin", ...
    )@estimate
  }
  expect_lt(abs(run() - ref), 1e-8)
  expect_lt(abs(run(n_sim = n_sim, seed = 11, evaluator = "simulate") - ref), 4 * sqrt(ref * (1 - ref) / n_sim))
})

test_that("parametric bootstrap intervals match independent references (accuracy)", {
  skip_on_cran()
  d <- parity_generate_standin(2026)
  g <- parity_fit_gaussian(d)
  fm <- stats::lm(m ~ x, data = d)
  fy <- stats::lm(y ~ x + m, data = d)
  n_boot <- 20000L
  n_sim <- 10000L
  run <- function(...) {
    pmed(y ~ x + m,
      formula_m = m ~ x, data = d, treatment = "x", mediator = "m",
      method = "parametric_bootstrap", n_boot = n_boot, seed = 5, ...
    )
  }
  # Reference law of one probmed bootstrap draw: (a*, b*) ~ N((a, b), V) with V
  # from the two lm fits (separate regressions, so the cross-covariance is 0),
  # each sigma^2 times an independent chi-square divided by its degrees of
  # freedom, P_med* exact. With evaluator = "simulate" sigma is held at the OLS
  # value, and a draw adds the Monte Carlo error of n_sim independent pairs,
  # whose score is Bernoulli(P_med*) for a continuous outcome. Built here from
  # lm output and the closed form only.
  set.seed(99)
  b_ref <- 200000L
  v <- diag(c(stats::vcov(fm)["x", "x"], stats::vcov(fy)["m", "m"]))
  theta <- MASS::mvrnorm(b_ref, mu = c(g$a, g$b), Sigma = v)
  p_exact <- parity_closed_form(theta[, 1], theta[, 2], g$sigma_m, g$sigma_y)
  scale <- function(fit) sqrt(stats::rchisq(b_ref, fit$df.residual) / fit$df.residual)
  p_drawn <- parity_closed_form(theta[, 1], theta[, 2], g$sigma_m * scale(fm), g$sigma_y * scale(fy))
  probs <- c(0.025, 0.975)
  compare <- function(res, ref_draws) {
    ref_ci <- stats::quantile(ref_draws, probs, names = FALSE)
    se <- vapply(probs, function(q) {
      sqrt(parity_quantile_se(ref_draws, q)^2 +
        parity_quantile_se(res@boot_estimates, q)^2)
    }, numeric(1))
    expect_lt(abs(res@ci_lower - ref_ci[1]), 4 * se[1])
    expect_lt(abs(res@ci_upper - ref_ci[2]), 4 * se[2])
    # The mean of the draws agrees too.
    se_mean <- sqrt(stats::var(ref_draws) / b_ref + stats::var(res@boot_estimates) / n_boot)
    expect_lt(abs(res@estimate - mean(ref_draws)), 4 * se_mean)
  }
  # Known limits (measured on this stand-in, expected shifts of each limit): the
  # per-draw Monte Carlo noise moves the limits by about 1.0e-3 to 1.1e-3 (the
  # interval is about 2e-3 wider in all), and using the ML sigma instead of the
  # OLS sigma moves them by 5.4e-4 and 7.5e-4. The 4 SE tolerance here is 1.5e-3
  # to 1.6e-3, so this comparison cannot detect either change. It is aimed at a
  # wrong draw law (for example a wrong covariance or a wrong closed form). Each
  # exact draw is compared with its own coefficients in test-evaluator.R, which
  # sees both.
  compare(run(), p_drawn)
  compare(run(n_sim = n_sim, evaluator = "simulate"), stats::rbinom(b_ref, n_sim, p_exact) / n_sim)
})

test_that("MBCO limits match an independent profile solver (accuracy)", {
  skip_on_cran()
  d <- parity_generate_standin(2026)
  res <- pmed(y ~ x + m,
    formula_m = m ~ x, data = d, treatment = "x", mediator = "m",
    method = "mbco"
  )
  ref <- parity_mbco_interval(parity_suff_stats(d))
  # Measured probmed-minus-reference differences on the stand-in: 3e-11 and
  # 1.3e-10 (2.4e-10 and 1.8e-10 on the weak-b design below). The reference's own
  # error is smaller still: the profile LR statistic equals the cutoff at the
  # returned limits to 2e-11, which is a root-finding error under 1e-13 in p.
  # 1e-4 is kept anyway, not derived from that error: it matches the Imagery
  # check above, and the comparison also runs on other platforms and nloptr
  # versions where the SBPLX path was not measured. It is a ceiling, so a limit
  # error below 1e-4 is not detected here.
  expect_lt(abs(res@ci_lower - ref[["lower"]]), 1e-4)
  expect_lt(abs(res@ci_upper - ref[["upper"]]), 1e-4)
  # The MBCO point estimate is the closed form with the ML residual SDs
  # (divisor n; R/compute-mbco.R, .mbco_prep(): Vm_hat, Vy_hat), unlike the
  # plugin, which uses the OLS SDs. Deterministic.
  ss <- parity_suff_stats(d)
  ml <- parity_closed_form(ss$a, ss$b, sqrt(ss$sse_m / ss$n), sqrt(ss$sse_y / ss$n))
  expect_lt(abs(res@estimate - ml), 1e-10)
})

test_that("MBCO is correct on a weak-b design where the interval spans 0.5 (accuracy)", {
  skip_on_cran()
  # a = 1, b = 0.03, unit sigmas, n = 369: the interval contains 0.5, so the
  # union-null branch (a = 0 or b = 0) and the root finder are both exercised.
  p <- parity_standin_params()
  p$i_m <- 0
  p$i_y <- 0
  p$a <- 1
  p$b <- 0.03
  p$c_prime <- 0
  p$sigma_m <- 1
  p$sigma_y <- 1
  d <- parity_generate_standin(3, p)
  res <- pmed(y ~ x + m,
    formula_m = m ~ x, data = d, treatment = "x", mediator = "m",
    method = "mbco"
  )
  ss <- parity_suff_stats(d)
  ref <- parity_mbco_interval(ss)
  expect_true(is.finite(res@ci_lower) && is.finite(res@ci_upper))
  expect_lt(res@ci_lower, res@estimate)
  expect_gt(res@ci_upper, res@estimate)
  expect_lt(res@ci_lower, 0.5)
  expect_gt(res@ci_upper, 0.5)
  expect_true(res@converged)
  expect_identical(res@diagnostics$pmed$status, "ok")
  expect_lt(abs(res@ci_lower - ref[["lower"]]), 1e-4)
  expect_lt(abs(res@ci_upper - ref[["upper"]]), 1e-4)
  # Union null at P_med = 0.5: the constrained likelihood is the LARGER of the
  # a = 0 and b = 0 fits, so the profile LR is the SMALLER branch statistic.
  # Computed here from the sufficient statistics (sse(a = 0) = sse_m + a^2 sxx;
  # sse(b = 0) = sse_y + b^2 sse_m).
  ll <- function(sse) -ss$n / 2 * (log(2 * pi * sse / ss$n) + 1)
  ll_free <- ll(ss$sse_m) + ll(ss$sse_y)
  ll_a0 <- ll(ss$sse_m + ss$a^2 * ss$sxx) + ll(ss$sse_y)
  ll_b0 <- ll(ss$sse_m) + ll(ss$sse_y + ss$b^2 * ss$sse_m)
  lr_a0 <- 2 * (ll_free - ll_a0)
  lr_b0 <- 2 * (ll_free - ll_b0)
  expect_lt(max(abs(res@diagnostics$pmed$branch_lr - c(lr_a0, lr_b0))), 1e-8)
  prep <- probmed:::.mbco_prep(res@source_extract, 0, 1)
  expect_lt(abs(probmed:::.mbco_lr_at(prep, 0.5) - min(lr_a0, lr_b0)), 1e-6)
})

test_that("MBCO limits match the independent solver with numeric and factor covariates (accuracy)", {
  skip_on_cran()
  # v0.6.0 stopped on a factor covariate ("object 'g3B' not found"). Covariates
  # enter the independent solver through its sufficient statistics (Frisch-Waugh,
  # parity_suff_stats_cov), expanded with stats::model.matrix, not by probmed.
  d <- parity_generate_covariates()
  f_y <- y ~ x + m + g3 + z
  f_m <- m ~ x + g3 + z
  res <- pmed(f_y,
    formula_m = f_m, data = d, treatment = "x", mediator = "m",
    method = "mbco"
  )
  ss <- parity_suff_stats_cov(d, f_m, f_y)
  ref <- parity_mbco_interval(ss)
  expect_identical(res@diagnostics$pmed$status, "ok")
  expect_lt(abs(res@ci_lower - ref[["lower"]]), 1e-4)
  expect_lt(abs(res@ci_upper - ref[["upper"]]), 1e-4)
  # The profile LR statistic at the returned limits is the cutoff.
  ll_free <- parity_mbco_ll_free(ss)
  lr <- vapply(c(res@ci_lower, res@ci_upper),
    function(p) 2 * (ll_free - parity_mbco_profile(ss, p)), numeric(1)
  )
  expect_lt(max(abs(lr - stats::qchisq(0.95, 1))), 1e-6)
})

test_that("plugin is invariant to outcome location shifts (reproducibility)", {
  skip_on_cran()
  d <- parity_generate_standin(2026)
  g <- parity_fit_gaussian(d)
  n_sim <- 2e6
  est <- function(shift, evaluator = "simulate") {
    d$y <- d$y + shift
    pmed(y ~ x + m,
      formula_m = m ~ x, data = d, treatment = "x", mediator = "m",
      method = "plugin", n_sim = n_sim, seed = 2024, evaluator = evaluator
    )@estimate
  }
  base <- est(0)
  # Shifts 0 and 1e6 are exact in the stand-in (same seed, measured identical).
  expect_lt(abs(est(1e6) - base), 1e-12)
  # At 1e9 the spacing of doubles is 2^-23. Rounding inside each linear
  # predictor and in the final sum is not monotone across the two potential
  # outcomes, so a pair whose exact difference is within about 3 spacings of 0
  # can lose its tie credit or flip its order (checked at shift 1e13 with 2e7
  # draws: 228 flipped comparisons and 3116 ties). Each such pair moves the
  # estimate by at most 1 / n_sim. The expected count is n_sim * density of the
  # paired difference at 0 * (6 spacings); the tolerance is the 1 - 1e-6 Poisson
  # quantile of that count (lambda about 0.11, quantile 4, so 2e-6) times
  # 1 / n_sim. Measured at 1e9: one tie, 2.5e-7.
  spacing <- 2^(floor(log2(1e9)) - 52)
  sd_diff <- sqrt(2 * (g$b^2 * g$sigma_m^2 + g$sigma_y^2))
  lambda <- n_sim * stats::dnorm(0, mean = g$a * g$b, sd = sd_diff) * 6 * spacing
  tol_1e9 <- max(1, stats::qpois(1 - 1e-6, lambda)) / n_sim
  expect_lt(abs(est(1e9) - base), tol_1e9)
  # A location shift of the outcome cannot change a P_med of the order 1e-3;
  # the largest shift above leaves it unchanged to well under that.
  expect_lt(tol_1e9, 1e-5)
  # The formula sees the shift only through the rounding of the fit.
  expect_lt(abs(est(1e6, "exact") - est(0, "exact")), 1e-8)
  expect_lt(abs(est(1e9, "exact") - est(0, "exact")), 1e-6)
})
