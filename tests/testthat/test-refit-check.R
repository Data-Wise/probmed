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
  extract_unrecorded(fit_m, treatment = "X", mediator = mediator,
                            model_y = fit_y, data = data, ...)
}

rc_plugin <- function(ex) pmed(ex, method = "plugin", seed = 1)

# medfit after 0.27.0 refuses an offset that names the treatment or the mediator
# (medfit #798). An offset computed beforehand as a column reaches this check on
# every medfit version, so these tests use `o`.
test_that("the #209 reproduction stops: factor covariate plus an outcome offset", {
  d <- rc_data()
  d$o <- 0.5 * d$M
  ex <- rc_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + F + offset(o), d), d)
  expect_error(rc_plugin(ex), "outcome model's refitted coefficients differ")
  expect_error(pmed(ex, method = "parametric_bootstrap", n_boot = 20, seed = 1),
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

test_that("a subset fit stops when the stored data are not the fitted rows", {
  d <- rc_data()
  ex <- rc_extract(stats::lm(M ~ X + C, d, subset = C > -1),
                   stats::lm(Y ~ X + M + C, d, subset = C > -1), d)
  if (medfit_stops_first()) {
    # The extract has the rows of the fit, so the result is that of these rows.
    rows <- d[d$C > -1, ]
    expect_identical(nrow(ex@data), nrow(rows))
    expect_equal(rc_plugin(ex)@estimate,
                 rc_plugin(rc_extract(stats::lm(M ~ X + C, rows), stats::lm(Y ~ X + M + C, rows), rows))@estimate)
  } else {
    expect_error(rc_plugin(ex), "`subset`")
  }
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
              mediator = "M", method = "plugin", seed = 1)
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

test_that("an offset that names the mediator or the treatment stops, in medfit or here", {
  d <- rc_data()
  fits <- list(
    list(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + C + offset(0.5 * M), d)),
    list(stats::lm(M ~ X + C + offset(0.5 * X), d), stats::lm(Y ~ X + M + C, d))
  )
  for (f in fits) {
    cnd <- expect_error(rc_plugin(rc_extract(f[[1]], f[[2]], d)))
    expect_true(inherits(cnd, "medfit_error_path_offset") ||
                  grepl("model's refitted coefficients differ", conditionMessage(cnd), fixed = TRUE))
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
  d$o <- 0.7 * d$M
  ex <- rc_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + F + offset(o), d), d)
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
  d$o <- 0.5 * d$M
  ex <- rc_extract(stats::lm(M ~ X + poly(C, 2), d),
                   stats::lm(Y ~ X + M + C + offset(o), d), d)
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
         method = "plugin", seed = 1L, ...)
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
  expect_error(pmed(ext, method = "plugin", weights = d$w),
               "`weights` is not an argument", fixed = TRUE)
  dat <- xm_dgp(n = 400L)
  expect_error(pmed(xm_extract(dat), method = "plugin", subset = 1:10),
               "`subset` is not an argument", fixed = TRUE)
  par <- extract_parallel(generate_parallel_data(n = 300))
  expect_error(pmed(par, method = "plugin", offset = 1), "`offset` is not an argument",
               fixed = TRUE)
  # Without these arguments the call is unchanged.
  expect_s3_class(call_formula(), "probmed::PmedResult")
})

# ---- Marked X:M extracts are checked too (#216) ----------------------------

xm216_data <- function() {
  set.seed(1)
  n <- 400
  d <- data.frame(X = rbinom(n, 1, 0.5), C = rnorm(n))
  d$M <- 0.5 * d$X + 0.3 * d$C + rnorm(n)
  d$Y <- 0.2 * d$X + 0.4 * d$M + 0.3 * d$X * d$M + 0.2 * d$C + rnorm(n)
  d$w <- ifelse(d$C > 0, 3, 1)
  d
}
xm216_formula <- function(d, method = "plugin", ...) {
  pmed(Y ~ X * M + C, formula_m = M ~ X + C, data = d, treatment = "X", mediator = "M",
       method = method, n_boot = 30L, seed = 1L, ...)
}
# A marked extract carrying the numbers of other fits: an honest transplant of
# the marker (and, if `design` is given, the saved design) onto those fits.
xm216_transplant <- function(base, fm, fy, data = base@data, design = NULL) {
  ex <- base
  cm <- stats::coef(fm)
  cy <- stats::coef(fy)
  names(cm) <- paste0("m_", names(cm))
  names(cy) <- paste0("y_", names(cy))
  est <- c(cm, cy)
  stopifnot(setequal(names(est), names(ex@estimates)))
  est <- est[names(ex@estimates)]
  V <- matrix(0, length(est), length(est), dimnames = list(names(est), names(est)))
  vm <- stats::vcov(fm)
  vy <- stats::vcov(fy)
  V[names(cm), names(cm)] <- vm
  V[names(cy), names(cy)] <- vy
  ex@data <- data
  ex@estimates <- est
  ex@vcov <- V
  ex@a_path <- unname(est[["m_X"]])
  ex@b_path <- unname(est[["y_M"]])
  ex@c_prime <- unname(est[["y_X"]])
  ex@sigma_m <- stats::sigma(fm)
  ex@sigma_y <- stats::sigma(fy)
  attr(ex, "probmed_design") <- design
  ex
}
refit_msg_216 <- "does not reproduce this extract"
methods_216 <- c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco",
                 "model_bootstrap")

test_that("an edited marked extract stops under every method (#216)", {
  skip_if_not_installed("nloptr")
  d <- xm216_data()
  ex <- xm216_formula(d)@source_extract
  est <- ex@estimates
  est["y_M"] <- 2 * est["y_M"]
  ex@estimates <- est
  for (m in methods_216) {
    expect_error(pmed(ex, method = m, n_boot = 30L, seed = 1L),
                 refit_msg_216, label = m)
  }
  # The unedited extract runs under every method and is verified.
  ok <- xm216_formula(d)@source_extract
  for (m in methods_216) {
    r <- pmed(ok, method = m, n_boot = 30L, seed = 1L)
    expect_true(isTRUE(r@diagnostics$refit_verified), label = m)
  }
})

test_that("a marker and saved design copied onto a weighted fit stop (#216)", {
  d <- xm216_data()
  r <- xm216_formula(d)
  base <- r@source_extract
  fm_w <- stats::lm(M ~ X + C, d, weights = w)
  fy_w <- stats::lm(Y ~ X * M + C, d, weights = w)
  # Positive control: the transplant of the unweighted fits passes.
  same <- xm216_transplant(base, stats::lm(M ~ X + C, d), stats::lm(Y ~ X * M + C, d),
                           design = attr(base, "probmed_design"))
  expect_true(isTRUE(pmed(same, method = "plugin", seed = 1L)@diagnostics$refit_verified))
  # Same data, weighted fits: the refit message, not "The data have changed".
  with_design <- xm216_transplant(base, fm_w, fy_w, design = attr(base, "probmed_design"))
  expect_error(pmed(with_design, method = "plugin"), refit_msg_216)
  no_design <- xm216_transplant(base, fm_w, fy_w)
  expect_error(pmed(no_design, method = "plugin"), refit_msg_216)
  # Outcome-only weights, which medfit does not record.
  fy_only <- xm216_transplant(base, stats::lm(M ~ X + C, d), fy_w)
  expect_error(pmed(fy_only, method = "nonparametric_bootstrap", n_boot = 30L, seed = 1L),
               refit_msg_216)
})

test_that("the strict check runs exactly once per call (#216)", {
  skip_if_not_installed("nloptr")
  d <- xm216_data()
  r <- xm216_formula(d)
  ix <- extract_unrecorded(stats::lm(M ~ X + C, d), treatment = "X", mediator = "M",
                                  model_y = stats::lm(Y ~ X * M + C, d), data = d)
  orig <- .refit_agreement
  n_strict <- 0L
  testthat::local_mocked_bindings(.refit_agreement = function(extract, strict = FALSE) {
    if (isTRUE(strict)) n_strict <<- n_strict + 1L
    orig(extract, strict = strict)
  })
  count <- function(expr) {
    n_strict <<- 0L
    force(expr)
    n_strict
  }
  expect_identical(count(xm216_formula(d)), 1L)
  expect_identical(count(pmed(ix, method = "plugin", seed = 1L)), 1L)
  expect_identical(count(pmed(r@source_extract, method = "plugin", seed = 1L)), 1L)
  expect_identical(count(pmed(r@source_extract, method = "mbco")), 1L)
})

test_that("untouched X:M results round-trip and record refit_verified (#216)", {
  d <- xm216_data()
  r <- xm216_formula(d)
  expect_true(isTRUE(r@diagnostics$refit_verified))
  rt <- pmed(r@source_extract, method = "plugin", seed = 1L)
  expect_true(isTRUE(rt@diagnostics$refit_verified))
  expect_identical(rt@estimate, r@estimate)
  ix <- extract_unrecorded(stats::lm(M ~ X + C, d), treatment = "X", mediator = "M",
                                  model_y = stats::lm(Y ~ X * M + C, d), data = d)
  ri <- pmed(ix, method = "plugin", seed = 1L)
  expect_true(isTRUE(ri@diagnostics$refit_verified))
  expect_true(isTRUE(pmed(ri@source_extract, method = "plugin",
                          seed = 1L)@diagnostics$refit_verified))
  # A formula fit without an intercept is accepted and round-trips on its saved design.
  r0 <- pmed(Y ~ 0 + X * M + C, formula_m = M ~ X + C, data = d, treatment = "X",
             mediator = "M", method = "plugin", seed = 1L)
  expect_true(isTRUE(r0@diagnostics$refit_verified))
  r0t <- pmed(r0@source_extract, method = "plugin", seed = 1L)
  expect_true(isTRUE(r0t@diagnostics$refit_verified))
  expect_identical(r0t@estimate, r0@estimate)
})

test_that("a marker on a non-Gaussian outcome model stops (#216)", {
  d <- xm216_data()
  base <- xm216_formula(d)@source_extract
  db <- d
  db$Y <- as.numeric(d$Y > stats::median(d$Y))
  fy_b <- stats::glm(Y ~ X * M + C, family = stats::binomial(), data = db)
  ex <- xm216_transplant(base, stats::lm(M ~ X + C, db), fy_b, data = db)
  ex@family_y <- stats::binomial()
  ex@sigma_y <- 1
  expect_error(pmed(ex, method = "plugin", seed = 1L),
               "only for a continuous Gaussian mediator and outcome", fixed = TRUE)
  # A binary mediator fitted with lm() has a Gaussian family but is not continuous.
  dm <- d
  dm$M <- as.numeric(d$M > 0)
  exm <- xm216_transplant(base, stats::lm(M ~ X + C, dm), stats::lm(Y ~ X * M + C, dm), data = dm)
  expect_error(pmed(exm, method = "plugin", seed = 1L),
               "only for a continuous Gaussian mediator and outcome", fixed = TRUE)
})

test_that("a formula response must be a column of the data (#216)", {
  d <- xm216_data()
  d$Yp <- exp(d$Y / 4)
  d$Mp <- exp(d$M / 4)
  call <- function(fy, fm) {
    pmed(fy, formula_m = fm, data = d, treatment = "X", mediator = "M",
         method = "nonparametric_bootstrap", n_boot = 30L, seed = 1L)
  }
  expect_error(call(log(Yp) ~ X * M + C, M ~ X + C),
               "needs the outcome (`log(Yp)`) as a column of `data`", fixed = TRUE)
  expect_error(call(log(Yp) ~ X + M + C, M ~ X + C),
               "needs the outcome (`log(Yp)`) as a column of `data`", fixed = TRUE)
  expect_error(call(Y ~ X + M + C, log(Mp) ~ X + C),
               "needs the mediator (`log(Mp)`) as a column of `data`", fixed = TRUE)
  expect_error(call(I(Y) ~ X + M + C, M ~ X + C), "needs the outcome (`I(Y)`)", fixed = TRUE)
  expect_error(call(d$Y ~ X + M + C, M ~ X + C), "needs the outcome (`d$Y`)", fixed = TRUE)
  # The same variable added to the data runs, also under a backticked name.
  d$lYp <- log(d$Yp)
  expect_s3_class(call(lYp ~ X * M + C, M ~ X + C), "probmed::PmedResult")
  d$`log y` <- d$lYp
  expect_s3_class(call(`log y` ~ X + M + C, M ~ X + C), "probmed::PmedResult")
})

# Checkpoint review of 0.7.2: the refit must judge rank as glm() does (tolerance
# 1e-11), or a full-rank but nearly collinear design that the formula interface
# fitted stops.
near_collinear_data <- function(n = 300) {
  set.seed(1)
  d <- data.frame(X = stats::rbinom(n, 1, 0.5), year = sample(2000:2020, n, TRUE))
  d$M <- 0.4 * d$X + stats::rnorm(n)
  d$Y <- 0.4 * d$M + 0.2 * d$X * d$M + stats::rnorm(n)
  d$yc <- d$year - 2010
  d$M_far <- 1e7 + d$M
  d
}

test_that("a nearly collinear full-rank X:M fit runs and is verified (#216)", {
  d <- near_collinear_data()
  # The premise: lm.fit()'s default tolerance calls this design rank deficient.
  D <- stats::model.matrix(~ X * M + year + I(year^2) + I(year^3), d)
  expect_lt(stats::lm.fit(D, d$Y)$rank, ncol(D))
  run <- function(f, m) {
    pmed(f, formula_m = M ~ X, data = d, treatment = "X", mediator = "M", method = m,
         n_boot = 20L, seed = 1L)
  }
  raw <- Y ~ X * M + year + I(year^2) + I(year^3)
  centered <- Y ~ X * M + yc + I(yc^2) + I(yc^3)
  for (m in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "model_bootstrap")) {
    r <- run(raw, m)
    expect_true(r@diagnostics$refit_verified, label = m)
    expect_true(is.finite(r@estimate), label = m)
  }
  # The same model with a centered cubic is well conditioned and is the reference.
  expect_equal(run(raw, "plugin")@estimate, run(centered, "plugin")@estimate, tolerance = 1e-6)
  far <- pmed(Y ~ X * M_far, formula_m = M_far ~ X, data = d, treatment = "X",
              mediator = "M_far", method = "plugin", seed = 1L)
  expect_true(far@diagnostics$refit_verified)
  near <- pmed(Y ~ X * M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M",
               method = "plugin", seed = 1L)
  expect_equal(far@estimate, near@estimate, tolerance = 1e-6)
})

test_that("an X:M fit with an aliased covariate names the coefficient (#216)", {
  d <- xm216_data()
  d$C2 <- d$C
  msg <- tryCatch(pmed(Y ~ X * M + C + C2, formula_m = M ~ X, data = d, treatment = "X",
                       mediator = "M", method = "plugin"), error = conditionMessage)
  expect_match(msg, "aliased) coefficients: `y_C2`. The design is rank deficient", fixed = TRUE)
})

test_that("an X:M extract that cannot be checked gives the reason (#216)", {
  d <- xm216_data()
  ix <- extract_unrecorded(stats::lm(M ~ X + poly(C, 2), d), treatment = "X", mediator = "M",
                                  model_y = stats::lm(Y ~ X * M + C, d), data = d)
  msg <- tryCatch(pmed(ix, method = "plugin"), error = conditionMessage)
  expect_match(msg, "cannot rebuild the model column `poly(C, 2)1`", fixed = TRUE)
  expect_match(msg, "formula interface", fixed = TRUE)
  expect_length(gregexpr("formula interface", msg, fixed = TRUE)[[1L]], 1L)
})

test_that("rounding between lm() and glm() is not read as weights (#216, #218)", {
  # A raw quartic over few years is at the edge of glm()'s rank tolerance: one
  # least-squares pass and glm()'s iterations can differ by more than the
  # tolerance. Which seeds are full rank depends on the BLAS; the next test
  # covers the fallback on every platform.
  dat <- function(seed, years) {
    set.seed(seed)
    n <- 200
    d <- data.frame(X = stats::rbinom(n, 1, 0.5), z = sample(years, n, TRUE))
    d$M <- 0.4 * d$X + stats::rnorm(n)
    d$Y <- 0.2 * d$X + 0.4 * d$M + stats::rnorm(n)
    d
  }
  for (seed in 1:20) {
    d <- dat(seed, 2015:2020)
    # glm() itself may report that it did not converge on such a design.
    fm <- suppressWarnings(stats::glm(M ~ X + z + I(z^2) + I(z^3) + I(z^4), data = d))
    fy <- suppressWarnings(stats::glm(Y ~ X + M + z + I(z^2) + I(z^3) + I(z^4), data = d))
    if (anyNA(c(stats::coef(fm), stats::coef(fy)))) next
    r <- suppressWarnings(
      pmed(Y ~ X + M + z + I(z^2) + I(z^3) + I(z^4),
           formula_m = M ~ X + z + I(z^2) + I(z^3) + I(z^4), data = d,
           treatment = "X", mediator = "M", method = "plugin", seed = 1L)
    )
    expect_true(r@diagnostics$refit_verified, label = paste("seed", seed))
    rx <- suppressWarnings(
      tryCatch(pmed(Y ~ X * M + z + I(z^2) + I(z^3) + I(z^4), formula_m = M ~ X, data = d,
                    treatment = "X", mediator = "M", method = "plugin", seed = 1L),
               error = function(e) e)
    )
    # With the product, glm() may alias a term, which is a stop of its own.
    if (inherits(rx, "error")) {
      expect_match(conditionMessage(rx), "aliased", fixed = TRUE)
      next
    }
    expect_true(rx@diagnostics$refit_verified, label = paste("X:M, seed", seed))
  }
  # Weights are still found on such a design.
  d <- dat(1, 2000:2020)
  w <- rep_len(c(1, 3), nrow(d))
  exw <- extract_unrecorded(
    stats::glm(M ~ X + z + I(z^2) + I(z^3), data = d, weights = w),
    model_y = stats::glm(Y ~ X + M + z + I(z^2) + I(z^3), data = d, weights = w),
    treatment = "X", mediator = "M", data = d)
  expect_error(pmed(exw, method = "plugin"), "does not reproduce", fixed = TRUE)
})

test_that("a formula result that cannot be checked is not sent to the formula interface (#216)", {
  ex <- xm216_formula(xm216_data())@source_extract
  V <- ex@vcov
  rownames(V)[rownames(V) == "y_M"] <- "other"
  colnames(V)[colnames(V) == "y_M"] <- "other"
  ex@vcov <- V
  msg <- tryCatch(pmed(ex, method = "plugin"), error = conditionMessage)
  expect_match(msg, "covariance block cannot be matched", fixed = TRUE)
  expect_no_match(msg, "Use the formula interface")
})

test_that("a Gaussian equation agrees when only glm.fit() reproduces it (#216)", {
  d <- xm216_data()
  real <- .refit_compare
  # Only glm.fit() reports `iter`: make the single lm.fit() pass disagree.
  local_mocked_bindings(.refit_compare = function(extract, eq, fit, ...) {
    if (is.null(fit$iter)) return(list(status = FALSE, reason = "one pass", vcov_agrees = NA))
    real(extract, eq, fit, ...)
  })
  expect_true(xm216_formula(d)@diagnostics$refit_verified)
  exw <- extract_unrecorded(stats::lm(M ~ X + C, d, weights = w), treatment = "X",
                                   mediator = "M", data = d,
                                   model_y = stats::lm(Y ~ X + M + C, d, weights = w))
  # When neither agrees, the reason is that of the single pass.
  expect_error(pmed(exw, method = "plugin"), "one pass", fixed = TRUE)
})

test_that("an edited path covariance is found beside a huge intercept variance (#216)", {
  d <- near_collinear_data()
  ex <- extract_unrecorded(
    stats::glm(M ~ X, data = d), treatment = "X", mediator = "M", data = d,
    model_y = stats::glm(Y ~ X * M + year + I(year^2) + I(year^3), data = d))
  run <- function(e) pmed(e, method = "plugin", seed = 1L)
  expect_true(run(ex)@diagnostics$refit_verified)
  base <- .xm_as_mediation(ex)
  expect_gt(max(diag(base@vcov)), 1e6 * base@vcov["y_M", "y_M"])
  own <- base
  own@vcov["y_M", "y_M"] <- 25 * own@vcov["y_M", "y_M"]
  expect_error(run(own), "covariance differs from the model-based one", fixed = TRUE)
  cross <- base
  cross@vcov["m_X", "y_M"] <- cross@vcov["y_M", "m_X"] <-
    0.6 * sqrt(cross@vcov["m_X", "m_X"] * cross@vcov["y_M", "y_M"])
  expect_error(run(cross), "nonzero cross-equation block", fixed = TRUE)
})

# ---- Edited extracts: covariance order and marker label (Codex review, 2026-12-23) -----------------

rc_reverse_vcov <- function(ex) {
  k <- rev(seq_len(nrow(ex@vcov)))
  ex@vcov <- ex@vcov[k, k]
  ex
}

rc_boot <- function(ex) pmed(ex, method = "parametric_bootstrap", n_boot = 50, seed = 1)

rc_xm <- function(fy = Y ~ X * M + C) {
  d <- rc_data()
  pmed(fy, formula_m = M ~ X + C, data = d, treatment = "X", mediator = "M", method = "plugin", seed = 1)@source_extract
}

test_that("the parametric bootstrap pairs the covariance matrix with the estimates by name", {
  d <- rc_data()
  additive <- rc_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + C, d), d)
  bare_xm <- rc_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X * M + C, d), d)
  for (ex in list(additive, bare_xm, rc_xm())) {
    expected <- rc_boot(ex)
    got <- rc_boot(rc_reverse_vcov(ex))
    expect_identical(got@boot_estimates, expected@boot_estimates)
    expect_identical(c(got@ci_lower, got@ci_upper), c(expected@ci_lower, expected@ci_upper))
  }
})

test_that("a covariance matrix whose names do not match the estimates stops", {
  ex <- rc_extract(stats::lm(M ~ X + C, rc_data()), stats::lm(Y ~ X + M + C, rc_data()), rc_data())
  expected <- ex@vcov
  msg <- "covariance matrix must have the names of its estimates"
  for (axis in list(1L, 2L, 1:2)) {
    bad <- ex
    names_bad <- dimnames(expected)
    for (i in axis) names_bad[[i]][1L] <- "other"
    v <- expected
    dimnames(v) <- names_bad
    attr(bad, "vcov") <- v
    expect_error(.vcov_in_order(bad), msg, info = paste(axis, collapse = " "))
  }
  one_axis <- ex
  attr(one_axis, "vcov") <- `colnames<-`(expected, NULL)
  expect_error(.vcov_in_order(one_axis), msg)
  twice <- ex
  v <- expected
  dimnames(v) <- lapply(dimnames(v), function(nm) replace(nm, 2L, nm[1L]))
  attr(twice, "vcov") <- v
  expect_error(.vcov_in_order(twice), msg)
  # An unnamed matrix is used in the order it has.
  unnamed <- ex
  attr(unnamed, "vcov") <- unname(expected)
  expect_identical(.vcov_in_order(unnamed), unname(expected))
  expect_identical(.vcov_in_order(ex), expected)
})

test_that("the treatment-by-mediator marker must name that interaction", {
  d <- rc_data()
  marker <- attr(rc_xm(), "probmed_xm", exact = TRUE)
  marker$label <- "C"
  ex <- rc_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + C, d), d)
  attr(ex, "probmed_xm") <- marker
  expect_error(rc_plugin(ex), "marker does not match")
  expect_error(rc_boot(ex), "marker does not match")
  for (fy in list(Y ~ X * M + C, Y ~ M * X + C)) {
    expect_true(rc_plugin(rc_xm(fy))@diagnostics$refit_verified)
  }
})

test_that("without a record, an unverified lm() mediator model is said to be perhaps one for log(M)", {
  said <- "could not check that the mediator model was fitted for `M` itself"
  text <- function(ex) paste(testthat::capture_warnings(rc_plugin(ex)), collapse = " ")
  d <- rc_data()
  d$M <- exp(d$M / 4)
  fy <- stats::lm(Y ~ X + M + C, d)
  fm <- if (medfit_stops_first()) stats::lm(M ~ X + poly(C, 2), d) else stats::lm(log(M) ~ X + poly(C, 2), d)
  ex <- rc_extract(fm, fy, d)
  expect_match(text(ex), said, fixed = TRUE)
  expect_match(text(ex), "medfit 0.27.0 or later", fixed = TRUE)
  # A right model gets the same text, because nothing tells the two apart.
  expect_match(text(rc_extract(stats::lm(M ~ X + poly(C, 2), d), fy, d)), said, fixed = TRUE)
  # Not when the refit agrees.
  expect_no_warning(rc_plugin(rc_extract(stats::lm(M ~ X + C, d), fy, d)))
  # Not when only the outcome model cannot be refitted; the other text stays.
  only_y <- text(rc_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + poly(C, 2), d), d))
  expect_match(only_y, "could not check this extract")
  expect_false(grepl(said, only_y, fixed = TRUE))
  # An extract built by hand names another source.
  ex@source_package <- "manual"
  expect_match(text(ex), said, fixed = TRUE)
  # Not when medfit recorded the response.
  recorded <- medfit::extract_mediation(stats::lm(M ~ X + poly(C, 2), d), model_y = fy, treatment = "X",
                                        mediator = "M", data = d)
  if (S7::prop_exists(recorded, "equations") && inherits(recorded@equations$m$terms, "terms")) {
    expect_false(grepl(said, text(recorded), fixed = TRUE))
  }
  # A record of the weights without the terms does not show the response.
  if (S7::prop_exists(recorded, "equations") && is.list(recorded@equations$m)) {
    part <- medfit::extract_mediation(stats::lm(M ~ X + poly(C, 2), d), model_y = fy, treatment = "X",
                                      mediator = "M", data = d)
    eqs <- part@equations
    eqs$m["terms"] <- list(NULL)
    part@equations <- eqs
    expect_match(text(part), said, fixed = TRUE)
  }
  skip_if_not_installed("lavaan")
  sem <- suppressWarnings(medfit::extract_mediation(lavaan::sem("M ~ X\nY ~ X + M", d, meanstructure = TRUE),
                                                    treatment = "X", mediator = "M"))
  expect_match(text(sem), "could not check this extract")
  expect_false(grepl(said, text(sem), fixed = TRUE))
})

test_that("without a record, an unverified parallel extract names the mediators that were not checked", {
  d <- rc_data()
  d$M <- exp(d$M / 4)
  d$M2 <- 0.3 * d$X + stats::rnorm(nrow(d))
  fm <- if (medfit_stops_first()) stats::lm(M ~ X + poly(C, 2), d) else stats::lm(log(M) ~ X + poly(C, 2), d)
  text <- function(m2) {
    ex <- extract_unrecorded(fm, model_y = stats::lm(Y ~ X + M + M2 + C, d),
                             treatment = "X", mediator = c("M", "M2"), mediator_models = list(stats::lm(m2, d)),
                             structure = "parallel", data = d)
    paste(testthat::capture_warnings(pmed(ex, method = "plugin")), collapse = " ")
  }
  expect_match(text(M2 ~ X + C), "could not check that the mediator model was fitted for `M` itself", fixed = TRUE)
  expect_match(text(M2 ~ X + poly(C, 2)), "could not check that the mediator models were fitted for `M` and `M2` themselves",
               fixed = TRUE)
})
