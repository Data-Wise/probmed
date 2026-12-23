# Refit check for parallel extracts under every method (GitHub #218).

p218_methods <- c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco")

p218_data <- function(n = 300) {
  set.seed(3)
  d <- data.frame(X = stats::rbinom(n, 1, 0.5), C = stats::rnorm(n))
  d$M <- 0.5 * d$X + stats::rnorm(n)
  d$M2 <- 0.4 * d$X + stats::rnorm(n)
  d$Y <- 0.4 * d$M + 0.3 * d$M2 + 0.2 * d$X + stats::rnorm(n)
  d$w <- stats::runif(n, 0.2, 3)
  d$wx <- ifelse(d$X == 1, 3, 1)
  d$G <- factor(rep(c("a", "b", "c"), length.out = n))
  d
}

p218_extract <- function(m1, m2, y, data) {
  medfit::extract_mediation(
    m1, model_y = y, treatment = "X", mediator = c("M", "M2"),
    mediator_models = list(m2), structure = "parallel", data = data
  )
}

p218_run <- function(ex, method, seed = 1) {
  pmed(ex, method = method, n_boot = 20, seed = seed)
}

test_that("the refitting methods name the plug-in only for a fit it accepts (#218)", {
  d <- p218_data()
  ex <- p218_extract(stats::lm(M ~ 0 + X, d), stats::lm(M2 ~ 0 + X, d),
                     stats::lm(Y ~ 0 + X + M + M2, d), d)
  expect_error(p218_run(ex, "mbco"), "Use method = \"plugin\"", fixed = TRUE)
})

# Messages of the warnings that concern the refit check.
p218_warnings <- function(expr) {
  msgs <- character(0)
  value <- withCallingHandlers(expr, warning = function(w) {
    msgs <<- c(msgs, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  list(value = value, refit = grep("could not check this parallel extract", msgs, value = TRUE))
}

test_that("a weighted parallel extract stops under every method (#218)", {
  d <- p218_data()
  m1 <- stats::lm(M ~ X + C, d)
  m2 <- stats::lm(M2 ~ X + C, d)
  y <- stats::lm(Y ~ X + M + M2 + C, d)
  cases <- list(
    outcome = p218_extract(m1, m2, stats::lm(Y ~ X + M + M2 + C, d, weights = w), d),
    first = p218_extract(stats::lm(M ~ X + C, d, weights = w), m2, y, d),
    second = p218_extract(m1, stats::lm(M2 ~ X + C, d, weights = w), y, d)
  )
  for (nm in names(cases)) for (m in p218_methods) {
    expect_error(p218_run(cases[[nm]], m), "does not reproduce", info = paste(nm, m))
  }
  # The message must not send the user to methods or interfaces that cannot help.
  for (m in p218_methods) {
    msg <- tryCatch(p218_run(cases$outcome, m), error = conditionMessage)
    expect_no_match(msg, "formula interface", info = m)
    expect_no_match(msg, "method = \"plugin\"", fixed = TRUE, info = m)
  }
})

test_that("weights that change only a residual SD, or sit beside a factor, stop (#218)", {
  d <- p218_data()
  m2 <- stats::lm(M2 ~ X, d)
  y <- stats::lm(Y ~ X + M + M2, d)
  grp <- p218_extract(stats::lm(M ~ X, d, weights = wx), m2, y, d)
  expect_equal(grp@a_paths[1], unname(stats::coef(stats::lm(M ~ X, d))["X"]))
  fac <- p218_extract(stats::lm(M ~ X + G, d), stats::lm(M2 ~ X + G, d),
                      stats::lm(Y ~ X + M + M2 + G, d, weights = w), d)
  for (m in c("plugin", "parametric_bootstrap")) {
    expect_error(p218_run(grp, m), "residual SD", info = m)
    expect_error(p218_run(fac, m), "does not reproduce", info = m)
  }
})

test_that("unweighted parallel extracts are verified and run without a refit warning (#218)", {
  d <- p218_data()
  plain <- p218_extract(stats::lm(M ~ X + C, d), stats::lm(M2 ~ X + C, d),
                        stats::lm(Y ~ X + M + M2 + C, d), d)
  for (m in p218_methods) {
    res <- p218_warnings(p218_run(plain, m))
    expect_length(res$refit, 0L)
    expect_true(res$value@diagnostics$refit_verified, info = m)
    expect_true(is.na(res$value@diagnostics$refit_reason), info = m)
    # The residual-correlation diagnostic is still recorded.
    expect_true(res$value@diagnostics$parallel$residual_correlation_checked, info = m)
  }
  others <- list(
    factor = p218_extract(stats::lm(M ~ X + G, d), stats::lm(M2 ~ X + G, d),
                          stats::lm(Y ~ X + M + M2 + G, d), d),
    no_intercept = p218_extract(stats::lm(M ~ 0 + X, d), stats::lm(M2 ~ 0 + X, d),
                                stats::lm(Y ~ 0 + X + M + M2, d), d)
  )
  for (nm in names(others)) for (m in c("plugin", "parametric_bootstrap")) {
    res <- p218_warnings(p218_run(others[[nm]], m))
    expect_length(res$refit, 0L)
    expect_true(res$value@diagnostics$refit_verified, info = paste(nm, m))
  }
})

test_that("a parallel extract that cannot be checked warns once and records why (#218)", {
  d <- p218_data()
  no_data <- p218_extract(stats::lm(M ~ X, d), stats::lm(M2 ~ X, d),
                          stats::lm(Y ~ X + M + M2, d), d)
  no_data@data <- NULL
  poly <- p218_extract(stats::lm(M ~ X + poly(C, 2), d), stats::lm(M2 ~ X + poly(C, 2), d),
                       stats::lm(Y ~ X + M + M2 + poly(C, 2), d), d)
  for (m in c("plugin", "parametric_bootstrap")) {
    for (ex in list(no_data, poly)) {
      res <- p218_warnings(p218_run(ex, m))
      expect_length(res$refit, 1L)
      expect_true(is.na(res$value@diagnostics$refit_verified), info = m)
      expect_type(res$value@diagnostics$refit_reason, "character")
      expect_false(is.na(res$value@diagnostics$refit_reason), info = m)
      # There is no formula interface for parallel mediators.
      expect_no_match(res$refit, "formula interface", info = m)
      expect_no_match(res$value@diagnostics$refit_reason, "formula interface", info = m)
    }
  }
})

test_that("a lavaan parallel extract warns once under every method (#218)", {
  skip_if_not_installed("lavaan")
  d <- generate_parallel_data(n = 200, seed = 3)
  ml <- extract_parallel_lavaan(d)
  for (m in p218_methods) {
    res <- p218_warnings(p218_run(ml, m))
    expect_length(res$refit, 1L)
    expect_match(res$refit, "lavaan", info = m)
    expect_true(is.na(res$value@diagnostics$refit_verified), info = m)
  }
  # GLS keeps running where no refit is made (the refitting methods may stop).
  gls <- extract_parallel_lavaan(d, estimator = "GLS")
  for (m in c("plugin", "parametric_bootstrap")) {
    expect_length(p218_warnings(p218_run(gls, m))$refit, 1L)
  }
})

test_that("an edited parallel extract stops (#218)", {
  d <- p218_data()
  ex <- p218_extract(stats::lm(M ~ X, d), stats::lm(M2 ~ X, d),
                     stats::lm(Y ~ X + M + M2, d), d)
  slot <- ex
  slot@b_paths[2] <- 2 * slot@b_paths[2]
  a_slot <- ex
  a_slot@a_paths[2] <- 3 * a_slot@a_paths[2]
  alias <- ex
  alias@estimates["b2"] <- 2 * alias@estimates["b2"]
  alias_v <- ex
  alias_v@vcov["b2", "b2"] <- 4 * alias_v@vcov["b2", "b2"]
  cprime <- ex
  cprime@c_prime <- 9
  for (m in c("plugin", "parametric_bootstrap")) {
    expect_error(p218_run(slot, m), "slot differs", info = m)
    expect_error(p218_run(a_slot, m), "`a_path` slot differs", info = m)
    expect_error(p218_run(alias, m), "`b2`", info = m)
    expect_error(p218_run(alias_v, m), "covariance", info = m)
    expect_error(p218_run(cprime, m), "`c_prime` slot differs", info = m)
  }
})

test_that("parallel models fitted to different rows stop (#218)", {
  d <- p218_data()
  d$M[1:12] <- NA
  fit <- function(dat) suppressWarnings(p218_extract(
    stats::lm(M ~ X, dat), stats::lm(M2 ~ X, dat), stats::lm(Y ~ X + M + M2, dat), dat))
  expect_error(p218_run(fit(d), "plugin"), "different rows")
  # The remedy the message gives works.
  expect_true(p218_run(fit(stats::na.omit(d)), "plugin")@diagnostics$refit_verified)
})

test_that("the alias covariance is compared element by element (#218)", {
  # One large-scale mediator must not hide an edited variance of a small-scale one.
  d <- p218_data()
  d$M <- 5e4 + 2e4 * d$M
  ex <- p218_extract(stats::lm(M ~ X, d), stats::lm(M2 ~ X, d),
                     stats::lm(Y ~ X + M + M2, d), d)
  expect_true(p218_run(ex, "parametric_bootstrap")@diagnostics$refit_verified)
  small <- ex
  small@vcov["b1", "b1"] <- 100 * small@vcov["b1", "b1"]
  off <- ex
  off@vcov["b1", "b2"] <- off@vcov["b2", "b1"] <- off@vcov["b1", "b2"] / 2 +
    0.1 * sqrt(off@vcov["b1", "b1"] * off@vcov["b2", "b2"])
  for (m in c("plugin", "parametric_bootstrap")) {
    expect_error(p218_run(small, m), "covariance", info = m)
    expect_error(p218_run(off, m), "covariance", info = m)
  }
})

test_that("an extract without the equation coefficients is unverified, not an R error (#218)", {
  d <- p218_data()
  ex <- p218_extract(stats::lm(M ~ X, d), stats::lm(M2 ~ X, d),
                     stats::lm(Y ~ X + M + M2, d), d)
  keep <- c("a1", "a2", "b1", "b2")
  bare <- ex
  S7::props(bare) <- list(estimates = ex@estimates[keep], vcov = ex@vcov[keep, keep])
  no_names <- ex
  no_names@vcov <- unname(ex@vcov)
  for (m in p218_methods) {
    res <- p218_warnings(p218_run(bare, m))
    expect_length(res$refit, 1L)
    expect_true(is.na(res$value@diagnostics$refit_verified), info = m)
  }
  for (m in c("plugin", "mbco")) {
    res <- p218_warnings(p218_run(no_names, m))
    expect_length(res$refit, 1L)
  }
})

test_that("a mismatch outranks an equation that cannot be checked, and is named (#218)", {
  d <- p218_data()
  ex <- p218_extract(stats::lm(M ~ X + poly(C, 2), d), stats::lm(M2 ~ X, d, weights = w),
                     stats::lm(Y ~ X + M + M2, d), d)
  expect_error(p218_run(ex, "plugin"), "mediator `M2`", fixed = TRUE)
})

test_that("a call that stops does not first warn about the refit check (#218)", {
  skip_if_not_installed("lavaan")
  # Unverifiable (lavaan), and without `a1`: the stop comes from the bootstrap, after the check.
  ex <- extract_parallel_lavaan(generate_parallel_data(n = 40, seed = 3))
  keep <- setdiff(names(ex@estimates), "a1")
  S7::props(ex) <- list(estimates = ex@estimates[keep], vcov = ex@vcov[keep, keep])
  msgs <- character(0)
  withCallingHandlers(
    expect_error(p218_run(ex, "parametric_bootstrap"), "structural coefficients not found"),
    warning = function(w) {
      msgs <<- c(msgs, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  expect_length(grep("could not check this parallel extract", msgs), 0L)
})

test_that("hand-built extracts with missing pieces run unverified or verified, never as an R error (#218)", {
  d <- p218_data()
  ex <- p218_extract(stats::lm(M ~ X, d), stats::lm(M2 ~ X, d),
                     stats::lm(Y ~ X + M + M2, d), d)
  want <- p218_run(ex, "plugin")@estimate
  # The sample size plays no part in the comparison.
  no_n <- ex
  S7::props(no_n) <- list(n_obs = NA_integer_, converged = logical(0))
  res <- p218_warnings(p218_run(no_n, "plugin"))
  expect_equal(res$value@estimate, want)
  expect_true(res$value@diagnostics$refit_verified)
  expect_length(res$refit, 0L)

  no_names <- ex
  no_names@estimates <- unname(ex@estimates)
  rows_only <- ex
  rows_only@vcov <- `dimnames<-`(ex@vcov, list(rownames(ex@vcov), NULL))
  na_cov <- ex
  i <- c("a1", "m1_X")
  na_cov@vcov[i, ] <- NA_real_
  na_cov@vcov[, i] <- NA_real_
  no_preds <- ex
  no_preds@outcome_predictors <- character(0)
  no_source <- ex
  no_source@source_package <- NA_character_
  odd_preds <- ex
  odd_preds@mediator_predictors <- list(1, 2)
  no_rows <- ex
  no_rows@data <- d[0, ]
  for (bad in list(no_names, rows_only, na_cov, no_preds, no_source, odd_preds, no_rows)) {
    res <- p218_warnings(p218_run(bad, "plugin"))
    expect_equal(res$value@estimate, want)
    expect_true(is.na(res$value@diagnostics$refit_verified))
    expect_length(res$refit, 1L)
  }

  # Missing in only one of the two copies is an edit, and so is a changed finite element
  # beside a missing one.
  one_na <- ex
  one_na@vcov["a1", "a1"] <- NA_real_
  expect_error(p218_run(one_na, "plugin"), "covariance")
  na_cov@vcov["b2", "b2"] <- 4 * na_cov@vcov["b2", "b2"]
  expect_error(p218_run(na_cov, "plugin"), "covariance")
  # Missing covariances do not hide weights.
  wt <- p218_extract(stats::lm(M ~ X, d), stats::lm(M2 ~ X, d, weights = w),
                     stats::lm(Y ~ X + M + M2, d), d)
  wt@vcov[i, ] <- NA_real_
  wt@vcov[, i] <- NA_real_
  expect_error(p218_run(wt, "plugin"), "mediator `M2`", fixed = TRUE)
})

test_that("the refit check names an empty data set and a missing path (#218)", {
  d <- p218_data()
  ex <- p218_extract(stats::lm(M ~ X, d), stats::lm(M2 ~ X, d),
                     stats::lm(Y ~ X + M + M2, d), d)
  ex@data <- d[0, ]
  expect_match(.parallel_refit_agreement(ex)$reason, "stores no data")
  d$M2 <- 2 * d$X
  ex <- p218_extract(stats::lm(M ~ X, d), suppressWarnings(stats::lm(M2 ~ X, d)),
                     stats::lm(Y ~ X + M + M2, d), d)
  expect_error(p218_run(ex, "plugin"), "`b2` estimate is missing (collinear", fixed = TRUE)
})

test_that("a transformed response stops with its cause and a remedy that works (#218)", {
  d <- p218_data()
  d$income <- exp(d$Y)
  d$log_income <- log(d$income)
  m1 <- stats::lm(M ~ X, d)
  m2 <- stats::lm(M2 ~ X, d)
  ex <- p218_extract(m1, m2, stats::lm(log(income) ~ X + M + M2, d), d)
  for (m in c("plugin", "parametric_bootstrap")) {
    msg <- tryCatch(p218_run(ex, m), error = conditionMessage)
    expect_match(msg, "transformed response such as log(Y)", fixed = TRUE, info = m)
    expect_match(msg, "own column of `data`", fixed = TRUE, info = m)
  }
  stored <- p218_extract(m1, m2, stats::lm(log_income ~ X + M + M2, d), d)
  expect_true(p218_run(stored, "plugin")@diagnostics$refit_verified)
})

test_that("coefficients lm() left out of a parallel fit are unchecked, not a mismatch (#218)", {
  # lm() drops the last cubic term (tolerance 1e-7); the refit (1e-11) estimates it.
  d <- p218_data()
  d$year <- rep_len(2000:2020, nrow(d))
  fy <- stats::lm(Y ~ X + M + M2 + year + I(year^2) + I(year^3), d)
  expect_true(anyNA(stats::coef(fy)))
  ex <- p218_extract(stats::lm(M ~ X, d), stats::lm(M2 ~ X, d), fy, d)
  chk <- .parallel_refit_agreement(ex)
  expect_identical(chk$status, NA)
  expect_match(chk$reason, "aliased")
})
