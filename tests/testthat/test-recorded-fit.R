# medfit's record of how each model was fitted (`equations`; Data-Wise/medfit#790).
# Spec: tasks/SPEC-read-equations-2026-12-25.md

rf_data <- function(n = 300, seed = 750) {
  set.seed(seed)
  d <- data.frame(X = stats::rbinom(n, 1, 0.5), C = stats::rnorm(n))
  d$M <- 0.5 * d$X + 0.3 * d$C + stats::rnorm(n)
  d$M2 <- 0.4 * d$X + stats::rnorm(n)
  d$Y <- 0.4 * d$M + 0.3 * d$M2 + 0.2 * d$X + stats::rnorm(n)
  d$Yb <- stats::rbinom(n, 1, stats::plogis(-0.3 + 0.7 * d$M + 0.2 * d$X))
  d$w <- stats::runif(n, 0.5, 2)
  d
}

rf_extract <- function(fit_m, fit_y, data) {
  medfit::extract_mediation(fit_m, treatment = "X", mediator = "M", model_y = fit_y, data = data)
}

rf_parallel <- function(fit_m1, fit_m2, fit_y, data) {
  medfit::extract_mediation(fit_m1, mediator_models = list(fit_m2), model_y = fit_y, treatment = "X",
                            mediator = c("M", "M2"), structure = "parallel", data = data)
}

skip_without_record <- function() {
  skip_if_not("equations" %in% names(medfit::MediationData@properties),
              "this medfit does not record how each model was fitted")
}

rf_plugin <- function(ex) pmed(ex, method = "plugin", n_sim = 500, seed = 1)

test_that("a recorded weight or offset stops and names the equation", {
  skip_without_record()
  d <- rf_data()
  m <- stats::lm(M ~ X + C, d)
  y <- stats::lm(Y ~ X + M + C, d)
  cases <- list(
    "the mediator model was fitted with weights, as medfit recorded" =
      rf_extract(stats::lm(M ~ X + C, d, weights = w), y, d),
    "the outcome model was fitted with weights" = rf_extract(m, stats::lm(Y ~ X + M + C, d, weights = w), d),
    "the mediator model was fitted with an offset" = rf_extract(stats::lm(M ~ X + C + offset(0.2 * C), d), y, d),
    "the outcome model was fitted with an offset" = rf_extract(m, stats::lm(Y ~ X + M + C, d, offset = 0.5 * M), d)
  )
  for (msg in names(cases)) {
    for (method in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco", "model_bootstrap")) {
      expect_error(pmed(cases[[msg]], method = method, n_boot = 10, seed = 1), msg, fixed = TRUE, info = method)
    }
  }
})

test_that("weights that a refit cannot see, or cannot be run for, stop", {
  skip_without_record()
  d <- rf_data()
  m <- stats::lm(M ~ X + C, d)
  four <- rep(4, nrow(d))
  binary <- stats::glm(Yb ~ X + M + C, stats::binomial(), d, weights = four)
  expect_error(rf_plugin(rf_extract(m, binary, d)), "outcome model was fitted with weights")
  expect_error(rf_plugin(rf_extract(m, stats::lm(Y ~ X + M + C, d, weights = four), d)),
               "outcome model was fitted with weights")
  poly <- rf_extract(m, stats::lm(Y ~ X + M + poly(C, 2), d, weights = w), d)
  expect_error(rf_plugin(poly), "outcome model was fitted with weights")
  poly@data <- NULL
  expect_error(rf_plugin(poly), "outcome model was fitted with weights")
})

test_that("an unsupported response keeps its own message", {
  skip_without_record()
  d <- rf_data()
  d$s <- stats::rbinom(nrow(d), 5, 0.4)
  d$f <- 5 - d$s
  grouped <- rf_extract(stats::lm(M ~ X + C, d), stats::glm(cbind(s, f) ~ X + M + C, stats::binomial(), d), d)
  expect_error(rf_plugin(grouped), "needs it coded 0/1")
})

test_that("weights equal to 1 up to rounding do not stop", {
  skip_without_record()
  d <- rf_data()
  d$one <- rep(1 + 1e-12, nrow(d)) # as n * w / sum(w) can give
  m <- stats::lm(M ~ X + C, d)
  y <- stats::lm(Y ~ X + M + C, d, weights = one)
  expect_true(rf_extract(m, y, d)@equations$y$weighted)
  expect_no_warning(res <- rf_plugin(rf_extract(m, y, d)))
  expect_true(res@diagnostics$refit_verified)
  expect_equal(res@estimate, rf_plugin(rf_extract(m, stats::lm(Y ~ X + M + C, d), d))@estimate)
  expect_no_error(pmed_probability_sensitivity(rf_extract(m, y, d)))
})

test_that("parallel mediators: the stop names the mediator, under every method", {
  skip_without_record()
  d <- rf_data()
  m1 <- stats::lm(M ~ X, d)
  m2 <- stats::lm(M2 ~ X, d)
  y <- stats::lm(Y ~ X + M + M2, d)
  bad_m2 <- rf_parallel(m1, stats::lm(M2 ~ X, d, weights = w), y, d)
  bad_y <- rf_parallel(m1, m2, stats::lm(Y ~ X + M + M2 + offset(C), d), d)
  for (method in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco")) {
    expect_error(pmed(bad_m2, method = method, n_boot = 10, seed = 1),
                 "the model of mediator `M2` was fitted with weights", fixed = TRUE, info = method)
    expect_error(pmed(bad_y, method = method, n_boot = 10, seed = 1),
                 "the outcome model was fitted with an offset", fixed = TRUE, info = method)
  }
  res <- pmed(rf_parallel(m1, m2, y, d), method = "plugin")
  expect_true(res@diagnostics$refit_recorded)
})

test_that("the X:M route and the sensitivity function stop too", {
  skip_without_record()
  d <- rf_data()
  m <- stats::lm(M ~ X + C, d)
  xm <- rf_extract(m, stats::lm(Y ~ X * M + C, d, offset = 0.5 * M), d)
  expect_error(rf_plugin(xm), "the outcome model was fitted with an offset, as medfit recorded")
  unchecked <- rf_extract(m, stats::lm(Y ~ X * M + poly(C, 2), d), d)
  expect_error(rf_plugin(unchecked), "cannot check this treatment-by-mediator extract against its stored data")
  # The converted extract carries the record
  ok <- rf_plugin(rf_extract(m, stats::lm(Y ~ X * M + C, d), d))
  expect_named(ok@source_extract@equations, c("m", "y"))
  expect_true(ok@diagnostics$refit_recorded)
  bad <- rf_extract(m, stats::lm(Y ~ X + M + C, d, weights = w), d)
  expect_error(pmed_probability_sensitivity(bad),
               "pmed_probability_sensitivity() cannot use this extract: the outcome model was fitted with weights",
               fixed = TRUE)
})

test_that("an extract that cannot be refitted warns without claiming that weights are unknown", {
  skip_without_record()
  d <- rf_data()
  ex <- rf_extract(stats::lm(M ~ X + poly(C, 2), d), stats::lm(Y ~ X + M + C, d), d)
  expect_warning(res <- rf_plugin(ex), "medfit recorded no weights and no offset")
  expect_true(is.na(res@diagnostics$refit_verified))
  expect_true(res@diagnostics$refit_recorded)
  expect_output(print(res), "medfit recorded no weights and no offset")
  # Unknown in one equation is unknown
  ex@equations$y$weighted <- NA
  expect_warning(res <- rf_plugin(ex), "could not check this extract for weights or an offset")
  expect_false(res@diagnostics$refit_recorded)
  expect_output(print(res), "weights and offsets were not checked")

  par <- rf_parallel(stats::lm(M ~ X + poly(C, 2), d), stats::lm(M2 ~ X, d), stats::lm(Y ~ X + M + M2 + C, d), d)
  expect_warning(pmed(par, method = "plugin"), "medfit recorded no weights and no offset")
  par@equations <- NULL
  expect_warning(pmed(par, method = "plugin"), "for weights or an offset")
})

test_that("a clean record does not hide an edited extract", {
  skip_without_record()
  d <- rf_data()
  ex <- rf_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + C, d), d)
  ex@estimates["y_M"] <- ex@estimates["y_M"] + 0.2
  expect_error(rf_plugin(ex), "refitted coefficients differ")
})

test_that("without a record the refit check decides, as before", {
  d <- rf_data()
  strip <- function(ex) {
    if (S7::prop_exists(ex, "equations")) ex@equations <- NULL
    ex
  }
  m <- stats::lm(M ~ X + C, d)
  ex <- rf_extract(m, stats::lm(Y ~ X + M + C, d), d)
  expect_identical(.recorded_fit(strip(ex)), list(found = NULL, plain = FALSE))
  expect_no_warning(res <- rf_plugin(strip(ex)))
  expect_false(res@diagnostics$refit_recorded)
  expect_identical(res@estimate, rf_plugin(ex)@estimate)
  weighted <- strip(rf_extract(m, stats::lm(Y ~ X + M + C, d, weights = w), d))
  expect_error(rf_plugin(weighted), "does not reproduce it")
  binary <- stats::glm(Yb ~ X + M + C, stats::binomial(), d, weights = rep(4, nrow(d)))
  expect_warning(rf_plugin(strip(rf_extract(m, binary, d))), "robust covariance, or weights?", fixed = TRUE)
})

test_that("a record that lacks an equation is unknown, not plain", {
  skip_without_record()
  d <- rf_data()
  ex <- rf_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X + M + C, d), d)
  expect_true(.recorded_fit(ex)$plain)
  ex@equations <- ex@equations["y"]
  expect_false(.recorded_fit(ex)$plain)
  expect_no_warning(rf_plugin(ex))
})
