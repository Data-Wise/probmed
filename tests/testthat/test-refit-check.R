# Refit agreement check for bare additive extracts (GitHub #209).
# Spec: tasks/SPEC-209-additive-refit-check-2026-12-21.md

rc_data <- function(n = 300, seed = 209) {
  set.seed(seed)
  d <- data.frame(X = stats::rbinom(n, 1, 0.5), C = stats::rnorm(n),
                  C2 = stats::rnorm(n),
                  F = factor(sample(c("a", "b", "c"), n, TRUE)),
                  L = stats::runif(n) > 0.5)
  d$M <- 0.5 * d$X + 0.3 * d$C + stats::rnorm(n)
  d$Y <- 0.4 * d$M + 0.2 * d$X + 0.3 * (d$F == "b") + stats::rnorm(n)
  d$Mb <- stats::rbinom(n, 1, stats::plogis(-0.2 + 0.8 * d$X + 0.3 * d$C))
  d$Yb <- stats::rbinom(n, 1, stats::plogis(-0.3 + 0.7 * d$M + 0.2 * d$X))
  d$w <- stats::runif(n, 0.5, 2)
  d
}

rc_extract <- function(fit_m, fit_y, data, mediator = "M", ...) {
  medfit::extract_mediation(fit_m, treatment = "X", mediator = mediator,
                            model_y = fit_y, data = data, ...)
}

rc_plugin <- function(ex) pmed(ex, method = "plugin", n_sim = 500, seed = 1)

test_that("the #209 reproduction stops: factor covariate plus an outcome offset", {
  d <- rc_data()
  ex <- rc_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + F + offset(0.5 * M), d), d)
  expect_error(rc_plugin(ex), "outcome model's refitted coefficients differ")
  expect_error(pmed(ex, method = "parametric_bootstrap", n_boot = 20, n_sim = 200, seed = 1),
               "GitHub #209")
})

test_that("weighted Gaussian fits stop, in either equation", {
  d <- rc_data()
  ex_y <- rc_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + C, d, weights = w), d)
  expect_error(rc_plugin(ex_y), "outcome model's refitted coefficients")
  # medfit no longer records mediator weights; the refit is the only check.
  ex_m <- rc_extract(stats::lm(M ~ X + C, d, weights = w), stats::lm(Y ~ X + M + C, d), d)
  expect_error(rc_plugin(ex_m), "mediator model's refitted coefficients")
})

test_that("constant Gaussian weights keep the coefficients and stop on the residual SD", {
  d <- rc_data()
  ex <- rc_extract(stats::lm(M ~ X + C, d, weights = rep(4, nrow(d))),
                   stats::lm(Y ~ X + M + C, d), d)
  expect_equal(ex@a_path, unname(stats::coef(stats::lm(M ~ X + C, d))["X"]), tolerance = 1e-10)
  expect_error(rc_plugin(ex), "mediator model's refitted residual SD")
})

test_that("a subset fit stops: the stored data are not the fitted rows", {
  d <- rc_data()
  ex <- rc_extract(stats::lm(M ~ X + C, d, subset = C > -1),
                   stats::lm(Y ~ X + M + C, d, subset = C > -1), d)
  expect_error(rc_plugin(ex), "`subset`")
})

test_that("a predictor named `(weights)` stops", {
  d <- rc_data()
  d[["(weights)"]] <- d$w
  ex <- rc_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + C, d), d)
  ex@outcome_predictors <- c(ex@outcome_predictors, "`(weights)`")
  expect_error(rc_plugin(ex), "named `\\(weights\\)`")
  # As lm() names it: the term was used as an offset, not a predictor.
  d[["(offset)"]] <- d$w
  ex_o <- rc_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + C + `(offset)`, d), d)
  expect_error(rc_plugin(ex_o), "named `\\(weights\\)` or `\\(offset\\)`")
})

test_that("valid Gaussian extracts pass silently and are verified", {
  d <- rc_data()
  cases <- list(
    covariate = list(M ~ X + C, Y ~ X + M + C),
    factor = list(M ~ X + C, Y ~ X + M + F),
    logical = list(M ~ X + L, Y ~ X + M + L),
    transformed = list(M ~ X + I(C^2), Y ~ X + M + log(abs(C) + 1)),
    product = list(M ~ X + C, Y ~ X + M + C + C2 + C:C2),
    no_covariate = list(M ~ X, Y ~ X + M)
  )
  for (nm in names(cases)) {
    ex <- rc_extract(stats::lm(cases[[nm]][[1]], d), stats::lm(cases[[nm]][[2]], d), d)
    expect_no_warning(res <- rc_plugin(ex))
    expect_true(isTRUE(res@diagnostics$refit_verified), label = nm)
  }
})

test_that("a valid extract's estimate is unchanged by the check", {
  d <- rc_data()
  ex <- rc_extract(stats::lm(M ~ X + F, d), stats::lm(Y ~ X + M + F, d), d)
  res <- rc_plugin(ex)
  ref <- pmed(Y ~ X + M + F, formula_m = M ~ X + F, data = d, treatment = "X",
              mediator = "M", method = "plugin", n_sim = 500, seed = 1)
  expect_identical(res@estimate, ref@estimate)
  expect_true(isTRUE(ref@diagnostics$refit_verified))
})

test_that("a robust Gaussian covariance stays allowed (not compared)", {
  d <- rc_data()
  ex <- rc_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + C, d), d,
                   vcov_fun = function(m) 1.5 * stats::vcov(m))
  expect_no_warning(res <- rc_plugin(ex))
  expect_true(isTRUE(res@diagnostics$refit_verified))
})

test_that("binary equations are refitted with their own family and link", {
  d <- rc_data()
  ok_m <- rc_extract(stats::glm(Mb ~ X + C, stats::binomial(), d),
                     stats::glm(Y ~ X + Mb + C, stats::gaussian(), d), d, mediator = "Mb")
  expect_no_warning(res <- rc_plugin(ok_m))
  expect_true(isTRUE(res@diagnostics$refit_verified))
  expect_true(isTRUE(res@diagnostics$refit_vcov_agrees))
  for (link in c("logit", "probit")) {
    ok_y <- rc_extract(stats::glm(M ~ X + C, stats::gaussian(), d),
                       stats::glm(Yb ~ X + M + C, stats::binomial(link), d), d)
    expect_no_warning(res <- rc_plugin(ok_y))
    expect_true(isTRUE(res@diagnostics$refit_verified), label = link)
  }
})

test_that("binary weights or an offset stop", {
  d <- rc_data()
  ex_w <- suppressWarnings(rc_extract(
    stats::glm(Mb ~ X + C, stats::binomial(), d, weights = w),
    stats::glm(Y ~ X + Mb + C, stats::gaussian(), d), d, mediator = "Mb"))
  expect_error(rc_plugin(ex_w), "mediator model's refitted coefficients")
  ex_o <- rc_extract(stats::glm(Mb ~ X + C + offset(0.3 * C), stats::binomial(), d),
                     stats::glm(Y ~ X + Mb + C, stats::gaussian(), d), d, mediator = "Mb")
  expect_error(rc_plugin(ex_o), "mediator model's refitted coefficients")
})

test_that("constant binary weights change only the covariance and warn (spec Q3)", {
  d <- rc_data()
  ex <- rc_extract(stats::glm(Mb ~ X + C, stats::binomial(), d, weights = rep(4, nrow(d))),
                   stats::glm(Y ~ X + Mb + C, stats::gaussian(), d), d, mediator = "Mb")
  expect_warning(res <- rc_plugin(ex), "covariance matrix of a binary equation")
  expect_true(isTRUE(res@diagnostics$refit_verified))
  expect_false(res@diagnostics$refit_vcov_agrees)
})

test_that("unverifiable extracts warn once and record NA (spec Q1)", {
  d <- rc_data()
  ex_poly <- rc_extract(stats::lm(M ~ X + poly(C, 2), d), stats::lm(Y ~ X + M + C, d), d)
  expect_warning(res <- rc_plugin(ex_poly), "could not check this extract")
  expect_true(is.na(res@diagnostics$refit_verified))
  expect_match(res@diagnostics$refit_reason, "cannot be rebuilt")
  ex_none <- rc_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + C, d), d)
  ex_none@data <- NULL
  expect_warning(rc_plugin(ex_none), "stores no data")
})

test_that("a raw column named like a factor dummy is not trusted as the design", {
  # Codex review: with F and an unrelated numeric `Fb` in the data, reading `Fb`
  # as the raw column can reproduce a fit with an offset. The check must not
  # verify such an extract.
  d <- rc_data()
  d$Fb <- as.numeric(d$F == "b") + d$M
  ex <- rc_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + F + offset(0.7 * M), d), d)
  expect_warning(res <- rc_plugin(ex), "could not check this extract")
  expect_false(isTRUE(res@diagnostics$refit_verified))
})

test_that("the warning comes after the computation, so a later stop is not preceded by it", {
  d <- rc_data()
  ex <- rc_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + C, d), d)
  ex@data <- NULL
  expect_no_warning(expect_error(pmed(ex, method = "mbco"), "data"))
})

test_that("an unverifiable equation does not hide a mismatch in the other (Codex review)", {
  d <- rc_data()
  ex <- rc_extract(stats::lm(M ~ X + poly(C, 2), d),
                   stats::lm(Y ~ X + M + C + offset(0.5 * M), d), d)
  expect_error(rc_plugin(ex), "outcome model's refitted coefficients")
})

test_that("edited path slots stop even when `@estimates` agree", {
  d <- rc_data()
  ex <- rc_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + C, d), d)
  ex@b_path <- ex@b_path + 0.3
  expect_error(rc_plugin(ex), "`b_path` slot differs")
})

test_that("a factor with stored non-default contrasts is unverifiable, not a mismatch", {
  d <- rc_data()
  stats::contrasts(d$F) <- 2 * stats::contr.treatment(3)
  colnames(attr(d$F, "contrasts")) <- c("b", "c")
  ex <- rc_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + F, d), d)
  expect_warning(res <- rc_plugin(ex), "non-default contrasts")
  expect_output(print(res), "Refit check: not run")
})

test_that("a raw `LTRUE` column next to a logical `L` keeps its 0.7.0 meaning", {
  d <- rc_data()
  d$LTRUE <- stats::rnorm(nrow(d))
  ex <- rc_extract(stats::glm(Mb ~ X + LTRUE, stats::binomial(), d),
                   stats::glm(Y ~ X + Mb + LTRUE, stats::gaussian(), d), d, mediator = "Mb")
  expect_no_error(res <- rc_plugin(ex))
  expect_true(isTRUE(res@diagnostics$refit_verified))
})

test_that("an edited `c_prime` slot stops (binary outcome; R6 review of #217)", {
  d <- rc_data()
  ex <- rc_extract(stats::lm(M ~ X + C, d), stats::glm(Yb ~ X + M, stats::binomial(), d), d)
  ex@c_prime <- ex@c_prime + 2
  expect_error(rc_plugin(ex), "`c_prime` slot differs")
  # The slots are exact copies of `@estimates`, so even a tiny edit stops: 5e-7
  # moves a binary outcome's linear predictor by 5 at a treatment level of 1e7.
  ex@c_prime <- ex@c_prime - 2 + 5e-7
  expect_error(rc_plugin(ex), "`c_prime` slot differs")
  ex@c_prime <- ex@c_prime - 5e-7
  ex@a_path <- ex@a_path + 5e-7
  expect_error(rc_plugin(ex), "`a_path` slot differs")
})

test_that("the check does not depend on the units of the data (R6 review of #217)", {
  d <- rc_data()
  d$wy <- ifelse(d$X > 0, 4, 1)
  base <- rc_plugin(rc_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + C, d), d))
  for (k in c(1e-7, 1e7)) {
    dk <- d
    dk$Y <- k * d$Y
    ok <- rc_plugin(rc_extract(stats::lm(M ~ X + C, dk), stats::lm(Y ~ X + M + C, dk), dk))
    expect_true(isTRUE(ok@diagnostics$refit_verified))
    expect_equal(ok@estimate, base@estimate, tolerance = 1e-8)
    expect_error(
      rc_plugin(rc_extract(stats::lm(M ~ X + C, dk),
                           stats::lm(Y ~ X + M + C, dk, weights = wy), dk)),
      "cannot use this extract"
    )
  }
})

test_that("fit arguments passed through `...` stop instead of being ignored (#228)", {
  set.seed(1)
  n <- 300
  d <- data.frame(X = rnorm(n))
  d$M <- 0.4 * d$X + rnorm(n)
  d$Y <- 0.3 * d$M + 0.2 * d$X + rnorm(n)
  d$w <- ifelse(d$X > 0, 4, 1)
  call_formula <- function(...) {
    pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M",
         method = "plugin", n_sim = 200L, seed = 1L, ...)
  }
  # The formula route stops for each name before fitting.
  expect_error(call_formula(weights = w), "`weights` is not an argument of pmed()",
               fixed = TRUE)
  expect_error(call_formula(offset = d$X), "`offset` is not an argument of pmed()",
               fixed = TRUE)
  expect_error(call_formula(subset = X > 0), "`subset` is not an argument of pmed()",
               fixed = TRUE)
  # The message says that weighted P_med is not supported and how to subset.
  expect_error(call_formula(weights = w), "weighted P_med is not supported", fixed = TRUE)
  # The argument is never evaluated: an unknown symbol still gives this stop.
  expect_error(call_formula(weights = no_such_object), "`weights` is not an argument",
               fixed = TRUE)
  # A bare additive extract, an X:M extract and a parallel extract stop too.
  ext <- extract_mediation(stats::lm(M ~ X, d), treatment = "X", mediator = "M",
                           model_y = stats::lm(Y ~ X + M, d), data = d)
  expect_error(pmed(ext, method = "plugin", n_sim = 200L, weights = d$w),
               "`weights` is not an argument", fixed = TRUE)
  dat <- xm_dgp(n = 400L)
  expect_error(pmed(xm_extract(dat), method = "plugin", n_sim = 200L, subset = 1:10),
               "`subset` is not an argument", fixed = TRUE)
  par <- extract_parallel(generate_parallel_data(n = 300))
  expect_error(pmed(par, method = "plugin", offset = 1), "`offset` is not an argument",
               fixed = TRUE)
  # Without these arguments the call is unchanged.
  expect_s3_class(call_formula(), "probmed::PmedResult")
})
