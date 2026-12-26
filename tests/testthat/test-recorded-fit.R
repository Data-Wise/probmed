# medfit's record of how each model was fitted (`equations`; Data-Wise/medfit#790).
# Specs: tasks/SPEC-read-equations-2026-12-25.md and part C of tasks/SPEC-0.7.6-2026-12-25.md

rf_data <- function(n = 300, seed = 750) {
  set.seed(seed)
  d <- data.frame(X = stats::rbinom(n, 1, 0.5), C = stats::rnorm(n))
  d$M <- 0.5 * d$X + 0.3 * d$C + stats::rnorm(n)
  d$M2 <- 0.4 * d$X + stats::rnorm(n)
  d$Y <- 0.4 * d$M + 0.3 * d$M2 + 0.2 * d$X + stats::rnorm(n)
  d$Yb <- stats::rbinom(n, 1, stats::plogis(-0.3 + 0.7 * d$M + 0.2 * d$X))
  d$w <- stats::runif(n, 0.5, 2)
  d$o <- 0.5 * d$M # a column: medfit after 0.27.0 refuses `offset = 0.5 * M` itself (medfit #798)
  d
}

rf_extract <- function(fit_m, fit_y, data) {
  medfit::extract_mediation(fit_m, treatment = "X", mediator = "M", model_y = fit_y, data = data)
}

rf_parallel <- function(fit_m1, fit_m2, fit_y, data) {
  medfit::extract_mediation(fit_m1, mediator_models = list(fit_m2), model_y = fit_y, treatment = "X",
                            mediator = c("M", "M2"), structure = "parallel", data = data)
}

has_record <- function() "equations" %in% names(medfit::MediationData@properties)

skip_without_record <- function() {
  skip_if_not(has_record(), "this medfit does not record how each model was fitted")
}

rf_methods <- c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco", "model_bootstrap")

# Extracts saved by each medfit version, made by `fixtures/make-extracts.R`.
rf_saved <- function(version) {
  readRDS(test_path("fixtures", paste0("extracts-medfit-", version, ".rds")))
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
    "the outcome model was fitted with an offset" = rf_extract(m, stats::lm(Y ~ X + M + C, d, offset = o), d)
  )
  for (msg in names(cases)) {
    for (method in rf_methods) {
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
  xm <- rf_extract(m, stats::lm(Y ~ X * M + C, d, offset = o), d)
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
  expect_warning(res <- rf_plugin(ex), "medfit recorded no offset and no weights other than 1")
  expect_true(is.na(res@diagnostics$refit_verified))
  expect_true(res@diagnostics$refit_recorded)
  expect_output(print(res), "medfit recorded no offset and no weights other than 1")
  # Unknown in one equation is unknown
  ex@equations$y$weighted <- NA
  expect_warning(res <- rf_plugin(ex), "could not check this extract for weights or an offset")
  expect_false(res@diagnostics$refit_recorded)
  expect_output(print(res), "weights and offsets were not checked")

  par <- rf_parallel(stats::lm(M ~ X + poly(C, 2), d), stats::lm(M2 ~ X, d), stats::lm(Y ~ X + M + M2 + C, d), d)
  suppressWarnings(expect_warning(pmed(par, method = "plugin"), "medfit recorded no offset and no weights other than 1"))
  par@equations <- NULL
  suppressWarnings(expect_warning(pmed(par, method = "plugin"), "for weights or an offset"))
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

test_that("weights within 1e-8 of 1 run on every route, and others stop, also constant ones", {
  d <- rf_data()
  d$one <- 1 + 1e-9 * rep_len(c(-1, 1), nrow(d))
  d$near <- 1 + 1e-7
  m <- stats::lm(M ~ X + C, d)
  m1 <- stats::lm(M ~ X + C, d, weights = one)
  # medfit keeps the mediator weights of an X:M model with the data, whether or not it has the record.
  xm <- rf_extract(m1, stats::lm(Y ~ X * M + C, d, weights = one), d)
  expect_false(is.null(attr(xm@data, "medfit_weights")))
  ref <- rf_plugin(rf_extract(m, stats::lm(Y ~ X * M + C, d), d))
  expect_no_warning(res <- rf_plugin(xm))
  expect_equal(res@estimate, ref@estimate, tolerance = 1e-6)
  expect_no_error(pmed(rf_parallel(stats::lm(M ~ X, d, weights = one), stats::lm(M2 ~ X, d),
                                   stats::lm(Y ~ X + M + M2, d, weights = one), d), method = "plugin"))
  ex <- rf_extract(m1, stats::lm(Y ~ X + M + C, d, weights = one), d)
  attr(ex@data, "medfit_weights") <- d$one
  expect_no_error(pmed_probability_sensitivity(ex))
  # The guards on that attribute still stop for other weights.
  attr(ex@data, "medfit_weights") <- d$near
  expect_error(pmed_probability_sensitivity(ex), "carries case weights")
  bad <- extract_unrecorded(stats::lm(M ~ X + C, d, weights = near), model_y = stats::lm(Y ~ X * M + C, d),
                            treatment = "X", mediator = "M", data = d)
  expect_error(rf_plugin(bad), "does not support weighted fits")
  skip_without_record()
  expect_true(res@diagnostics$refit_recorded)
  # A model that cannot be refitted: weights of 1 are known, not unknown.
  poly <- rf_extract(m, stats::lm(Y ~ X + M + poly(C, 2), d, weights = one), d)
  expect_warning(res <- rf_plugin(poly), "medfit recorded no offset and no weights other than 1")
  expect_true(res@diagnostics$refit_recorded)
  expect_error(rf_plugin(rf_extract(m, stats::lm(Y ~ X + M + C, d, weights = near), d)),
               "the outcome model was fitted with weights")
})

test_that("only an offset that is 0 in every row runs, whatever the units of the outcome", {
  skip_without_record()
  d <- rf_data()
  d$zero <- 0
  d$one_row <- c(1e-300, rep(0, nrow(d) - 1L))
  m <- stats::lm(M ~ X + C, d)
  expect_no_warning(rf_plugin(rf_extract(m, stats::lm(Y ~ X + M + C, d, offset = zero), d)))
  expect_error(rf_plugin(rf_extract(m, stats::lm(Y ~ X + M + C, d, offset = one_row), d)), "with an offset")
  # Here an offset of at most 5e-9 changes the sign of the mediator coefficient.
  d$Y <- 1e-10 * d$Y
  d$o <- 5e-9 * d$M / max(abs(d$M))
  small <- stats::lm(Y ~ X + M + poly(C, 2), d, offset = o)
  expect_lt(stats::coef(small)[["M"]] * stats::coef(stats::lm(Y ~ X + M + poly(C, 2), d))[["M"]], 0)
  expect_error(rf_plugin(rf_extract(m, small, d)), "the outcome model was fitted with an offset")
})

test_that("X:M: weights or an offset in the outcome model alone stop under every method", {
  skip_without_record()
  d <- rf_data()
  d$near <- 1 + 1e-7
  d$small <- 1e-7
  m <- stats::lm(M ~ X + C, d)
  weighted <- rf_extract(m, stats::lm(Y ~ X * M + C, d, weights = near), d)
  shifted <- rf_extract(m, stats::lm(Y ~ X * M + C, d, offset = small), d)
  # The refit accepts both, so only the record finds them.
  for (ex in list(weighted, shifted)) {
    ex@equations <- NULL
    expect_no_error(rf_plugin(ex))
  }
  for (method in rf_methods) {
    expect_error(pmed(weighted, method = method, n_boot = 10, seed = 1),
                 "the outcome model was fitted with weights, as medfit recorded", fixed = TRUE, info = method)
    expect_error(pmed(shifted, method = method, n_boot = 10, seed = 1),
                 "the outcome model was fitted with an offset, as medfit recorded", fixed = TRUE, info = method)
  }
  # An extract that is already converted is checked again.
  marked <- rf_plugin(rf_extract(m, stats::lm(Y ~ X * M + C, d), d))@source_extract
  marked@equations <- weighted@equations
  expect_error(rf_plugin(marked), "the outcome model was fitted with weights")
})

test_that("an offset that contains the mediator is refused by medfit or by pmed()", {
  d <- rf_data()
  run <- function() {
    rf_plugin(rf_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X * M + C + offset(0.5 * M), d), d))
  }
  expect_error(run(), "offset")
})

test_that("an extract saved by medfit 0.27.0 keeps its record under every medfit version", {
  saved <- rf_saved("0.27.0")
  recorded <- c(outcome_weights = "the outcome model was fitted with weights, as medfit recorded",
                mediator_weights = "the mediator model was fitted with weights, as medfit recorded",
                outcome_offset = "the outcome model was fitted with an offset, as medfit recorded",
                additive_weights = "the outcome model was fitted with weights, as medfit recorded")
  for (nm in names(recorded)) {
    for (method in rf_methods) {
      expect_error(pmed(saved[[nm]], method = method, n_boot = 10, seed = 1), recorded[[nm]], fixed = TRUE,
                   info = paste(nm, method))
    }
  }
  # The conversion of an X:M extract keeps the record, also when the new object has no place for it.
  for (nm in c("plain", "additive")) {
    for (method in rf_methods) {
      res <- suppressWarnings(pmed(saved[[nm]], method = method, n_boot = 10, seed = 1))
      expect_true(res@diagnostics$refit_recorded, info = paste(nm, method))
      expect_true(suppressWarnings(rf_plugin(res@source_extract))@diagnostics$refit_recorded, info = nm)
    }
  }
  expect_s3_class(.equation_record(.xm_as_mediation(saved$plain))$y$terms, "terms")
  for (method in setdiff(rf_methods, "model_bootstrap")) {
    res <- suppressWarnings(pmed(saved$parallel, method = method, n_boot = 10, seed = 1))
    expect_true(res@diagnostics$refit_recorded, info = method)
  }
  # A converted extract that carries the record outside the property is still checked.
  marked <- .xm_as_mediation(saved$plain)
  if (S7::prop_exists(marked, "equations")) marked@equations <- NULL
  attr(marked, "probmed_equations") <- saved$outcome_weights@equations
  expect_error(rf_plugin(marked), "the outcome model was fitted with weights")
  # Before the strict refit, which would only list possible causes.
  marked@estimates["y_C"] <- marked@estimates["y_C"] + 1
  expect_error(rf_plugin(marked), "the outcome model was fitted with weights")
})

test_that("an extract saved by medfit 0.21.3 has no record, and the refit check decides", {
  saved <- rf_saved("0.21.3")
  expect_false(S7::prop_exists(saved$plain, "equations"))
  now <- rf_saved("0.27.0")
  for (nm in c("plain", "additive")) {
    expect_no_warning(res <- rf_plugin(saved[[nm]]))
    expect_false(res@diagnostics$refit_recorded)
    expect_true(res@diagnostics$refit_verified)
    expect_identical(res@estimate, rf_plugin(now[[nm]])@estimate)
  }
  expect_error(rf_plugin(saved$mediator_weights), "does not support weighted fits")
  expect_warning(rf_plugin(saved$additive_weights), "could not check this extract for weights or an offset")
})

test_that("recorded weights are reported before a product column or an unsupported term", {
  skip_without_record()
  d <- rf_data()
  d$XM <- d$X * d$M
  m <- stats::lm(M ~ X + C, d)
  ex <- rf_extract(m, stats::lm(Y ~ X + M + C + XM, d, weights = w), d)
  expect_error(rf_plugin(ex), "fitted with weights")
  expect_error(pmed_probability_sensitivity(ex), "fitted with weights")
  for (fy in list(Y ~ X + M + M2 + C + XM, Y ~ X + M + M2 + I(M^2))) {
    par <- rf_parallel(stats::lm(M ~ X, d), stats::lm(M2 ~ X, d), stats::lm(fy, d, weights = w), d)
    expect_error(pmed(par, method = "plugin"), "fitted with weights", info = deparse(fy))
  }
  # An argument that does not exist is reported first.
  xm <- rf_extract(m, stats::lm(Y ~ X * M + C, d, weights = w), d)
  for (e in list(ex, xm)) {
    expect_error(pmed(e, method = "plugin", hold_at = "x_ref"), "was renamed")
    expect_error(pmed(e, method = "plugin", weights = d$w), "is not an argument")
  }
})

test_that("the stop comes before the random-number stream is set", {
  skip_without_record()
  d <- rf_data()
  ex <- rf_extract(stats::lm(M ~ X + C, d), stats::lm(Y ~ X * M + C, d, weights = w), d)
  set.seed(5)
  before <- .Random.seed
  expect_error(pmed(ex, seed = 1, n_boot = 10), "fitted with weights")
  expect_identical(.Random.seed, before)
})

test_that(".equation_record() returns one entry per equation and keeps unknown apart from plain", {
  d <- rf_data()
  d$G <- factor(rep_len(c("a", "b", "c"), nrow(d)))
  m <- stats::lm(M ~ X + C, d)
  unknown <- .equation_record(extract_unrecorded(m, model_y = stats::lm(Y ~ X + M + C, d), treatment = "X",
                                                 mediator = "M", data = d))
  expect_named(unknown, c("m", "y"))
  for (eq in unknown) {
    expect_identical(eq[c("weighted", "offset", "design")], list(weighted = NA, offset = NA, design = FALSE))
    expect_null(eq$terms)
  }
  ex <- rf_saved("0.27.0")$additive
  break_record <- function(value) {
    attr(ex, "equations") <- value # past the validator of a medfit that is not installed
    .equation_record(ex)
  }
  eqs <- ex@equations
  # Something that is not a record is unknown, not an error.
  for (value in list(NULL, list(), list(1, 2), list(m = "a", y = NULL), eqs["y"])) {
    expect_identical(break_record(value)$m[c("weighted", "offset", "design")],
                     list(weighted = NA, offset = NA, design = FALSE))
  }
  flags <- eqs
  flags$m$weighted <- NA
  flags$y$has_offset <- NA
  flags$y["terms"] <- list(NULL)
  got <- break_record(flags)
  expect_identical(c(got$m$weighted, got$m$offset, got$y$weighted, got$y$offset), c(NA, FALSE, FALSE, NA))
  expect_identical(c(got$m$design, got$y$design), c(TRUE, FALSE))
  par <- .equation_record(rf_saved("0.27.0")$parallel)
  expect_named(par, c("m1", "m2", "y"))
  expect_identical(par$m2$label, "the model of mediator `M2`")
  expect_identical(unname(vapply(par, function(eq) eq$weighted, NA)), rep(FALSE, 3))

  skip_without_record()
  coded <- rf_extract(stats::lm(M ~ X + G, d, contrasts = list(G = "contr.sum")), stats::lm(Y ~ X + M + C, d), d)
  got <- .equation_record(coded)
  expect_identical(got$m$contrasts, list(G = "contr.sum"))
  expect_identical(got$m$xlevels, list(G = c("a", "b", "c")))
  # No factor: the design is known and has no contrasts.
  expect_true(got$y$design)
  expect_null(got$y$contrasts)
})
