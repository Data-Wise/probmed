# SEM extracts (lavaan and medfit::fit_sem()): standardized extracts stop (#241), model_bootstrap
# stops without the design coefficients (#242), and the refitting bootstraps use an intercept (#243).

sem_data <- function(n = 400, seed = 1) {
  set.seed(seed)
  X <- rnorm(n, mean = 3)
  C <- rnorm(n, mean = 2)
  M <- 5 + 0.4 * X + 0.3 * C + rnorm(n)
  M2 <- -4 + 0.5 * X + rnorm(n)
  Y <- 10 + 0.3 * M + 0.2 * M2 + 0.2 * X + 0.2 * C + rnorm(n)
  data.frame(X = X, C = C, M = M, M2 = M2, Y = Y)
}

sem_single <- "M ~ X\nY ~ M + X"
sem_single_c <- "M ~ X + C\nY ~ M + X + C"
sem_par <- "M ~ X\nM2 ~ X\nY ~ M + M2 + X"

sem_extract <- function(model, data, source = "lavaan", standardized = FALSE,
                        mediator = "M", ...) {
  if (source == "medfit") {
    return(medfit::extract_mediation(medfit::fit_sem(model, data), treatment = "X",
                                     mediator = mediator))
  }
  fit <- lavaan::sem(model, data = data, ...)
  args <- list(fit, treatment = "X", mediator = mediator, outcome = "Y",
               standardized = standardized)
  if (length(mediator) > 1L) args$structure <- "parallel"
  do.call(medfit::extract_mediation, args)
}

# Every SEM extract warns that it cannot be checked for weights (#209).
sem_pmed <- function(...) suppressWarnings(pmed(...))

# P_med in closed form, from any fitted slopes and residual SDs.
sem_closed <- function(a, b, sigma_m, sigma_y, delta = 1) {
  stats::pnorm(sum(a * b) * delta / sqrt(2 * (sum(b^2 * sigma_m^2) + sigma_y^2)))
}

sem_closed_lm <- function(d, meds, delta = 1) {
  ml <- function(f) sqrt(mean(stats::resid(f)^2))
  fm <- lapply(meds, function(m) stats::lm(stats::reformulate("X", m), d))
  fy <- stats::lm(stats::reformulate(c("X", meds), "Y"), d)
  sem_closed(vapply(fm, function(f) stats::coef(f)[["X"]], numeric(1)),
             stats::coef(fy)[meds], vapply(fm, ml, numeric(1)), ml(fy), delta)
}

sem_settings <- list(
  ml = list(), mlr = list(estimator = "MLR"), gls = list(estimator = "GLS"),
  uls = list(estimator = "ULS"), wishart = list(likelihood = "wishart"),
  eqs = list(mimic = "EQS"), random_x = list(fixed.x = FALSE), std_ov = list(std.ov = TRUE),
  means = list(meanstructure = TRUE)
)

# --- Rule 1: standardized extracts (#241) -------------------------------------------------------

test_that("a standardized single-mediator extract stops for every method except plugin (#241)", {
  skip_if_not_installed("lavaan")
  ext <- sem_extract(sem_single, sem_data(), standardized = TRUE)
  for (m in c("parametric_bootstrap", "nonparametric_bootstrap", "mbco", "model_bootstrap")) {
    expect_error(sem_pmed(ext, method = m, n_boot = 5, seed = 1),
                 "standardized coefficients", info = m)
  }
})

test_that("a standardized parallel extract stops for every method except plugin (#241)", {
  skip_if_not_installed("lavaan")
  skip_if(medfit_stops_first(), "this medfit standardizes the covariance matrix too")
  ext <- sem_extract(sem_par, sem_data(), standardized = TRUE, mediator = c("M", "M2"))
  for (m in c("parametric_bootstrap", "nonparametric_bootstrap", "mbco")) {
    expect_error(sem_pmed(ext, method = m, n_boot = 5, seed = 1),
                 "standardized coefficients", info = m)
  }
})

test_that("each residual SD of a parallel extract is compared with its variance (#241)", {
  skip_if_not_installed("lavaan")
  raw <- sem_extract(sem_par, sem_data(), mediator = c("M", "M2"))
  for (edit in 1:3) {
    ext <- raw
    if (edit < 3) ext@sigma_mediators[edit] <- ext@sigma_mediators[edit] * 0.9
    if (edit == 3) ext@sigma_y <- ext@sigma_y * 0.9
    expect_error(sem_pmed(ext, method = "parametric_bootstrap", n_boot = 5, seed = 1),
                 "standardized coefficients", info = as.character(edit))
  }
})

# Labels hide the raw variances and paths by which a standardized extract is recognized. medfit after 0.30.0 also
# standardizes the estimates and the covariance matrix; the default method is right there and need not stop.
sem_labeled <- list(
  "path and variance labels" = list("M ~ m_X*X\nY ~ y_M*M + y_X*X\nM ~~ v*M\nY ~~ w*Y", "M"),
  "variance labels" = list("M ~ X\nM2 ~ X\nY ~ M + M2 + X\nM ~~ v*M\nM2 ~~ u*M2\nY ~~ w*Y", c("M", "M2")),
  "labels everywhere" = list(paste0("M ~ a1*X\nM2 ~ a2*X\nY ~ b1*M + b2*M2 + X\n",
                                    "M ~~ v*M\nM2 ~~ u*M2\nY ~~ w*Y"), c("M", "M2"))
)

test_that("several mediators: a standardized extract stops also when nothing in it is mixed", {
  skip_if_not_installed("lavaan")
  skip_if_not(medfit_stops_first(), "this medfit keeps the raw covariance matrix")
  d <- sem_data()
  d$M <- 3 * d$M
  d$Y <- 5 * d$Y
  # Its default intervals were too narrow: 88% coverage, against 97% for the same data unstandardized.
  for (model in list(sem_par, sem_labeled[["labels everywhere"]][[1L]])) {
    std <- sem_extract(model, d, standardized = TRUE, mediator = c("M", "M2"))
    for (m in c("parametric_bootstrap", "nonparametric_bootstrap", "mbco")) {
      expect_error(sem_pmed(std, method = m, n_boot = 5, seed = 1), "multiply the contrast by the SD of the treatment", info = m)
    }
    expect_no_error(sem_pmed(std, method = "plugin"))
    expect_no_error(.sem_standardized_stop(sem_extract(model, d, mediator = c("M", "M2")), "parametric_bootstrap"))
  }
})

test_that("labels do not hide a standardized extract", {
  skip_if_not_installed("lavaan")
  # Far from unit variance, so that the two scales differ.
  d <- sem_data()
  d$M <- 3 * d$M
  d$Y <- 5 * d$Y
  for (k in names(sem_labeled)) {
    model <- sem_labeled[[k]][[1L]]
    meds <- sem_labeled[[k]][[2L]]
    raw <- sem_extract(model, d, mediator = meds)
    expect_no_error(.sem_standardized_stop(raw, "parametric_bootstrap"))
    res <- sem_pmed(raw, method = "parametric_bootstrap", n_boot = 200, seed = 1)
    expect_equal(res@estimate, sem_closed_lm(d, meds), tolerance = 0.02, info = k)

    std <- sem_extract(model, d, standardized = TRUE, mediator = meds)
    skip_if(isTRUE(all.equal(std@estimates[["v"]], (if (length(meds) > 1L) std@sigma_mediators[1L] else std@sigma_m)^2)),
            "this medfit standardizes the estimates too")
    expect_error(sem_pmed(std, method = "parametric_bootstrap", n_boot = 5, seed = 1),
                 "standardized coefficients", info = k)
  }
})

test_that("named raw paths show a standardized extract without data", {
  skip_if_not_installed("lavaan")
  for (k in c("path and variance labels", "variance labels")) {
    meds <- sem_labeled[[k]][[2L]]
    std <- sem_extract(sem_labeled[[k]][[1L]], sem_data(), standardized = TRUE, mediator = meds)
    sigma_m <- if (length(meds) > 1L) std@sigma_mediators[1L] else std@sigma_m
    skip_if(isTRUE(all.equal(std@estimates[["v"]], sigma_m^2)), "this medfit standardizes the estimates too")
    std@data <- NULL
    expect_error(.sem_standardized_stop(std, "parametric_bootstrap"), "standardized coefficients", info = k)
  }
})

test_that("labels do not hide a standardized extract of another estimator, or without a direct path", {
  skip_if_not_installed("lavaan")
  d <- sem_data()
  d$M <- 3 * d$M
  d$Y <- 5 * d$Y
  d$w <- rep(1:2, 200)
  meds <- c("M", "M2")
  every <- sem_labeled[["labels everywhere"]][[1L]]
  direct <- sub("b2*M2 + X", "b2*M2 + cc*X", every, fixed = TRUE)
  none <- sub("b2*M2 + X", "b2*M2", every, fixed = TRUE)
  runs <- list(
    wishart = function(s) sem_extract(every, d, standardized = s, mediator = meds, likelihood = "wishart"),
    weights = function(s) sem_extract(every, d, standardized = s, mediator = meds, sampling.weights = "w"),
    "labeled direct path" = function(s) sem_extract(direct, d, standardized = s, mediator = meds, likelihood = "wishart"),
    "no direct path" = function(s) sem_extract(none, d, standardized = s, mediator = meds, likelihood = "wishart")
  )
  for (k in names(runs)) {
    raw <- suppressWarnings(runs[[k]](FALSE))
    expect_no_error(.sem_standardized_stop(raw, "parametric_bootstrap"))
    std <- suppressWarnings(runs[[k]](TRUE))
    skip_if(isTRUE(all.equal(std@estimates[["v"]], std@sigma_mediators[1L]^2)), "this medfit standardizes the estimates too")
    expect_error(.sem_standardized_stop(std, "parametric_bootstrap"), "standardized coefficients", info = k)
  }
})

test_that("the covariance row finds a path that a label hides", {
  skip_if_not_installed("lavaan")
  d <- sem_data()
  d$Y <- 5 * d$Y
  # One labeled and one fixed variance: too few labels for the other sign.
  model <- "M ~ m_X*X\nY ~ y_M*M + y_X*X\nM ~~ v*M\nY ~~ 25*Y"
  expect_no_error(.sem_standardized_stop(sem_extract(model, d), "parametric_bootstrap"))
  std <- sem_extract(model, d, standardized = TRUE)
  skip_if(isTRUE(all.equal(std@estimates[["v"]], std@sigma_m^2)), "this medfit standardizes the estimates too")
  expect_error(.sem_standardized_stop(std, "parametric_bootstrap"), "standardized coefficients")

  # Parameters that share a row, by a constraint or because both are fixed, are not another scale.
  raw <- sem_extract(sem_single, d)
  sds <- c(raw@sigma_m, raw@sigma_y)
  own <- match(c("a", "M~X"), names(raw@estimates))
  other <- match("Y~X", names(raw@estimates))
  tied <- raw
  tied@vcov[other, ] <- raw@vcov[own[1L], ]
  tied@vcov[, other] <- tied@vcov[other, ]
  tied@vcov[c(own, other), c(own, other)] <- raw@vcov[own[1L], own[1L]]
  expect_identical(unname(tied@vcov[other, ]), unname(tied@vcov[own[1L], ]))
  expect_false(.hidden_standardized(tied, sds))
  fixed <- raw
  zero <- match(c("a", "M~~M"), names(raw@estimates))
  fixed@vcov[zero, ] <- fixed@vcov[, zero] <- 0
  expect_false(.hidden_standardized(fixed, sds))
})

test_that("a variance label that looks like a coefficient name does not hide a standardized extract", {
  skip_if_not_installed("lavaan")
  d <- sem_data()
  d$M <- 3 * d$M
  d$Y <- 5 * d$Y
  par <- "M ~ a1*X\nM2 ~ a2*X\nY ~ b1*M + b2*M2 + c_prime*X\nM ~~ %s*M\nM2 ~~ u*M2\nY ~~ w*Y"
  runs <- list(
    list(sprintf(par, "m_2"), c("M", "M2")), list(sprintf(par, "y_1"), c("M", "M2")),
    list(sprintf(par, "a7"), c("M", "M2")), list(sprintf(par, "m_X"), c("M", "M2")),
    list("M ~ a*X\nY ~ b*M + c_prime*X\nM ~~ m_1*M\nY ~~ y_1*Y", "M"),
    # A variance tied to a path.
    list(sprintf(par, "b1"), c("M", "M2")),
    # A residual covariance can bring a standardized residual SD above 1.
    list(paste0(sprintf(par, "v"), "\nM ~~ -14*Y"), c("M", "M2")),
    # The fixed path and the variance held at 9 both have a covariance row of zeros.
    list("M ~ 0.4*X\nY ~ b*M + c_prime*X\nM ~~ v*M\nY ~~ w*Y\nv == 9", "M"),
    # Labels on covariate paths, and a fixed one.
    list("M ~ a*X + g*C\nY ~ b*M + c_prime*X + 0.2*C\nM ~~ m_1*M\nY ~~ y_1*Y", "M")
  )
  for (r in runs) {
    raw <- sem_extract(r[[1L]], d, mediator = r[[2L]])
    expect_no_error(.sem_standardized_stop(raw, "parametric_bootstrap"))
    std <- sem_extract(r[[1L]], d, standardized = TRUE, mediator = r[[2L]])
    if (medfit_stops_first()) next
    sds <- c(if (length(r[[2L]]) > 1L) std@sigma_mediators else std@sigma_m, std@sigma_y)
    expect_true(.hidden_standardized(std, sds), info = r[[1L]])
    expect_error(.sem_standardized_stop(std, "parametric_bootstrap"), "standardized coefficients", info = r[[1L]])
  }
})

test_that("labels on paths are not taken for variances when all residual variances are fixed", {
  skip_if_not_installed("lavaan")
  d <- sem_data()
  runs <- list(
    list("M ~ aa*X\nY ~ bb*M + X", "M"), list("M ~ aa*X\nY ~ bb*M + cc*X", "M"),
    list("M ~ aa*X + g*C\nY ~ bb*M + cc*X + h*C", "M"), list("M ~ X + m_C*C\nY ~ M + X + y_C*C", "M"),
    list("M ~ aa*X + g*C\nM2 ~ bb*X + h*C\nY ~ cc*M + dd*M2 + ee*X + k*C\nM2 ~~ 1*M2", c("M", "M2"))
  )
  for (r in runs) {
    # Fixed at 1, so that the residual SDs do not rule out standardized ones.
    model <- paste0(r[[1L]], "\nM ~~ 1*M\nY ~~ 1*Y")
    ext <- sem_extract(model, d, mediator = r[[2L]])
    expect_no_error(.sem_standardized_stop(ext, "parametric_bootstrap"))
  }
  # Fewer other labels than residual variances.
  few <- "M ~ X\nM2 ~ X\nY ~ M + M2 + X\nM ~~ r*M2\nM ~~ 1*M\nM2 ~~ 1*M2\nY ~~ 1*Y"
  expect_no_error(.sem_standardized_stop(sem_extract(few, d, mediator = c("M", "M2")), "parametric_bootstrap"))
  # Free labeled variances below 1.
  free <- "M ~ X\nY ~ M + X\nM ~~ v*M\nY ~~ w*Y"
  expect_no_error(.sem_standardized_stop(sem_extract(free, d / 2), "parametric_bootstrap"))
  # The labels do not change the numbers.
  fixed <- "\nM ~~ 9*M\nY ~~ 25*Y"
  labeled <- sem_pmed(sem_extract(paste0("M ~ aa*X\nY ~ bb*M + X", fixed), d), n_boot = 50, seed = 1)
  plain <- sem_pmed(sem_extract(paste0(sem_single, fixed), d), n_boot = 50, seed = 1)
  expect_equal(c(labeled@estimate, labeled@ci_lower, labeled@ci_upper), c(plain@estimate, plain@ci_lower, plain@ci_upper))
})

test_that("the covariance row finds a labeled path with several mediators", {
  skip_if_not_installed("lavaan")
  d <- sem_data()
  d$M <- 3 * d$M
  d$Y <- 5 * d$Y
  meds <- c("M", "M2")
  # One path at a time has its own label. The fixed variances leave too few labels for the other sign.
  model <- "M ~ a1*X\nM2 ~ a2*X\nY ~ b1*M + b2*M2 + c_prime*X\nM ~~ v*M\nM2 ~~ 1*M2\nY ~~ 25*Y"
  for (path in c("a1", "a2", "b1", "b2", "c_prime")) {
    one <- sub(paste0(path, "*"), "zz*", model, fixed = TRUE)
    expect_no_error(.sem_standardized_stop(sem_extract(one, d, mediator = meds), "parametric_bootstrap"))
    if (medfit_stops_first()) next
    std <- sem_extract(one, d, standardized = TRUE, mediator = meds)
    expect_error(.sem_standardized_stop(std, "parametric_bootstrap"), "standardized coefficients", info = path)
  }
})

test_that("a raw fit with standardized columns, a constraint or a fixed parameter is not stopped", {
  skip_if_not_installed("lavaan")
  z <- as.data.frame(scale(sem_data()))
  ok <- function(...) expect_no_error(.sem_standardized_stop(suppressWarnings(sem_extract(...)), "parametric_bootstrap"))
  # X~~X is the variance with divisor n, and so is the scale of the columns.
  ok("M ~ X\nY ~ X + M\nY ~~ 1*Y", z, fixed.x = FALSE)
  # Two parameters with the same covariance row and other values.
  ok("M ~ a*X\nY ~ b*M + cc*X\nb == a + 0.5", sem_data())
  # Rows of zeros.
  ok("M ~ X\nY ~ M + 0*X\nM ~~ v*M\nv == 1", sem_data())
  ok("M ~ X\nY ~ M + X\nM ~~ 1*M\nY ~~ 1*Y", sem_data())
})

test_that("a fixed or labeled residual variance is not taken for a standardized one", {
  skip_if_not_installed("lavaan")
  d <- sem_data()
  for (extra in c("Y ~~ 1*Y", "M ~~ 1*M", "M ~~ v*M", "M ~~ v*M\nY ~~ w*Y\nv == 2*w", "Y ~~ w*Y\nw == 1")) {
    ext <- suppressWarnings(sem_extract(paste0("M ~ a*X + g*C\nY ~ b*M + X + C\n", extra), d))
    expect_no_error(.sem_standardized_stop(ext, "parametric_bootstrap"))
  }
})

test_that("the plug-in estimate of a standardized extract is that of standardized columns", {
  skip_if_not_installed("lavaan")
  d <- sem_data()
  z <- as.data.frame(scale(d))
  one <- sem_pmed(sem_extract(sem_single, d, standardized = TRUE), method = "plugin", seed = 1)
  # lavaan gives maximum-likelihood residual SDs, lm() corrected ones: 4e-5 apart in P_med here.
  expect_equal(one@estimate, sem_closed_lm(z, "M"), tolerance = 2e-4)
  two <- sem_pmed(sem_extract(sem_par, d, standardized = TRUE, mediator = c("M", "M2")),
                  method = "plugin")
  expect_equal(two@estimate, sem_closed_lm(z, c("M", "M2")), tolerance = 0.004)
})

test_that("raw lavaan extracts are not taken for standardized ones (#241)", {
  skip_if_not_installed("lavaan")
  d <- sem_data()
  for (s in names(sem_settings)) {
    one <- suppressWarnings(do.call(sem_extract, c(list(sem_single, d), sem_settings[[s]])))
    two <- suppressWarnings(do.call(sem_extract, c(
      list(sem_par, d, mediator = c("M", "M2")), sem_settings[[s]])))
    expect_no_error(.sem_standardized_stop(one, "parametric_bootstrap"))
    expect_no_error(.sem_standardized_stop(two, "parametric_bootstrap"))
    res <- sem_pmed(one, method = "parametric_bootstrap", n_boot = 20, seed = 1)
    expect_true(is.finite(res@ci_lower), info = s)
  }
})

test_that("columns standardized before the fit give an interval around the closed form", {
  skip_if_not_installed("lavaan")
  d <- sem_data()
  z <- as.data.frame(lapply(d, function(v) v / stats::sd(v))) # scaled, not centered
  target <- sem_closed_lm(z, "M")
  ext <- sem_extract(sem_single, z)
  for (m in c("parametric_bootstrap", "nonparametric_bootstrap", "mbco", "model_bootstrap")) {
    res <- sem_pmed(ext, method = m, n_boot = 200, seed = 1)
    expect_lt(res@ci_lower, target)
    expect_gt(res@ci_upper, target)
  }
})

test_that("a standardized extract with a labeled residual variance stops (#241)", {
  skip_if_not_installed("lavaan")
  ext <- sem_extract(paste0(sem_single, "\nM ~~ vm * M\nY ~~ vy * Y"), sem_data(),
                     standardized = TRUE)
  expect_false(any(c("M~~M", "Y~~Y") %in% names(ext@estimates)))
  for (m in c("parametric_bootstrap", "nonparametric_bootstrap", "mbco", "model_bootstrap")) {
    expect_error(sem_pmed(ext, method = m, n_boot = 5, seed = 1),
                 "standardized coefficients", info = m)
  }
  # Without the raw paths and the labels, the missing `m_X` still shows it.
  ext <- rp_without(ext)
  keep <- !grepl("~|^v[my]$", names(ext@estimates))
  S7::props(ext) <- list(estimates = ext@estimates[keep], vcov = ext@vcov[keep, keep], data = NULL)
  expect_error(.sem_standardized_stop(ext, "parametric_bootstrap"), "no coefficient named `m_X`")
})

test_that("a raw extract with a labeled residual variance runs", {
  skip_if_not_installed("lavaan")
  ext <- sem_extract(paste0(sem_single, "\nM ~~ vm * M\nY ~~ vy * Y"), sem_data())
  res <- sem_pmed(ext, method = "parametric_bootstrap", n_boot = 20, seed = 1)
  expect_true(is.finite(res@ci_lower))
})

# --- Rule 2: missing design coefficients (#242) -------------------------------------------------

test_that("model_bootstrap stops for an SEM extract with covariates (#242)", {
  skip_if_not_installed("lavaan")
  d <- sem_data()
  for (source in c("lavaan", "medfit")) {
    ext <- sem_extract(sem_single_c, d, source)
    expect_error(sem_pmed(ext, method = "model_bootstrap", n_boot = 5, seed = 1),
                 "no coefficient for `C`", info = source)
  }
})

test_that("a covariate in one equation only is named too (#242)", {
  skip_if_not_installed("lavaan")
  d <- sem_data()
  for (model in c("M ~ X + C\nY ~ M + X", "M ~ X\nY ~ M + X + C")) {
    expect_error(sem_pmed(sem_extract(model, d), method = "model_bootstrap", n_boot = 5, seed = 1), "no coefficient for `C`", info = model)
  }
})

test_that("a missing path is not blamed on covariates (#242)", {
  skip_if_not_installed("lavaan")
  # An extract that lost its direct effect.
  ext <- sem_extract(sem_single, sem_data())
  keep <- names(ext@estimates) != "y_X"
  S7::props(ext) <- list(estimates = ext@estimates[keep], vcov = ext@vcov[keep, keep])
  err <- expect_error(sem_pmed(ext, method = "model_bootstrap", n_boot = 5, seed = 1),
                      "no coefficient for `X`")
  expect_match(conditionMessage(err), "standardized = FALSE", fixed = TRUE)
  expect_no_match(conditionMessage(err), "covariates", fixed = TRUE)
})

# --- Rule 3: intercepts (#243) ------------------------------------------------------------------

test_that("the nonparametric bootstrap of an SEM extract equals the formula interface's (#243)", {
  skip_if_not_installed("lavaan")
  d <- sem_data()
  run <- function(...) sem_pmed(..., method = "nonparametric_bootstrap", n_boot = 100, seed = 1)
  ref <- list(run(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M"),
              run(Y ~ X + M + C, formula_m = M ~ X + C, data = d, treatment = "X", mediator = "M"))
  models <- c(sem_single, sem_single_c)
  for (source in c("lavaan", "medfit")) for (j in 1:2) {
    res <- run(sem_extract(models[j], d, source))
    expect_equal(res@boot_estimates, ref[[j]]@boot_estimates, tolerance = 1e-8)
    expect_equal(c(res@estimate, res@ci_lower, res@ci_upper),
                 c(ref[[j]]@estimate, ref[[j]]@ci_lower, ref[[j]]@ci_upper), tolerance = 1e-8)
  }
})

test_that("the model bootstrap of an SEM extract agrees with the formula interface's (#243)", {
  skip_if_not_installed("lavaan")
  d <- sem_data()
  run <- function(...) sem_pmed(..., method = "model_bootstrap", n_boot = 500,
                                seed = 1)
  ref <- run(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M")
  for (source in c("lavaan", "medfit")) {
    res <- run(sem_extract(sem_single, d, source))
    expect_lt(abs(res@ci_lower - ref@ci_lower), 0.002)
    expect_lt(abs(res@ci_upper - ref@ci_upper), 0.002)
  }
})

test_that("a constant added to M and Y leaves both refitting bootstraps unchanged (#243)", {
  skip_if_not_installed("lavaan")
  d <- sem_data()
  shifted <- transform(d, M = M + 50, Y = Y - 30)
  for (source in c("lavaan", "medfit")) {
    for (m in c("nonparametric_bootstrap", "model_bootstrap")) {
      run <- function(data) sem_pmed(sem_extract(sem_single, data, source), method = m,
                                     n_boot = 50, seed = 1)
      expect_equal(run(shifted)@boot_estimates, run(d)@boot_estimates, tolerance = 1e-4,
                   info = paste(source, m))
    }
  }
})

test_that("an lm extract without an intercept is still refitted without one (#243)", {
  d <- sem_data()
  ext <- medfit::extract_mediation(stats::lm(M ~ 0 + X, d), model_y = stats::lm(Y ~ 0 + X + M, d),
                                   treatment = "X", mediator = "M", data = d)
  # medfit takes the first coefficient for the intercept, so name the predictors here.
  ext@mediator_predictors <- "X"
  ext@outcome_predictors <- c("X", "M")
  design <- .refit_design(ext)
  expect_identical(colnames(design$m), "X")
  expect_identical(colnames(design$y), c("X", "M"))
})

# --- The stops come before any random draw ------------------------------------------------------

test_that("the SEM stops leave the random-number stream alone", {
  skip_if_not_installed("lavaan")
  d <- sem_data()
  std <- sem_extract(sem_single, d, standardized = TRUE)
  par <- sem_extract(sem_par, d, standardized = TRUE, mediator = c("M", "M2"))
  cov <- sem_extract(sem_single_c, d)
  cases <- list(list(std, "nonparametric_bootstrap"), list(par, if (medfit_stops_first()) "mbco" else "parametric_bootstrap"),
                list(cov, "model_bootstrap"))
  set.seed(42)
  before <- .Random.seed
  for (case in cases) {
    expect_error(sem_pmed(case[[1]], method = case[[2]], n_boot = 5, seed = 1))
    expect_identical(.Random.seed, before)
  }
})

# --- The nonparametric bootstrap says when its refit has other paths (#219, #243) ---

path_note <- "draws use those refits"

sem_path_data <- function() {
  set.seed(1)
  n <- 600
  X <- stats::rbinom(n, 1, 0.5)
  u <- stats::rnorm(n)
  M <- 1 + 0.5 * X + stats::rnorm(n)
  Y <- 2 + 0.5 * M + 0.2 * X + stats::rnorm(n) + 0.5 * u
  g <- stats::rbinom(n, 1, 0.3)
  Mw <- 1 + (0.2 + 0.8 * g) * X + stats::rnorm(n)
  data.frame(X, M, Y, Z = 0.4 * M + stats::rnorm(n) + 0.5 * u, w = ifelse(g == 1, 0.2, 1), Mw,
             Yw = (0.2 + 0.8 * g) * Mw + stats::rnorm(n))
}

path_warnings <- function(ext, method = "nonparametric_bootstrap", ...) {
  w <- character()
  res <- withCallingHandlers(pmed(ext, method = method, n_boot = 20, seed = 1, ...),
                             warning = function(e) {
                               w <<- c(w, conditionMessage(e))
                               invokeRestart("muffleWarning")
                             })
  list(res = res, note = grep(path_note, w, value = TRUE, fixed = TRUE))
}

test_that("weights, fixed intercepts and a fixed path are reported with both sets of paths", {
  skip_if_not_installed("lavaan")
  d <- sem_path_data()
  fit <- function(model, ...) {
    suppressWarnings(lavaan::sem(model, data = d, meanstructure = TRUE, ...))
  }
  ext <- function(f, m = "M", y = "Y") {
    suppressWarnings(medfit::extract_mediation(f, treatment = "X", mediator = m, outcome = y))
  }
  cases <- list(
    intercepts = list(ext(fit("M ~ X + 0*1\nY ~ M + X + 0*1")), stats::lm(M ~ X, d), stats::lm(Y ~ M + X, d)),
    fixed_b = list(ext(fit("M ~ X\nY ~ 0*M + X")), stats::lm(M ~ X, d), stats::lm(Y ~ M + X, d)),
    weights = list(ext(fit("Mw ~ X\nYw ~ Mw + X", sampling.weights = "w"), "Mw", "Yw"),
                   stats::lm(Mw ~ X, d), stats::lm(Yw ~ Mw + X, d))
  )
  for (nm in names(cases)) {
    ex <- cases[[nm]][[1]]
    out <- path_warnings(ex)
    expect_length(out$note, 1L)
    g <- function(v) format(unname(v), digits = 4)
    expect_match(out$note, paste0("refit gives a = ", g(stats::coef(cases[[nm]][[2]])["X"]), " and b = ",
                                  g(stats::coef(cases[[nm]][[3]])[ex@mediator])), fixed = TRUE, info = nm)
    expect_match(out$note, paste0("extract has a = ", g(ex@a_path), " and b = ", g(ex@b_path)), fixed = TRUE, info = nm)
    expect_length(path_warnings(ex, "parametric_bootstrap")$note, 0L)
  }
})

test_that("ordinary SEM fits get no path warning, and the draws do not change", {
  skip_if_not_installed("lavaan")
  d <- sem_path_data()
  for (args in list(list("M ~ X\nY ~ M + X"), list("M ~ X\nY ~ M + X", estimator = "GLS"),
                    list("M ~ X\nY ~ M + X\nZ ~ M"))) {
    f <- do.call(lavaan::sem, c(args[1], list(data = d, meanstructure = TRUE), args[-1]))
    ex <- medfit::extract_mediation(f, treatment = "X", mediator = "M", outcome = "Y")
    expect_length(path_warnings(ex)$note, 0L)
  }
  # The comparison runs before the seed and leaves the stream alone.
  ex <- medfit::extract_mediation(lavaan::sem("M ~ X\nY ~ 0*M + X", d, meanstructure = TRUE),
                                  treatment = "X", mediator = "M", outcome = "Y")
  got <- path_warnings(ex)$res@boot_estimates
  testthat::local_mocked_bindings(.sem_refit_note = function(...) NULL, .package = "probmed")
  expect_identical(got, path_warnings(ex)$res@boot_estimates)
})

test_that("a model without a direct effect is refitted without one, and only a simulation needs it", {
  skip_if_not_installed("lavaan")
  d <- sem_path_data()
  ext <- function(model) {
    suppressWarnings(medfit::extract_mediation(lavaan::sem(model, d, meanstructure = TRUE),
                                               treatment = "X", mediator = "M", outcome = "Y"))
  }
  free <- ext("M ~ X\nY ~ M")
  fixed <- ext("M ~ X\nY ~ 0*M")
  # The direct effect cancels in P_med of a Gaussian model.
  set.seed(1)
  want <- replicate(20, {
    new <- d[sample(1:600, 600, replace = TRUE), ]
    m <- stats::lm(M ~ X, new)
    y <- stats::lm(Y ~ M, new)
    b <- stats::coef(y)[["M"]]
    stats::pnorm(stats::coef(m)[["X"]] * b / sqrt(2 * (b^2 * stats::sigma(m)^2 + stats::sigma(y)^2)))
  })
  got <- path_warnings(free)
  expect_equal(got$res@boot_estimates, want, tolerance = 1e-10)
  expect_length(got$note, 0L)
  # The refit cannot keep a path fixed at 0, and says so, as it does for a model with a direct effect.
  got <- path_warnings(fixed)
  expect_equal(got$res@boot_estimates, want, tolerance = 1e-10)
  expect_match(got$note, "the extract has a = .* and b = 0\\.")
  for (ex in list(free, fixed)) {
    expect_error(suppressWarnings(pmed(ex, method = "nonparametric_bootstrap", n_boot = 20, n_sim = 200, seed = 1,
                                       evaluator = "simulate")), "no valid draws")
  }
})

test_that("the refit note of an SEM accepts integer treatment levels far apart", {
  skip_if_not_installed("lavaan")
  d <- sem_data()
  design <- list(m = cbind(1, X = d$X), y = cbind(1, X = d$X, M = d$M))
  note <- function(x) expect_no_warning(probmed:::.sem_refit_note(edited, design, x[1], x[2]))
  edited <- sem_extract(sem_single, d)
  # Opposite signs, so that P_med moves from 0 to 1 at any contrast.
  edited@a_path <- -edited@a_path
  expect_match(note(c(-1.5e9, 1.5e9)), "moves|refit")
  expect_identical(note(c(-1500000000L, 1500000000L)), note(c(-1.5e9, 1.5e9)))
})

test_that("weights that change the residual SDs and not the paths are reported", {
  skip_if_not_installed("lavaan")
  set.seed(1)
  n <- 1000
  d <- data.frame(X = stats::rbinom(n, 1, 0.5), z = stats::rbinom(n, 1, 0.5))
  d$M <- d$X + stats::rnorm(n)
  d$Y <- d$M + stats::rnorm(n, sd = ifelse(d$z == 1, 4, 0.1))
  d$w <- 1 + 99 * d$z
  ext <- function(...) {
    suppressWarnings(medfit::extract_mediation(lavaan::sem("M ~ X\nY ~ X + M", d, meanstructure = TRUE, ...),
                                               treatment = "X", mediator = "M"))
  }
  weighted <- ext(sampling.weights = "w")
  out <- path_warnings(weighted)
  expect_length(out$note, 1L)
  g <- function(v) format(v, digits = 4)
  sds <- c(stats::sigma(stats::lm(M ~ X, d)), stats::sigma(stats::lm(Y ~ X + M, d)))
  expect_match(out$note, paste0("residual SDs of ", g(sds[1]), " and ", g(sds[2])), fixed = TRUE)
  expect_match(out$note, paste0("residual SDs of ", g(weighted@sigma_m), " and ", g(weighted@sigma_y)), fixed = TRUE)
  expect_match(out$note, "sampling weights")
  for (method in c("plugin", "parametric_bootstrap")) expect_length(path_warnings(weighted, method)$note, 0L)
  expect_length(path_warnings(ext())$note, 0L)
  # One SD is enough; the other comes from the refit.
  half <- weighted
  half@sigma_m <- NULL
  expect_match(path_warnings(half)$note, paste0("residual SDs of unknown and ", g(weighted@sigma_y)), fixed = TRUE)
  # Maximum likelihood divides by n: in a small sample that alone gives no warning.
  set.seed(1)
  for (i in 1:20) {
    s <- data.frame(X = rep(0:1, 10))
    s$M <- s$X + stats::rnorm(20)
    s$Y <- s$M + stats::rnorm(20)
    small <- suppressWarnings(medfit::extract_mediation(
      lavaan::sem("M ~ X\nY ~ X + M", s, meanstructure = TRUE), treatment = "X", mediator = "M"
    ))
    expect_null(.sem_refit_note(small, list(m = cbind(1, X = s$X), y = cbind(1, X = s$X, M = s$M)), 0, 1))
  }
  # Other paths alone are reported as before.
  design <- list(m = cbind(1, X = d$X), y = cbind(1, X = d$X, M = d$M))
  edited <- ext()
  edited@a_path <- edited@a_path + 0.5
  expect_match(.sem_refit_note(edited, design, 0, 1), "refit gives a = ")
})

test_that("a standardized extract that medfit 0.31.0 makes consistent stops for every method but the plug-in", {
  skip_if_not_installed("lavaan")
  skip_if_not(medfit_stops_first(), "this medfit keeps the raw covariance matrix")
  model <- "M ~ m_X*X\nY ~ y_M*M + y_X*X"
  d <- sem_data()
  d$X <- 10 * d$X
  std <- sem_extract(model, d, standardized = TRUE)
  for (m in c("parametric_bootstrap", "nonparametric_bootstrap", "mbco", "model_bootstrap")) {
    expect_error(sem_pmed(std, method = m, n_boot = 5, seed = 1), "standardized", info = m)
  }
  expect_no_error(sem_pmed(std, method = "plugin", seed = 1))
  # A direct path of 0, a covariate in one equation only, sampling weights.
  d$w <- rep(1:2, 200)
  for (m in c("M ~ m_X*X\nY ~ y_M*M + 0*X", "M ~ m_X*X\nY ~ y_M*M", "M ~ m_X*X\nY ~ y_M*M + y_X*X + C")) {
    expect_error(sem_pmed(sem_extract(m, d, standardized = TRUE), method = "nonparametric_bootstrap", n_boot = 5, seed = 1), "standardized", info = m)
  }
  std <- sem_extract(model, d, standardized = TRUE, sampling.weights = "w")
  expect_error(sem_pmed(std, method = "model_bootstrap", n_boot = 5, seed = 1), "standardized")
  expect_no_error(sem_pmed(sem_extract(model, d, sampling.weights = "w"), method = "model_bootstrap", n_boot = 5, seed = 1))
  # Without the coefficient that the default method looks up: a message, not an R error.
  expect_error(sem_pmed(sem_extract("M ~ m_X*X\nY ~ y_M*M", d, standardized = TRUE), n_boot = 5, seed = 1), "without `standardized = TRUE`", fixed = TRUE)
  ex <- rp_without(sem_extract("M ~ m_X*X\nY ~ y_M*M", d, standardized = TRUE))
  expect_error(sem_pmed(ex, n_boot = 5, seed = 1), "no coefficient named `y_X`")
  # A raw slope that happens to equal the standardized one.
  set.seed(1)
  X <- as.numeric(scale(stats::rnorm(200)))
  M <- as.numeric(scale(X + stats::rnorm(200)))
  Y <- M + stats::rnorm(200)
  Y <- Y * unname(stats::coef(stats::lm(Y ~ M + X))[2] / stats::sd(Y) / stats::coef(stats::lm(Y ~ M))[2])
  raw <- sem_extract("M ~ X\nY ~ M + 0*X", data.frame(X, M, Y))
  expect_no_error(sem_pmed(raw, method = "nonparametric_bootstrap", n_boot = 5, seed = 1))
  # Raw extracts run, also of data that are standardized already.
  for (x in list(d, as.data.frame(scale(d)))) for (m in c("parametric_bootstrap", "nonparametric_bootstrap", "model_bootstrap")) {
    expect_no_error(sem_pmed(sem_extract(model, x), method = m, n_boot = 5, seed = 1))
  }
})

test_that("a label that names another parameter is not used as a path", {
  skip_if_not_installed("lavaan")
  d <- sem_data()
  for (model in c("M ~ X + m_X*C\nY ~ y_M*M + y_X*X + C", "M ~ m_X*X + C\nY ~ M + y_X*X + y_M*C")) {
    # A medfit after 0.31.0 stops at the extraction.
    std <- tryCatch(sem_extract(model, d, standardized = TRUE), error = identity)
    if (inherits(std, "error")) {
      expect_match(conditionMessage(std), "is not the path medfit reports", fixed = TRUE)
      next
    }
    expect_error(sem_pmed(std, n_boot = 5, seed = 1), if (medfit_stops_first()) "names another parameter" else "standardized coefficients")
  }
  good <- sem_extract("M ~ m_X*X + C\nY ~ y_M*M + y_X*X + C", d, standardized = TRUE)
  if (medfit_stops_first()) expect_error(sem_pmed(good, n_boot = 5, seed = 1), "without `standardized = TRUE`", fixed = TRUE)
})
