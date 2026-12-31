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
  extract_unrecorded(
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
  independent <- p218_run(ex, "plugin")@diagnostics$parallel$estimate_independent_residuals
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
    # Without usable data or predictors the residual correlation is unknown.
    known <- identical(res$value@diagnostics$parallel$residual_covariance, "data")
    expect_equal(res$value@estimate, if (known) want else independent)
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

# Terms the joint closed form cannot represent.

p218_terms_data <- function(n = 300) {
  set.seed(8)
  d <- data.frame(X = stats::rnorm(n), C = stats::rnorm(n))
  d$G <- rep(c("a", "-X", "b (M)"), length.out = n)
  d$`X-lag` <- stats::rnorm(n)
  d$M <- 0.5 * d$X + stats::rnorm(n)
  d$M2 <- 0.4 * d$X + stats::rnorm(n)
  d$Y <- 0.4 * d$M + 0.3 * d$M2 + 0.2 * d$X + stats::rnorm(n)
  d
}

test_that("a transformed treatment or mediator term stops a parallel extract", {
  d <- p218_terms_data()
  m1 <- stats::lm(M ~ X, d)
  m2 <- stats::lm(M2 ~ X, d)
  y <- stats::lm(Y ~ X + M + M2, d)
  first <- c("I(X^2)", "exp(X)", "I(X > 1)", "cut(X, 3)", "poly(X, 2)")
  cases <- lapply(first, function(term) {
    p218_extract(stats::lm(stats::reformulate(c("X", term), "M"), d), m2, y, d)
  })
  names(cases) <- first
  cases$second <- p218_extract(m1, stats::lm(M2 ~ X + I(X^2), d), y, d)
  for (term in c("I(M^2)", "exp(M2)", "I(M > 0)", "cut(M, 3)")) {
    cases[[paste("outcome", term)]] <- p218_extract(
      m1, m2, stats::lm(stats::reformulate(c("X", "M", "M2", term), "Y"), d), d)
  }
  for (nm in names(cases)) for (m in p218_methods) {
    expect_error(p218_run(cases[[nm]], m), "does not support these terms in a parallel model", info = paste(nm, m))
  }
  expect_error(p218_run(cases[["I(X^2)"]], "plugin"), "`I(X^2)`", fixed = TRUE)
  # No stored data: the labels alone are enough.
  bare <- cases[["I(X > 1)"]]
  bare@data <- NULL
  expect_error(p218_run(bare, "plugin"), "does not support these terms in a parallel model")
})

test_that("a mediator in another mediator's model stops a parallel extract", {
  d <- p218_terms_data()
  y <- stats::lm(Y ~ X + M + M2, d)
  chain <- function() p218_extract(stats::lm(M ~ X + M2, d), stats::lm(M2 ~ X, d), y, d)
  if (medfit_stops_first()) {
    expect_error(chain(), "The mediators are not parallel")
  } else {
    ex <- chain()
    for (m in p218_methods) expect_error(p218_run(ex, m), "`M2` in the model of `M`", fixed = TRUE)
  }
})

test_that("terms that cancel or only resemble a transformation still run", {
  d <- p218_terms_data()
  m1 <- stats::lm(M ~ X, d)
  m2 <- stats::lm(M2 ~ X, d)
  # The treatment is held fixed in the outcome model, so any function of it cancels.
  ex <- p218_extract(m1, m2, stats::lm(Y ~ X + I(X^2) + M + M2, d), d)
  b <- stats::coef(stats::lm(Y ~ X + I(X^2) + M + M2, d))[c("M", "M2")]
  a <- c(stats::coef(m1)[["X"]], stats::coef(m2)[["X"]])
  s <- c(stats::sigma(m1), stats::sigma(m2))
  sy <- stats::sigma(stats::lm(Y ~ X + I(X^2) + M + M2, d))
  expect_equal(p218_run(ex, "plugin")@estimate,
               stats::pnorm(sum(a * b) / sqrt(2 * stats::var(drop(cbind(stats::resid(m1), stats::resid(m2)) %*% b)) *
                                                (nrow(d) - 1) / (nrow(d) - 2) + 2 * sy^2)))
  # A factor level or a column name that contains a variable name is a covariate.
  ex <- p218_extract(stats::lm(M ~ X + G + `X-lag` + log(abs(C)), d), m2,
                     stats::lm(Y ~ X + M + M2 + G, d), d)
  expect_s7_class(suppressWarnings(p218_run(ex, "plugin")), PmedResult)
})

test_that("a transformed term is found in interactions and logical terms", {
  d <- p218_terms_data()
  d$H <- rep(c("u", "v"), length.out = nrow(d))
  m1 <- stats::lm(M ~ X, d)
  m2 <- stats::lm(M2 ~ X, d)
  y <- stats::lm(Y ~ X + M + M2, d)
  for (f in list(M ~ X + (X > 0), M ~ X + factor(H):I(X^2), M ~ X + H * I(X^2),
                 M ~ X + factor(H):poly(X, 2), M ~ X + I(C > 0):I(X^2), M ~ X + cut(C, 3):I(X^2),
                 M ~ X + factor(X > 0))) {
    ex <- p218_extract(stats::lm(f, d), m2, y, d)
    for (m in p218_methods) {
      expect_error(p218_run(ex, m), "does not support these terms in a parallel model", info = deparse1(f))
    }
  }
  for (f in list(Y ~ X + M + M2 + (M > 0), Y ~ X + M + M2 + factor(H):I(M^2))) {
    ex <- p218_extract(m1, m2, stats::lm(f, d), d)
    expect_error(p218_run(ex, "plugin"), "in the outcome model", info = deparse1(f))
  }
})

test_that("a factor level that names a variable is not a transformed term", {
  d <- p218_terms_data()
  d$ph <- rep(c("post", "pre-X", "w:X", "a (M)"), length.out = nrow(d))
  m2 <- stats::lm(M2 ~ X, d)
  y <- stats::lm(Y ~ X + M + M2, d)
  for (f in list(M ~ X + ph, M ~ X + ph * C, M ~ X + ph:C, M ~ X + factor(ph) * C)) {
    fit <- stats::lm(f, d)
    ex <- p218_extract(fit, m2, y, d)
    a <- c(stats::coef(fit)[["X"]], stats::coef(m2)[["X"]])
    b <- stats::coef(y)[c("M", "M2")]
    s <- c(stats::sigma(fit), stats::sigma(m2))
    truth <- stats::pnorm(sum(a * b) / sqrt(2 * sum(b^2 * s^2) + 2 * stats::sigma(y)^2))
    run <- suppressWarnings(p218_run(ex, "plugin"))
    expect_equal(run@diagnostics$parallel$estimate_independent_residuals %||% run@estimate, truth, info = deparse1(f))
  }
  # Without stored data only the label is known.
  d$ph[d$ph == "w:X"] <- "post"
  for (f in list(M ~ X + ph, M ~ X + ph * C, M ~ X + factor(ph))) {
    ex <- p218_extract(stats::lm(f, d), m2, y, d)
    ex@data <- NULL
    expect_s7_class(suppressWarnings(p218_run(ex, "plugin")), PmedResult)
  }
})

test_that("a term lm() left out as aliased does not stop a parallel extract", {
  d <- p218_terms_data()
  m2 <- stats::lm(M2 ~ X, d)
  y <- stats::lm(Y ~ X + M + M2, d)
  ex <- p218_extract(stats::lm(M ~ X + I(2 * X), d), m2, y, d)
  plain <- p218_extract(stats::lm(M ~ X, d), m2, y, d)
  expect_equal(suppressWarnings(p218_run(ex, "plugin"))@estimate, p218_run(plain, "plugin")@estimate)
})

test_that(".coef_label_vars() separates the expression from the level", {
  none <- c("Gpre-X", "Ga (M)", "factor(G)(M)", "factor(G)-X", "factor(G)pre-X:C", "XTRUE", "Gpre X")
  for (lab in none) expect_false(any(c("X", "M") %in% .coef_label_vars(lab)), info = lab)
  some <- c("factor(X)-1", "factor(X)0.5", "cut(X, 3)(0.8,2.6]", "poly(X, 2)1", "X > 0TRUE", "C > XTRUE",
            "!XTRUE", "stats::poly(X, 2)1", "factor(H)u:I(X^2)", "I(X > 1)TRUE", "X:C", "C:X")
  for (lab in some) expect_true("X" %in% .coef_label_vars(lab), info = lab)
})

test_that("a colon inside a call does not split a label", {
  for (lab in c("cut(X, 0:3)(0,1]", "splines::bs(X, knots = 0:1)2", "factor(H)u:cut(X, 0:3)(0,1]")) {
    expect_true("X" %in% .coef_label_vars(lab), info = lab)
  }
})

test_that("a transformed term stops an extract made without the data argument", {
  # medfit then stores the first model's frame, with columns named `I(X^2)`, `X > 0` or `cut(X, 3)`.
  d <- p218_terms_data()
  d$H <- rep(c("u", "v"), length.out = nrow(d))
  d$ph <- rep(c("post", "pre-X"), length.out = nrow(d))
  m2 <- stats::lm(M2 ~ X, d)
  y <- stats::lm(Y ~ X + M + M2, d)
  for (f in list(M ~ X + I(X^2), M ~ X + exp(X), M ~ X + (X > 0), M ~ X + cut(X, 3), M ~ X + factor(X > 0),
                 M ~ X + poly(X, 2), M ~ X + factor(H):I(X^2))) {
    ex <- p218_extract(stats::lm(f, d), m2, y, NULL)
    for (m in p218_methods) {
      expect_error(p218_run(ex, m), "does not support these terms in a parallel model", info = deparse1(f))
    }
  }
  for (f in list(M ~ X + log(abs(C)) + factor(ph), M ~ X + ph * C, M ~ X + (C > 0))) {
    ex <- p218_extract(stats::lm(f, d), m2, y, NULL)
    expect_s7_class(suppressWarnings(p218_run(ex, "plugin")), PmedResult)
  }
})

test_that("a level of a factor made in the formula is not a transformed term", {
  d <- p218_terms_data()
  d$ph <- rep(c("z", "w:X", ">X", "a (M)", "-M"), length.out = nrow(d))
  m2 <- stats::lm(M2 ~ X, d)
  y <- stats::lm(Y ~ X + M + M2, d)
  for (f in list(M ~ X + factor(paste(ph)), M ~ X + droplevels(factor(ph)) * C, M ~ X + relevel(factor(ph), "z"),
                 M ~ X + factor(ph, levels = c("z", "w:X", ">X", "a (M)", "-M")))) {
    ex <- p218_extract(stats::lm(f, d), m2, y, d)
    expect_s7_class(suppressWarnings(p218_run(ex, "plugin")), PmedResult)
  }
  for (lab in c("log(C) > XTRUE", "log(C)/X > 0TRUE", "stats::ecdf(X)(X)", "!is.na(C) & X > 0TRUE")) {
    expect_true("X" %in% .coef_label_vars(lab), info = lab)
  }
  for (lab in c("factor(G)>X", "factor(G)-X", "droplevels(factor(G))(X)")) {
    expect_false("X" %in% .coef_label_vars(lab), info = lab)
  }
})

test_that("a transformed treatment is found when its coefficient is not a numeric column", {
  set.seed(1)
  n <- 240
  d <- data.frame(arm = rep(c("A", "B"), n / 2), age = stats::runif(n, 20, 60),
                  lev = factor(rep(c("ctl", "lo", "hi"), n / 3), levels = c("ctl", "lo", "hi")))
  d$armf <- factor(d$arm)
  d$tr <- d$arm == "B"
  d$x01 <- as.numeric(d$tr)
  d$dose <- stats::rexp(n) + 0.5
  d$`dose (mg)` <- d$dose
  d$M <- 0.4 * d$x01 + 0.03 * d$x01 * (d$age - 20) + 0.3 * d$dose + stats::rnorm(n)
  d$M2 <- 0.3 * d$x01 + stats::rnorm(n)
  d$Y <- 0.5 * d$M + 0.3 * d$M2 + stats::rnorm(n)
  run <- function(rhs, main, treatment, data = c("given", "omitted", "null"), rhs_y = main) {
    f <- function(y, x) stats::lm(stats::as.formula(paste(y, "~", x)), d)
    args <- list(f("M", rhs), model_y = f("Y", paste(rhs_y, "+ M + M2")), treatment = treatment,
                 mediator = c("M", "M2"), mediator_models = list(f("M2", main)), structure = "parallel")
    if (data == "given") args$data <- d
    extract <- do.call(medfit::extract_mediation, args)
    if (data == "null") extract@data <- NULL
    suppressWarnings(pmed(extract, method = "plugin"))
  }
  for (data in c("given", "omitted", "null")) {
    stops <- list(
      c("arm * age", "arm", "armB"), c("armf * age", "armf", "armfB"), c("age * tr", "tr", "trTRUE"),
      c("factor(x01) * age", "factor(x01)", "factor(x01)1"), c("lev * age", "lev", "levhi"),
      c("log(dose) + I(log(dose)^2)", "log(dose)", "log(dose)"),
      c("log(dose) + dose", "log(dose)", "log(dose)"),
      c("`dose (mg)` + I(`dose (mg)`^2)", "`dose (mg)`", "`dose (mg)`")
    )
    for (s in stops) {
      expect_error(run(s[1], s[2], s[3], data), "does not support these terms", info = paste(data, s[1]))
    }
    # The other levels of the treatment, and its interactions in the outcome model, do not matter.
    runs <- list(
      c("arm + age", "arm", "armB"), c("lev + age", "lev", "levhi"),
      c("factor(lev) + age", "factor(lev)", "factor(lev)hi"), c("tr + age", "tr", "trTRUE"),
      c("log(dose) + age", "log(dose)", "log(dose)"), c("arm + lev * age", "arm", "armB"),
      c("`dose (mg)` + age", "`dose (mg)`", "`dose (mg)`")
    )
    for (s in runs) {
      expect_true(is.finite(run(s[1], s[2], s[3], data)@estimate), info = paste(data, s[1]))
    }
    expect_true(is.finite(run("arm", "arm", "armB", data, rhs_y = "arm * age")@estimate), info = data)
  }
  # A term that uses the factor inside a call is found when the data name the factor.
  for (data in c("given", "omitted")) {
    expect_error(run("arm + I((arm == \"B\") * age)", "arm", "armB", data), "does not support these terms")
  }
  # The second column of a polynomial treatment is not another level.
  expect_error(run("poly(dose, 2)", "poly(dose, 2)", "poly(dose, 2)1", "given"), "does not support these terms")
})

test_that("the other levels of a treatment factor made in the formula do not stop", {
  set.seed(3)
  n <- 240
  d <- data.frame(lev = factor(rep(c("ctl", "lo", "hi"), n / 3), levels = c("ctl", "lo", "hi")),
                  age = stats::runif(n, 20, 60))
  d$o2 <- factor(rep(c("ctl", "trt"), n / 2), ordered = TRUE)
  d$M <- 0.5 * (d$lev == "hi") + 0.2 * (d$lev == "lo") + stats::rnorm(n)
  d$M2 <- 0.3 * (d$lev == "hi") + stats::rnorm(n)
  d$Y <- 0.5 * d$M + 0.3 * d$M2 + stats::rnorm(n)
  extract <- function(main, treatment, extra = NULL, data = "given") {
    f <- function(y, x) stats::lm(stats::as.formula(paste(y, "~", paste(x, collapse = " + "))), d)
    args <- list(f("M", c(main, extra)), model_y = f("Y", c(main, "M", "M2")), treatment = treatment,
                 mediator = c("M", "M2"), mediator_models = list(f("M2", main)), structure = "parallel")
    if (data != "omitted") args$data <- d
    out <- do.call(extract_unrecorded, args) # medfit's record has its own tests in `test-extract-stops.R`
    if (data == "null") out@data <- NULL
    out
  }
  plug <- function(ex) suppressWarnings(pmed(ex, method = "plugin"))@estimate
  closed <- function(ex) .pmed_parallel_closed(ex@a_paths, ex@b_paths, ex@sigma_mediators, ex@sigma_y, 1, .parallel_covariance(ex)$r)
  for (data in c("given", "omitted", "null")) {
    for (main in c("relevel(lev, \"lo\")", "stats::relevel(lev, \"lo\")", "droplevels(lev)", "as.character(lev)",
                   "base::factor(lev)", "C(lev)", "I(lev == \"hi\") + I(lev == \"lo\")",
                   "I(lev %in% \"hi\") + I(lev %in% \"lo\")",
                   "ifelse(lev == \"hi\", 1, 0) + ifelse(lev == \"lo\", 1, 0)",
                   "I(1 * (lev == \"hi\")) + I(1 * (lev == \"lo\"))")) {
      first <- sub(" [+] .*", "", main)
      treatment <- if (first == main) paste0(main, "hi") else first
      if (first != main && !grepl("ifelse|1 [*]", main)) treatment <- paste0(first, "TRUE")
      ex <- extract(main, treatment, data = data)
      expect_equal(plug(ex), closed(ex), info = paste(data, main))
      expect_error(plug(extract(main, treatment, "I((lev == \"hi\") * age)", data)), "does not support these terms",
                   info = paste(data, main))
    }
    # `!=` overlaps with the treatment's indicator.
    expect_error(plug(extract("I(lev == \"hi\") + I(lev != \"lo\")", "I(lev == \"hi\")TRUE", data = data)),
                 "does not support these terms", info = data)

    # An ordered treatment: `o2.L` is one contrast of the column `o2`.
    ex <- extract("o2", "o2.L", data = data)
    expect_equal(plug(ex), closed(ex), info = data)
    expect_error(plug(extract("o2", "o2.L", "I((o2 == \"trt\") * age)", data)), "does not support these terms",
                 info = data)
    for (main in c("o3", "ordered(lev)")) {
      d$o3 <- ordered(d$lev)
      expect_error(plug(extract(main, paste0(main, ".L"), data = data)), "ordered = FALSE", info = paste(data, main))
    }
  }
  # A column with its own contrasts has the labels `ct2` and `ct3`.
  d$ct <- d$lev
  stats::contrasts(d$ct) <- stats::contr.treatment(3)
  for (data in c("given", "omitted", "null")) {
    ex <- extract("ct", "ct2", data = data)
    expect_equal(plug(ex), closed(ex), info = data)
    expect_error(plug(extract("ct", "ct2", "I((ct == \"hi\") * age)")), "does not support these terms", info = data)
  }
  # A numeric column of that name is not a contrast.
  d$dose.L <- d$age
  expect_true(is.finite(plug(extract("dose.L", "dose.L"))))
})

test_that("a colon in a backticked name does not hide a transformed treatment", {
  d <- p218_terms_data()
  for (name in c("x:lag", "1:x", "x):lag", "x (lag)")) {
    d[[name]] <- d$X
    q <- paste0("`", name, "`")
    f <- function(y, ...) stats::lm(stats::as.formula(paste(y, "~", paste(c(q, ...), collapse = " + "))), d)
    ex <- extract_unrecorded(f("M", paste0("I(", q, "^2)")), model_y = f("Y", "M", "M2"), treatment = q,
                                    mediator = c("M", "M2"), mediator_models = list(f("M2")),
                                    structure = "parallel", data = d)
    for (m in p218_methods) expect_error(p218_run(ex, m), "does not support these terms", info = paste(name, m))
    ex@data <- NULL
    expect_error(p218_run(ex, "plugin"), "does not support these terms", info = name)
  }
  # A quotation mark in a level does not open a quotation.
  for (lab in c("Gdon't:X", "G5\":X", "Ga`b:X", "I(G == \"a)\"):X", "factor(G)don't:I(X^2)")) {
    expect_true("X" %in% .coef_label_vars(lab), info = lab)
  }
})

test_that("a covariate level that spells the treatment does not stop", {
  d <- p218_terms_data()
  d$site <- rep(c("b", "X", "w:X", "(X)", "-X"), length.out = nrow(d))
  m2 <- stats::lm(M2 ~ X, d)
  y <- stats::lm(Y ~ X + M + M2, d)
  for (rhs in c("site", "as.character(site)", "toupper(site)", "trimws(site)")) {
    ex <- p218_extract(stats::lm(stats::reformulate(c("X", rhs), "M"), d), m2, y, d)
    expect_s7_class(suppressWarnings(p218_run(ex, "plugin")), PmedResult)
  }
  # The label alone cannot tell the level from a term, so the message asks for the data.
  ex@data <- NULL
  expect_error(p218_run(ex, "plugin"), "pass `data` to extract_mediation()", fixed = TRUE)
})

test_that("dummies stored beside the treatment factor do not stop, in any column order", {
  set.seed(4)
  n <- 240
  d <- data.frame(arm = factor(rep(c("A", "B", "C"), n / 3)), age = stats::rnorm(n))
  d$M <- 0.5 * (d$arm == "B") + stats::rnorm(n)
  d$M2 <- 0.4 * (d$arm == "B") + stats::rnorm(n)
  d$Y <- 0.5 * d$M + 0.4 * d$M2 + stats::rnorm(n)
  dummies <- data.frame(armB = as.numeric(d$arm == "B"), armC = as.numeric(d$arm == "C"))
  value <- function(d, rhs = "arm + age") {
    f <- function(y, more = NULL) stats::lm(stats::as.formula(paste(c(paste(y, "~", rhs), more), collapse = " + ")), d)
    ex <- extract_unrecorded(f("M"), model_y = f("Y", c("M", "M2")), treatment = "armB",
                                    mediator = c("M", "M2"), mediator_models = list(f("M2")),
                                    structure = "parallel", data = d)
    suppressWarnings(pmed(ex, method = "plugin"))@estimate
  }
  expected <- value(d)
  for (all in list(cbind(dummies, d), cbind(d, dummies), cbind(dummies["armB"], d, dummies["armC"]))) {
    expect_equal(value(all), expected)
    expect_equal(value(all, "armB + armC + age"), expected)
    expect_error(value(all, "arm * age"), "does not support these terms")
  }
})

test_that("a treatment interaction is found from the label of the treatment itself", {
  set.seed(5)
  n <- 200
  d <- data.frame(hy = factor(rep(c("lo-dose", "hi-dose"), n / 2), levels = c("lo-dose", "hi-dose")),
                  ct = factor(rep(c("A", "B", "C", "A"), n / 4)), C = stats::rnorm(n))
  stats::contrasts(d$ct) <- "contr.sum"
  d$M <- d$C * (d$hy == "hi-dose") + stats::rnorm(n)
  d$M2 <- stats::rnorm(n)
  d$Y <- d$M + stats::rnorm(n)
  extract <- function(rhs, main, treatment) {
    f <- function(y, x) stats::lm(stats::as.formula(paste(y, "~", x)), d)
    extract_unrecorded(f("M", rhs), model_y = f("Y", paste(main, "+ M + M2")), treatment = treatment,
                              mediator = c("M", "M2"), mediator_models = list(f("M2", main)),
                              structure = "parallel", data = d)
  }
  for (rhs in c("hy * C", "C * hy", "C + hy + C:hy")) {
    ex <- extract(rhs, "hy + C", "hyhi-dose")
    expect_error(p218_run(ex, "plugin"), "does not support these terms", info = rhs)
    ex@data <- NULL
    expect_error(p218_run(ex, "plugin"), "does not support these terms", info = rhs)
  }
  # Contrasts set by name: `ct1` is a column of `ct`.
  expect_error(.parallel_terms_stop(extract("ct + C + I(ct == \"A\"):C", "ct + C", "ct1")),
               "does not support these terms")
  # Its coefficient is not a difference from a reference level (#247).
  expect_error(p218_run(extract("ct + C", "ct + C", "ct1"), "plugin"), "not the difference between an active and a reference level")
})
