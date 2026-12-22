# MBCO with non-numeric or transformed covariates.
#
# v0.6.0 treated medfit's coefficient names (`g3B`, `poly(z, 2)1`, ...) as
# variable names when it rebuilt the designs, so a factor covariate raised
# "object 'g3B' not found", and a numeric data column that happened to share a
# dummy's name was silently used in its place. The designs now come from
# .design_matrices(): the fitted model matrices when the formula interface kept
# them, a checked rebuild otherwise, and an error when neither is possible.

fit_mbco_cov <- function(d, formula_y, formula_m) {
  pmed(formula_y,
    formula_m = formula_m, data = d, treatment = "x", mediator = "m",
    method = "mbco"
  )
}

# Interval equal to the independent profile solver, and the profile LR
# statistic equal to the cutoff at both returned limits (the property that
# makes the limits the MBCO limits, separate from the solver comparison).
expect_mbco_interval_correct <- function(res, d, formula_y, formula_m) {
  ss <- parity_suff_stats_cov(d, formula_m, formula_y)
  ref <- parity_mbco_interval(ss)
  expect_identical(res@diagnostics$pmed$status, "ok")
  expect_true(res@converged)
  expect_lt(abs(res@ci_lower - ref[["lower"]]), 1e-4)
  expect_lt(abs(res@ci_upper - ref[["upper"]]), 1e-4)
  crit <- stats::qchisq(0.95, 1)
  prep <- probmed:::.mbco_prep(res@source_extract, 0, 1)
  for (p in c(res@ci_lower, res@ci_upper)) {
    expect_lt(abs(probmed:::.mbco_lr_at(prep, p) - crit), 1e-6)
  }
  # The free log-likelihood and the point estimate come from the covariate fit.
  expect_lt(abs(prep$ll_free - parity_mbco_ll_free(ss)), 1e-8)
  ml <- parity_closed_form(ss$a, ss$b, sqrt(ss$sse_m / ss$n), sqrt(ss$sse_y / ss$n))
  expect_lt(abs(res@estimate - ml), 1e-10)
}

test_that("MBCO is correct with a two-level factor covariate", {
  skip_on_cran()
  d <- parity_generate_covariates()
  f_y <- y ~ x + m + g2 + z
  f_m <- m ~ x + g2 + z
  expect_mbco_interval_correct(fit_mbco_cov(d, f_y, f_m), d, f_y, f_m)
})

test_that("MBCO is correct with a three-level factor covariate", {
  skip_on_cran()
  d <- parity_generate_covariates()
  f_y <- y ~ x + m + g3 + z
  f_m <- m ~ x + g3 + z
  expect_mbco_interval_correct(fit_mbco_cov(d, f_y, f_m), d, f_y, f_m)
})

test_that("MBCO is correct with transformed terms and different covariates per equation", {
  skip_on_cran()
  d <- parity_generate_covariates()
  f_y <- y ~ x + m + g3 + z
  f_m <- m ~ x + poly(z, 2) + g2
  expect_mbco_interval_correct(fit_mbco_cov(d, f_y, f_m), d, f_y, f_m)
})

test_that("a data column named like a factor dummy is not used in its place", {
  skip_on_cran()
  d <- parity_generate_covariates()
  f_y <- y ~ x + m + g3 + z
  f_m <- m ~ x + g3 + z
  # Reference: the same design written with numeric dummy columns, a model
  # v0.6.0 handled correctly.
  d_num <- d
  d_num$dB <- as.numeric(d$g3 == "B")
  d_num$dC <- as.numeric(d$g3 == "C")
  clean <- fit_mbco_cov(d_num, y ~ x + m + dB + dC + z, m ~ x + dB + dC + z)
  # `g3B` and `g3C` are the dummy coefficient names of g3 (reference level A).
  # The columns below are unrelated numeric data; v0.6.0 used them as the
  # covariates and returned status ok with different numbers.
  set.seed(99)
  d_junk <- d
  d_junk$g3B <- stats::rnorm(nrow(d))
  d_junk$g3C <- stats::rnorm(nrow(d))
  res <- fit_mbco_cov(d_junk, f_y, f_m)
  expect_identical(res@diagnostics$pmed$status, "ok")
  expect_equal(res@estimate, clean@estimate, tolerance = 1e-10)
  expect_equal(res@ci_lower, clean@ci_lower, tolerance = 1e-6)
  expect_equal(res@ci_upper, clean@ci_upper, tolerance = 1e-6)

  # A bare extract carries no fitted design and cannot tell the two apart:
  # it must stop, not pick one.
  ex <- medfit::extract_mediation(
    stats::lm(f_m, d_junk),
    model_y = stats::lm(f_y, d_junk),
    treatment = "x", mediator = "m", data = d_junk
  )
  expect_error(pmed(ex, method = "mbco"), "cannot tell whether the model column `g3B`")
})

test_that("a bare extract with a factor covariate rebuilds the same design", {
  skip_on_cran()
  d <- parity_generate_covariates()
  f_y <- y ~ x + m + g3 + z
  f_m <- m ~ x + g3 + z
  via_formula <- fit_mbco_cov(d, f_y, f_m)
  ex <- medfit::extract_mediation(
    stats::lm(f_m, d),
    model_y = stats::lm(f_y, d),
    treatment = "x", mediator = "m", data = d
  )
  via_extract <- pmed(ex, method = "mbco")
  expect_equal(via_extract@estimate, via_formula@estimate, tolerance = 1e-10)
  expect_equal(via_extract@ci_lower, via_formula@ci_lower, tolerance = 1e-6)
  expect_equal(via_extract@ci_upper, via_formula@ci_upper, tolerance = 1e-6)
})

test_that("a bare extract with a term it cannot rebuild stops and names the term", {
  d <- parity_generate_covariates()
  ex <- medfit::extract_mediation(
    stats::lm(m ~ x + poly(z, 2), d),
    model_y = stats::lm(y ~ x + m + poly(z, 2), d),
    treatment = "x", mediator = "m", data = d
  )
  expect_error(pmed(ex, method = "mbco"), "poly\\(z, 2\\)1")
  # The formula interface keeps the fitted matrices, so the same model works.
  res <- fit_mbco_cov(d, y ~ x + m + poly(z, 2), m ~ x + poly(z, 2))
  expect_identical(res@diagnostics$pmed$status, "ok")
})

test_that("a rebuilt design that does not reproduce the extract fails closed", {
  d <- parity_generate_covariates()
  ex <- medfit::extract_mediation(
    stats::lm(m ~ x + z, d),
    model_y = stats::lm(y ~ x + m + z, d),
    treatment = "x", mediator = "m", data = d
  )
  expect_no_error(probmed:::.mbco_prep(ex, 0, 1))
  # A coefficient the data do not reproduce.
  bad <- ex
  bad@estimates[["m_x"]] <- bad@estimates[["m_x"]] + 0.01
  expect_error(probmed:::.mbco_prep(bad, 0, 1), "does not reproduce.*`m_x`")
  # A fit that used case weights: the unweighted refit differs from the extract.
  w <- rep(c(1, 3), length.out = nrow(d))
  ex_w <- medfit::extract_mediation(
    stats::lm(m ~ x + z, d, weights = w),
    model_y = stats::lm(y ~ x + m + z, d, weights = w),
    treatment = "x", mediator = "m", data = d
  )
  expect_error(probmed:::.mbco_prep(ex_w, 0, 1), "does not reproduce")
  # A coefficient the extract does not carry.
  miss <- ex
  names(miss@estimates)[names(miss@estimates) == "y_z"] <- "y_zz"
  expect_error(probmed:::.mbco_prep(miss, 0, 1), "`y_z`")
})

test_that("numeric-covariate MBCO results are unchanged from v0.6.0", {
  skip_on_cran()
  # Values recorded from the unmodified v0.6.0 code on this data.
  d <- parity_generate_covariates()
  d$w <- stats::rnorm(nrow(d))
  res <- fit_mbco_cov(d, y ~ x + m + z + w, m ~ x + z + w)
  expect_equal(res@estimate, 0.605309957757365, tolerance = 1e-10)
  expect_equal(res@ci_lower, 0.569011926318868, tolerance = 1e-7)
  expect_equal(res@ci_upper, 0.643010592019958, tolerance = 1e-7)
  expect_equal(res@ie_estimate, 0.458072901607974, tolerance = 1e-10)
  expect_equal(unname(res@diagnostics$pmed$branch_lr),
    c(32.379543645230569, 112.086672551393008),
    tolerance = 1e-8
  )
  prep <- probmed:::.mbco_prep(res@source_extract, 0, 1)
  expect_equal(prep$ll_free, -863.3747381360290, tolerance = 1e-10)
  expect_equal(prep$sd_ie, 0.0882613886292761, tolerance = 1e-10)
  # Different covariates in the two equations.
  res2 <- fit_mbco_cov(d, y ~ x + m + z, m ~ x)
  expect_equal(res2@estimate, 0.602653382349172, tolerance = 1e-10)
  expect_equal(res2@ci_lower, 0.565624143374210, tolerance = 1e-7)
  expect_equal(res2@ci_upper, 0.640958329653411, tolerance = 1e-7)
})

test_that("an SEM-sourced extract with a numeric covariate is unchanged from v0.6.0", {
  skip_on_cran()
  skip_if_not_installed("lavaan")
  # lavaan extracts name covariate paths `m~z` and carry no intercepts, so only
  # the treatment and mediator paths are compared with the refit. Values
  # recorded from the unmodified v0.6.0 code (7 digits printed).
  d <- parity_generate_covariates()
  fit <- lavaan::sem("m ~ x + z\n y ~ x + m + z", data = d)
  ex <- medfit::extract_mediation(fit,
    treatment = "x", mediator = "m", outcome = "y", data = d
  )
  # lavaan extracts are not refit-checked (#209); pmed() says so once.
  expect_warning(res <- pmed(ex, method = "mbco"), "could not check this extract")
  expect_equal(c(res@estimate, res@ci_lower, res@ci_upper),
    c(0.6050797, 0.5688375, 0.6427410),
    tolerance = 1e-6
  )
})

test_that("parallel MBCO with a factor covariate stops rather than guess", {
  # The parallel path has no fitted design to draw on; its reproduction check
  # (.pmed_parallel_require_reproducible) refuses what it cannot rebuild.
  d <- parity_generate_covariates()
  set.seed(3)
  d$m2 <- 0.3 * d$x + stats::rnorm(nrow(d))
  ex <- medfit::extract_mediation(
    object = stats::lm(m ~ x + g3, d),
    model_y = stats::lm(y ~ x + m + m2 + g3, d),
    treatment = "x", mediator = c("m", "m2"),
    mediator_models = list(stats::lm(m2 ~ x + g3, d)),
    structure = "parallel", data = d
  )
  expect_error(pmed(ex, method = "mbco"), "Cannot rebuild the parallel models")
  # Unrelated numeric columns named like the dummies must not be picked up.
  set.seed(4)
  d$g3B <- stats::rnorm(nrow(d))
  d$g3C <- stats::rnorm(nrow(d))
  ex_junk <- medfit::extract_mediation(
    object = stats::lm(m ~ x + g3, d),
    model_y = stats::lm(y ~ x + m + m2 + g3, d),
    treatment = "x", mediator = c("m", "m2"),
    mediator_models = list(stats::lm(m2 ~ x + g3, d)),
    structure = "parallel", data = d
  )
  expect_error(pmed(ex_junk, method = "mbco"), "does not reproduce")
})

test_that("weights that leave the coefficients unchanged still stop, through the residual SD", {
  d <- parity_generate_covariates()
  ex_ok <- medfit::extract_mediation(
    stats::lm(m ~ x, d), model_y = stats::lm(y ~ x + m, d),
    treatment = "x", mediator = "m", data = d
  )
  expect_no_error(probmed:::.mbco_prep(ex_ok, 0, 1))
  # Weights constant within each treatment group: the weighted slope and
  # intercept of m ~ x equal the OLS ones, so the coefficient check passes, but
  # the extract's residual SD is the weighted one.
  w <- ifelse(d$x == 1, 3, 1)
  ex_m <- medfit::extract_mediation(
    stats::lm(m ~ x, d, weights = w), model_y = stats::lm(y ~ x + m, d),
    treatment = "x", mediator = "m", data = d
  )
  expect_equal(ex_m@estimates[["m_x"]], ex_ok@estimates[["m_x"]], tolerance = 1e-10)
  expect_error(pmed(ex_m, method = "mbco"), "mediator model.*residual SD")
  # A constant weight leaves every Y coefficient unchanged and scales its SD.
  ex_y <- medfit::extract_mediation(
    stats::lm(m ~ x, d), model_y = stats::lm(y ~ x + m, d, weights = rep(4, nrow(d))),
    treatment = "x", mediator = "m", data = d
  )
  expect_equal(ex_y@estimates[["y_m"]], ex_ok@estimates[["y_m"]], tolerance = 1e-10)
  expect_error(pmed(ex_y, method = "mbco"), "outcome model.*residual SD")
})

test_that("the residual SD check accepts the ML and OLS conventions and shifted or scaled data", {
  skip_if_not_installed("lavaan")
  d <- parity_generate_covariates()
  d$ms <- 10 + 3 * d$m
  d$ys <- -5 + 2 * d$y
  for (v in list(c("m", "y"), c("ms", "ys"))) {
    fit <- lavaan::sem(
      sprintf("%s ~ x + z\n %s ~ x + %s + z", v[1], v[2], v[1]), data = d
    )
    ex <- medfit::extract_mediation(fit,
      treatment = "x", mediator = v[1], outcome = v[2], data = d
    )
    expect_no_error(probmed:::.mbco_prep(ex, 0, 1))
  }
})

test_that("the coefficient check separates a 1e-4 relative difference from 1e-9", {
  d <- parity_generate_covariates()
  ex <- medfit::extract_mediation(
    stats::lm(m ~ x + z, d), model_y = stats::lm(y ~ x + m + z, d),
    treatment = "x", mediator = "m", data = d
  )
  nudge <- function(rel) {
    out <- ex
    out@estimates[["m_x"]] <- out@estimates[["m_x"]] * (1 + rel)
    out
  }
  # Within the 1e-6 tolerance: accepted. Above it: refused (a 1e-2 tolerance
  # would let the second through).
  expect_no_error(probmed:::.mbco_prep(nudge(1e-9), 0, 1))
  expect_error(probmed:::.mbco_prep(nudge(1e-4), 0, 1), "does not reproduce.*`m_x`")
  expect_error(probmed:::.mbco_prep(nudge(-1e-4), 0, 1), "does not reproduce.*`m_x`")
})

test_that("lavaan fits reporting the n - 1 residual SD are accepted and match v0.6.0", {
  skip_if_not_installed("lavaan")
  # likelihood = "wishart", estimator = "GLS" and mimic = "EQS" report
  # sqrt(rss / (n - 1)), neither the ML nor the OLS divisor. Values recorded
  # from the unmodified v0.6.0 code (6af8153), n = 300.
  d <- parity_generate_covariates()
  model <- "m ~ x + z\n y ~ x + m + z"
  fits <- list(
    wishart = lavaan::sem(model, data = d, likelihood = "wishart"),
    gls = lavaan::sem(model, data = d, estimator = "GLS"),
    eqs = lavaan::sem(model, data = d, mimic = "EQS")
  )
  for (nm in names(fits)) {
    ex <- medfit::extract_mediation(fits[[nm]],
      treatment = "x", mediator = "m", outcome = "y", data = d
    )
    expect_warning(res <- pmed(ex, method = "mbco"), "could not check this extract")
    expect_equal(c(res@estimate, res@ci_lower, res@ci_upper),
      c(0.6050797, 0.5688375, 0.6427410),
      tolerance = 1e-6, label = nm
    )
  }
})

# lm extract with its residual SD replaced; `side` is "m" or "y".
with_sigma <- function(ex, side, sigma) {
  if (side == "m") ex@sigma_m <- sigma else ex@sigma_y <- sigma
  ex
}

test_that("the residual SD tolerance is relative 1e-3 and the band is [rss/n, rss/(n - p)]", {
  d <- parity_generate_covariates()
  ex <- medfit::extract_mediation(
    stats::lm(m ~ x + z, d), model_y = stats::lm(y ~ x + m + z, d),
    treatment = "x", mediator = "m", data = d
  )
  n <- nrow(d)
  for (side in c("m", "y")) {
    fit <- if (side == "m") stats::lm(m ~ x + z, d) else stats::lm(y ~ x + m + z, d)
    rss <- stats::deviance(fit)
    p <- length(stats::coef(fit))
    lo <- rss / n
    hi <- rss / (n - p)
    ols <- sqrt(hi)
    side_name <- if (side == "m") "mediator" else "outcome"
    ok <- function(sigma) expect_no_error(probmed:::.mbco_prep(with_sigma(ex, side, sigma), 0, 1))
    bad <- function(sigma) {
      expect_error(
        probmed:::.mbco_prep(with_sigma(ex, side, sigma), 0, 1),
        paste0(side_name, " model.*residual SD")
      )
    }
    ok(ols * (1 + 1e-4))
    ok(ols * (1 - 1e-4))
    bad(ols * (1 + 1e-2))
    # Edges of the band, on the variance scale, just inside and just outside.
    ok(sqrt(lo * (1 - 5e-4)))
    bad(sqrt(lo * (1 - 2e-3)))
    ok(sqrt(hi * (1 + 5e-4)))
    bad(sqrt(hi * (1 + 2e-3)))
    # The n - 1 divisor lies inside the band.
    ok(sqrt(rss / (n - 1)))
  }
})

test_that("an extract without a residual SD gets its own message", {
  d <- parity_generate_covariates()
  ex <- medfit::extract_mediation(
    stats::lm(m ~ x + z, d), model_y = stats::lm(y ~ x + m + z, d),
    treatment = "x", mediator = "m", data = d
  )
  expect_error(
    probmed:::.mbco_prep(with_sigma(ex, "m", NULL), 0, 1),
    "carries no residual SD for the mediator model"
  )
  expect_error(
    probmed:::.mbco_prep(with_sigma(ex, "y", NULL), 0, 1),
    "carries no residual SD for the outcome model"
  )
})

test_that("a numerically collinear covariate stops instead of being dropped silently", {
  # v0.6.0 refit with lm(), which drops a column aliased within 1e-7, and
  # returned an interval; the extract's glm fit keeps the column. Measured over
  # 30 seeds (n = 250): v0.6.0 returned an interval every time at perturbation
  # sd 1e-8, 3e-8 and 1e-7; this version stops 30/30 at 1e-8 and 3e-8.
  set.seed(1)
  n <- 250
  d <- data.frame(x = stats::rbinom(n, 1, 0.5), z = stats::rnorm(n))
  d$m <- 0.6 * d$x + 0.3 * d$z + stats::rnorm(n)
  d$y <- 0.5 * d$m + 0.2 * d$x + stats::rnorm(n)
  d$c <- d$z + stats::rnorm(n, sd = 1e-8)
  expect_error(
    fit_mbco_cov(d, y ~ x + m + z + c, m ~ x + z + c),
    "rebuilt mediator design is rank deficient"
  )
})
