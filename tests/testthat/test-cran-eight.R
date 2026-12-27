# Regression tests for the four CRAN-eight issues.

ce_binary_data <- function(n = 120, seed = 21) {
  set.seed(seed)
  X <- stats::rbinom(n, 1, 0.5)
  F <- factor(sample(c("a", "b"), n, replace = TRUE))
  M <- stats::rbinom(n, 1, stats::plogis(-0.2 + 0.8 * X + 0.3 * (F == "b")))
  Y <- stats::rbinom(n, 1, stats::plogis(-0.3 + 0.6 * M + 0.2 * X + 0.4 * (F == "b")))
  data.frame(X = X, M = M, Y = Y, F = F)
}

ce_gauss_data <- function(n = 50, treated = 25, seed = 5) {
  set.seed(seed)
  X <- c(rep(1, treated), rep(0, n - treated))
  M <- 0.5 * X + stats::rnorm(n)
  Y <- 0.3 * X + 0.4 * M + stats::rnorm(n)
  data.frame(X = X, M = M, Y = Y)
}

# --- (1) name collision: unused numeric column "Fb" vs factor dummy "Fb" ----

test_that("an unused numeric column named like a factor dummy does not change the estimate", {
  d <- ce_binary_data()
  run <- function(dat) {
    pmed(Y ~ X + M + F, formula_m = M ~ X + F, data = dat, treatment = "X",
         mediator = "M", family_y = stats::binomial(),
         family_m = stats::binomial(), method = "plugin",
         n_sim = 2000, seed = 7)
  }
  base <- run(d)
  d2 <- d
  d2$Fb <- stats::rnorm(nrow(d2), mean = 50, sd = 10)  # unused, collides with dummy name
  expect_false(identical(names(d2), names(d)))
  with_collision <- run(d2)
  expect_identical(with_collision@estimate, base@estimate)
  # Positive control (deterministic, no refit): the fitted design must carry the
  # factor dummy "Fb" as the 0/1 indicator, not the numeric column.
  fit_m <- stats::glm(M ~ X + F, data = d2, family = stats::binomial())
  fit_y <- stats::glm(Y ~ X + M + F, data = d2, family = stats::binomial())
  ex <- extract_mediation(fit_m, treatment = "X", mediator = "M",
                          model_y = fit_y, data = d2)
  expect_error(.design_matrices(ex), "cannot tell whether")  # bare extract: ambiguous
  attr(ex, "probmed_design") <- list(m = stats::model.matrix(fit_m),
                                     y = stats::model.matrix(fit_y),
                                     data_snapshot = serialize(ex@data, NULL))
  des <- .design_matrices(ex)
  expect_equal(unname(des$m[, "Fb"]), as.numeric(d2$F == "b"))
  expect_equal(unname(des$y[, "Fb"]), as.numeric(d2$F == "b"))
})

test_that("a numeric column named like a factor dummy is used when it is the model term", {
  d <- ce_binary_data()
  d$Fb <- stats::rnorm(nrow(d))
  run <- function(dat, f_y, f_m) {
    pmed(f_y, formula_m = f_m, data = dat, treatment = "X", mediator = "M",
         family_y = stats::binomial(), family_m = stats::binomial(),
         method = "plugin", n_sim = 2000, seed = 7)
  }
  with_f <- run(d, Y ~ X + M + Fb, M ~ X + Fb)
  d_ren <- d
  names(d_ren)[names(d_ren) == "F"] <- "G"  # remove the factor that collides
  without_f <- run(d_ren, Y ~ X + M + Fb, M ~ X + Fb)
  expect_identical(with_f@estimate, without_f@estimate)
  # Extracted route cannot tell the two readings apart: fail safely.
  fit_m <- stats::glm(M ~ X + Fb, data = d, family = stats::binomial())
  fit_y <- stats::glm(Y ~ X + M + Fb, data = d, family = stats::binomial())
  ex <- extract_mediation(fit_m, treatment = "X", mediator = "M",
                          model_y = fit_y, data = d)
  expect_error(pmed(ex, method = "plugin", n_sim = 500, seed = 1), "cannot tell whether")
})

test_that("extracted route resolves unambiguous factor dummies", {
  d <- ce_binary_data()
  fit_m <- stats::glm(M ~ X + F, data = d, family = stats::binomial())
  fit_y <- stats::glm(Y ~ X + M + F, data = d, family = stats::binomial())
  ex <- extract_mediation(fit_m, treatment = "X", mediator = "M",
                          model_y = fit_y, data = d)
  des <- .design_matrices(ex)
  expect_equal(unname(des$m[, "Fb"]), as.numeric(d$F == "b"))
  r <- pmed(ex, method = "plugin", n_sim = 500, seed = 1)
  expect_true(is.finite(r@estimate))
})

# --- (2) invalid nonparametric draws must not report convergence ------------

test_that("nonparametric bootstrap with invalid draws is not converged and has no CI", {
  d <- ce_gauss_data(n = 50, treated = 1)  # one treated unit: many draws lose all treated rows
  r <- pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X",
            mediator = "M", method = "nonparametric_bootstrap",
            n_boot = 100, n_sim = 500, seed = 11)
  expect_false(r@converged)
  expect_true(is.na(r@ci_lower))
  expect_true(is.na(r@ci_upper))
  expect_lt(r@diagnostics$n_valid, 99)
})

test_that("nonparametric bootstrap on a healthy design stays converged with a finite CI", {
  d <- ce_gauss_data(n = 50, treated = 25)
  r <- pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X",
            mediator = "M", method = "nonparametric_bootstrap",
            n_boot = 100, n_sim = 500, seed = 11)
  expect_true(r@converged)
  expect_true(is.finite(r@ci_lower))
  expect_true(is.finite(r@ci_upper))
  expect_gte(r@diagnostics$n_valid, 99)
})

# --- (3) unchecked separation must fail loudly in binary bootstraps ---------

test_that("binary bootstraps error clearly when separation cannot be checked", {
  d <- ce_binary_data()
  testthat::local_mocked_bindings(.detect_separation = function(X, y, ...) "unchecked")
  for (method in c("model_bootstrap", "nonparametric_bootstrap")) {
    expect_error(
      pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X",
           mediator = "M", family_y = stats::binomial(),
           family_m = stats::binomial(), method = method,
           n_boot = 20, n_sim = 500, seed = 3),
      "separation|lpSolve",
      info = method
    )
  }
})

# --- (4) n_boot = 1 ---------------------------------------------------------

test_that("parametric bootstrap with n_boot = 1 raises an informative n_boot error", {
  d <- ce_gauss_data(n = 80, treated = 40)
  expect_error(
    pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X",
         mediator = "M", method = "parametric_bootstrap",
         n_boot = 1, n_sim = 500, seed = 1),
    "n_boot"
  )
})

# --- (5) bootstrap validity accounting --------------------------------------

ce_boot <- function(method, d, ...) {
  pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M",
       family_y = stats::binomial(), family_m = stats::binomial(),
       method = method, n_boot = 100, n_sim = 500, seed = 3, ...)
}

test_that("separated resamples after an OK original are rejected for both bootstraps", {
  d <- ce_binary_data()
  for (method in c("nonparametric_bootstrap", "model_bootstrap")) {
    # Original responses are "ok"; about half of the resampled/simulated
    # responses (even event count) are separated, so draws are rejected but
    # not all of them.
    testthat::local_mocked_bindings(.detect_separation = function(X, y, ...) {
      if (identical(as.numeric(y), as.numeric(d$M)) ||
          identical(as.numeric(y), as.numeric(d$Y)) ||
          sum(y) %% 2 == 1) "ok" else "separated"
    })
    r <- suppressWarnings(ce_boot(method, d))
    expect_lt(r@diagnostics$n_valid, 99, label = method)
    expect_false(r@converged, label = method)
    expect_true(is.na(r@ci_lower) && is.na(r@ci_upper), label = method)
  }
})

test_that("nonparametric bootstrap IE draws are finite and counted valid draws are consistent", {
  d <- ce_gauss_data(n = 80, treated = 40)
  r <- pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X",
            mediator = "M", method = "nonparametric_bootstrap",
            n_boot = 100, n_sim = 500, seed = 11)
  expect_true(all(is.finite(r@boot_estimates)))
  expect_true(all(r@boot_estimates >= 0 & r@boot_estimates <= 1))
  expect_lte(r@diagnostics$n_valid, 100)
  expect_gte(r@diagnostics$n_valid, 99)
})

test_that("formula validation distinguishes unused names from duplicate fitted terms", {
  d <- ce_binary_data()
  d$Fb <- stats::rnorm(nrow(d))
  expect_error(pmed(Y ~ X + M + F + Fb, M ~ X + F + Fb, d, "X", "M",
                    method = "plugin", family_y = stats::binomial()), "duplicate")
  d$Fb[1] <- NA_real_
  run <- function(x) pmed(Y ~ X + M + F, M ~ X + F, x, "X", "M",
                          method = "plugin", family_y = stats::binomial(), seed = 3)
  expect_identical(run(d)@estimate, run(d[names(d) != "Fb"])@estimate)
})

test_that("unchecked draws count against both intervals at the 99 percent boundary", {
  d <- ce_binary_data(300)
  for (method in c("nonparametric_bootstrap", "model_bootstrap")) {
    for (loss in 1:2) {
      calls <- 0L
      testthat::local_mocked_bindings(.detect_separation = function(...) {
        calls <<- calls + 1L
        if (calls > 1L && calls <= loss + 1L) "unchecked" else "ok"
      })
      r <- pmed(Y ~ X + M, M ~ X, d, "X", "M", family_y = stats::binomial(),
                method = method, n_boot = 100, seed = 11, n_sim = 500)
      expect_equal(r@diagnostics$n_valid, 100 - loss)
      expect_equal(r@diagnostics$failures[["unchecked"]], loss)
      expect_identical(r@converged, loss == 1L)
      expect_true(all(is.na(c(r@ci_lower, r@ci_upper, r@ie_ci_lower,
                              r@ie_ci_upper)) == (loss == 2L)))
      expect_match(paste(capture.output(print(r)), collapse = " "), "Valid bootstrap draws")
    }
  }
})

test_that("a global vector cannot shadow an extracted factor indicator", {
  d <- ce_binary_data()
  local({
    old <- get0("Fb", envir = globalenv(), inherits = FALSE)
    present <- exists("Fb", envir = globalenv(), inherits = FALSE)
    on.exit(if (present) assign("Fb", old, globalenv()) else rm("Fb", envir = globalenv()))
    assign("Fb", rep(100, nrow(d)), globalenv())
    expect_equal(.design_column("Fb", d), as.numeric(d$F == "b"))
    expect_error(.design_column("log(Fb)", d), "cannot rebuild")
  })
})

test_that("incomplete row resampling reports the original fit and no interval", {
  d <- ce_gauss_data(treated = 1)
  fit <- function(m) pmed(Y ~ X + M, M ~ X, d, "X", "M", method = m,
                          n_boot = 100, n_sim = 500, seed = 11)
  np <- fit("nonparametric_bootstrap")
  expect_identical(np@estimate, fit("plugin")@estimate)
  expect_identical(np@ie_estimate, fit("plugin")@ie_estimate)
  expect_match(paste(capture.output(print(np)), collapse = " "), "plug-in")
})

test_that("parametric simulation failures cannot produce a valid interval", {
  testthat::local_mocked_bindings(.pmed_core_simple = function(...) NA_real_,
                                  .pmed_exact = function(...) c(pmed = NA_real_, nie = NA_real_))
  for (evaluator in c("exact", "simulate")) {
    expect_error(pmed(Y ~ X + M, M ~ X, ce_gauss_data(), "X", "M",
                      n_boot = 2, seed = 1, evaluator = evaluator), "non-finite")
  }
})

test_that("binary factor labels are not interpreted as one-based codes", {
  d <- ce_binary_data()
  d$Y <- factor(d$Y)
  expect_error(pmed(Y ~ X + M, M ~ X, d, "X", "M", family_y = stats::binomial(),
                    method = "plugin"), "numeric or logical")
})

test_that("extracted expressions cannot be mistaken for unused factor indicators", {
  d <- ce_gauss_data()
  d$z <- stats::rnorm(nrow(d))
  d$I <- factor(rep(c("a", "(z^2)"), length.out = nrow(d)))
  ex <- extract_mediation(stats::glm(M ~ X + I(z^2), data = d),
                          treatment = "X", mediator = "M",
                          model_y = stats::glm(Y ~ X + M, data = d), data = d)
  expect_error(pmed(ex, method = "nonparametric_bootstrap", n_boot = 2),
               "cannot tell whether")
})

test_that("transforms keep their fitted meaning or require an explicit namespace", {
  d <- ce_gauss_data()
  d$z <- stats::rnorm(nrow(d))
  plogis <- function(x) x^2
  fit_y <- stats::glm(Y ~ X + M, data = d)
  fit_m <- stats::glm(M ~ X + plogis(z), data = d)
  ex <- extract_mediation(fit_m, treatment = "X", mediator = "M",
                          model_y = fit_y, data = d)
  expect_error(.design_matrices(ex), "namespace-qualified")
  formula_ex <- pmed(Y ~ X + M, M ~ X + plogis(z), d, "X", "M",
                     method = "plugin")@source_extract
  expect_equal(unname(.design_matrices(formula_ex)$m[, "plogis(z)"]), d$z^2)

  fit_m <- stats::glm(M ~ X + stats::plogis(z), data = d)
  ex <- extract_mediation(fit_m, treatment = "X", mediator = "M",
                          model_y = fit_y, data = d)
  expect_equal(.design_matrices(ex)$m[, "stats::plogis(z)"], stats::plogis(d$z))
  expect_true(pmed(ex, method = "nonparametric_bootstrap", n_boot = 2,
                   seed = 7)@converged)
})

test_that("refit bootstraps refuse a cached design paired with changed data", {
  d <- ce_gauss_data()
  ex <- pmed(Y ~ X + M, M ~ X, d, "X", "M", method = "plugin")@source_extract
  for (method in c("nonparametric_bootstrap", "model_bootstrap")) {
    expect_true(pmed(ex, method = method, n_boot = 2, seed = 7)@converged)
  }
  changed <- ex@data[rev(seq_len(nrow(d))), , drop = FALSE]
  rownames(changed) <- rownames(ex@data)
  ex@data <- changed
  for (method in c("nonparametric_bootstrap", "model_bootstrap")) {
    expect_error(pmed(ex, method = method, n_boot = 2, seed = 7), "data have changed")
  }
})

test_that("an unused numeric column cannot mask an extracted transformation", {
  d <- ce_gauss_data()
  d$z <- stats::rnorm(nrow(d))
  d[["I(z^2)"]] <- stats::rnorm(nrow(d))
  fit_m <- stats::glm(M ~ X + I(z^2), data = d)
  fit_y <- stats::glm(Y ~ X + M, data = d)
  ex <- extract_mediation(fit_m, treatment = "X", mediator = "M",
                          model_y = fit_y, data = d)
  expect_error(.design_matrices(ex), "numeric data column.*transformed predictor")
  formula_ex <- pmed(Y ~ X + M, M ~ X + I(z^2), d, "X", "M",
                     method = "plugin")@source_extract
  expect_equal(unname(.design_matrices(formula_ex)$m[, "I(z^2)"]), d$z^2)
  fit_m <- stats::glm(M ~ X + `I(z^2)`, data = d)
  ex <- extract_mediation(fit_m, treatment = "X", mediator = "M",
                          model_y = fit_y, data = d)
  expect_equal(.design_matrices(ex)$m[, "`I(z^2)`"], d[["I(z^2)"]])
})

test_that("refit bootstraps detect by-reference changes to cached design data", {
  skip_if_not_installed("data.table")
  d <- data.table::as.data.table(ce_gauss_data())
  ex <- pmed(Y ~ X + M, M ~ X, d, "X", "M", method = "plugin")@source_extract
  restored <- unserialize(serialize(ex, NULL))
  expect_true(pmed(restored, method = "nonparametric_bootstrap", n_boot = 2,
                   seed = 7)@converged)

  stored_data <- ex@data
  expect_equal(ex@data$X[1L], 1)
  data.table::setorderv(stored_data, "X")
  expect_equal(ex@data$X[1L], 0)
  expect_error(.design_matrices(ex), "data have changed")
  expect_error(pmed(ex, method = "nonparametric_bootstrap", n_boot = 2, seed = 7),
               "data have changed")
})
