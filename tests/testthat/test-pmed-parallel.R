# Parallel (joint) P_med: dispatch, estimand, four methods, guards

# ---- Dispatch & basic structure ----

test_that("pmed(ParallelMediationData) dispatches and labels the method", {
  data <- generate_parallel_data(n = 800, seed = 101)
  ex <- extract_parallel(data)
  res <- pmed(ex, method = "plugin")
  expect_s7_class(res, PmedResult)
  expect_identical(res@method, "plugin")
  expect_true(is.na(res@n_boot))
  expect_length(res@boot_estimates, 0)
})

# ---- Estimand correctness ----

test_that(".pmed_parallel_closed reduces to the single-mediator formula at k=1", {
  a <- 0.5; b <- 0.6; sm <- 0.9; sy <- 1.1; delta <- 1
  single <- as.numeric(stats::pnorm(a * b / sqrt(2 * (b^2 * sm^2 + sy^2))))
  par <- .pmed_parallel_closed(a, b, sm, sy, delta)
  expect_equal(par, single, tolerance = 1e-12)
})

test_that("plugin joint P_med matches the independent brute-force simulator", {
  data <- generate_parallel_data(
    n = 4000, a_vec = c(0.5, 0.4), b_vec = c(0.5, 0.6),
    c_prime = 0.3, seed = 102
  )
  ex <- extract_parallel(data)
  res <- pmed(ex, method = "plugin")
  orc <- oracle_parallel_pmed(
    ex@a_paths, ex@b_paths, ex@sigma_mediators, ex@sigma_y,
    delta = 1, n_sim = 3e6, seed = 7
  )
  expect_equal(res@estimate, orc, tolerance = 0.01)
})

test_that("joint P_med is invariant to the direct effect c'", {
  d0 <- generate_parallel_data(n = 1500, c_prime = 0.0, seed = 103)
  d5 <- generate_parallel_data(n = 1500, c_prime = 5.0, seed = 103)
  e0 <- pmed(extract_parallel(d0), method = "plugin")@estimate
  e5 <- pmed(extract_parallel(d5), method = "plugin")@estimate
  expect_equal(e0, e5, tolerance = 1e-8)
})

test_that("indirect effect equals sum(a_j b_j)", {
  data <- generate_parallel_data(n = 1200, seed = 104)
  ex <- extract_parallel(data)
  res <- pmed(ex, method = "plugin")
  expect_equal(res@ie_estimate, sum(ex@a_paths * ex@b_paths), tolerance = 1e-10)
})

test_that("reversing the contrast reflects joint P_med to 1 - P_med", {
  data <- generate_parallel_data(n = 1500, seed = 105)
  ex <- extract_parallel(data)
  fwd <- pmed(ex, method = "plugin", x_ref = 0, x_value = 1)
  rev <- pmed(ex, method = "plugin", x_ref = 1, x_value = 0)
  expect_equal(rev@estimate, 1 - fwd@estimate, tolerance = 1e-10)
})

test_that("three parallel mediators agree with the simulator", {
  data <- generate_parallel_data(
    n = 4000, a_vec = c(0.4, 0.3, 0.5), b_vec = c(0.5, 0.4, 0.3),
    seed = 106
  )
  ex <- extract_parallel(data)
  res <- pmed(ex, method = "plugin")
  orc <- oracle_parallel_pmed(
    ex@a_paths, ex@b_paths, ex@sigma_mediators, ex@sigma_y,
    delta = 1, n_sim = 3e6, seed = 9
  )
  expect_equal(res@estimate, orc, tolerance = 0.012)
})

# ---- Guards ----

test_that("non-Gaussian (missing residual SD) parallel extract errors", {
  data <- generate_parallel_data(n = 600, seed = 107)
  ex <- extract_parallel(data)
  ex@sigma_y <- numeric(0) # mark "not supplied" (non-Gaussian indicator)
  expect_error(pmed(ex, method = "plugin"), "Gaussian")
})

test_that("nonparametric bootstrap errors when data is absent", {
  data <- generate_parallel_data(n = 600, seed = 108)
  ex <- extract_parallel(data)
  ex@data <- NULL
  expect_error(pmed(ex, method = "nonparametric_bootstrap"), "[Dd]ata")
})

# ---- Parametric bootstrap ----

test_that("parametric bootstrap CI brackets the estimate, lies in (0,1), is seeded", {
  data <- generate_parallel_data(n = 1200, seed = 109)
  ex <- extract_parallel(data)
  r1 <- pmed(ex, method = "parametric_bootstrap", n_boot = 600, seed = 1)
  r2 <- pmed(ex, method = "parametric_bootstrap", n_boot = 600, seed = 1)
  expect_gt(r1@ci_lower, 0)
  expect_lt(r1@ci_upper, 1)
  expect_lte(r1@ci_lower, r1@estimate)
  expect_gte(r1@ci_upper, r1@estimate)
  expect_lt(r1@ci_lower, r1@ci_upper)
  expect_identical(r1@ci_lower, r2@ci_lower)
  expect_identical(r1@ci_upper, r2@ci_upper)
})

test_that("parametric bootstrap IE interval excludes 0 for a strong joint effect", {
  data <- generate_parallel_data(
    n = 1500, a_vec = c(0.6, 0.6), b_vec = c(0.6, 0.6), seed = 110
  )
  ex <- extract_parallel(data)
  res <- pmed(ex, method = "parametric_bootstrap", n_boot = 800, seed = 2)
  expect_gt(res@ie_ci_lower, 0)
  expect_lte(res@ie_ci_lower, res@ie_estimate)
  expect_gte(res@ie_ci_upper, res@ie_estimate)
})

# ---- Nonparametric bootstrap ----

test_that("nonparametric bootstrap CI brackets the estimate and is seeded", {
  data <- generate_parallel_data(n = 1200, seed = 111)
  ex <- extract_parallel(data)
  r1 <- pmed(ex, method = "nonparametric_bootstrap", n_boot = 400, seed = 3)
  r2 <- pmed(ex, method = "nonparametric_bootstrap", n_boot = 400, seed = 3)
  expect_gt(r1@ci_lower, 0)
  expect_lt(r1@ci_upper, 1)
  expect_lte(r1@ci_lower, r1@estimate)
  expect_gte(r1@ci_upper, r1@estimate)
  expect_identical(r1@ci_lower, r2@ci_lower)
})

# ---- MBCO ----

test_that("mbco point estimate matches the closed-form joint P_med for independent residuals", {
  data <- generate_parallel_data(n = 2000, seed = 112)
  ex <- extract_parallel(data)
  m <- pmed(ex, method = "mbco")
  p <- pmed(ex, method = "plugin")
  expect_equal(m@estimate, p@diagnostics$parallel$estimate_independent_residuals, tolerance = 1e-8)
  expect_equal(m@ie_estimate, p@ie_estimate, tolerance = 1e-8)
})

test_that("mbco joint interval brackets the estimate, lies in (0,1), deterministic", {
  data <- generate_parallel_data(n = 1500, seed = 113)
  ex <- extract_parallel(data)
  r1 <- pmed(ex, method = "mbco")
  r2 <- pmed(ex, method = "mbco")
  expect_gt(r1@ci_lower, 0)
  expect_lt(r1@ci_upper, 1)
  expect_lte(r1@ci_lower, r1@estimate)
  expect_gte(r1@ci_upper, r1@estimate)
  expect_identical(r1@ci_lower, r2@ci_lower)
  expect_identical(r1@ci_upper, r2@ci_upper)
})

test_that("profiled mbco joint interval matches the full-dimensional oracle", {
  data <- generate_parallel_data(n = 1500, seed = 115)
  ex <- extract_parallel(data)
  res <- pmed(ex, method = "mbco")
  orc <- oracle_parallel_mbco_ci(data, meds = c("M1", "M2"), delta = 1)
  # The estimate assertion is a sanity guard (both paths share the closed form by
  # construction); the CI endpoints are the substantive check -- they come from
  # an independent un-profiled full-dimensional LR inversion in the oracle.
  expect_equal(res@estimate, unname(orc["estimate"]), tolerance = 1e-6)
  expect_equal(res@ci_lower, unname(orc["lower"]), tolerance = 0.02)
  expect_equal(res@ci_upper, unname(orc["upper"]), tolerance = 0.02)
})

test_that("mbco joint interval reflects under a reversed contrast", {
  data <- generate_parallel_data(n = 1500, seed = 113)
  ex <- extract_parallel(data)
  fwd <- pmed(ex, method = "mbco", x_ref = 0, x_value = 1)
  rev <- pmed(ex, method = "mbco", x_ref = 1, x_value = 0)
  expect_equal(rev@estimate, 1 - fwd@estimate, tolerance = 1e-6)
  expect_equal(rev@ci_lower, 1 - fwd@ci_upper, tolerance = 1e-8)
  expect_equal(rev@ci_upper, 1 - fwd@ci_lower, tolerance = 1e-8)
})

test_that("mbco IE interval brackets sum(a_j b_j) and excludes 0 for a strong effect", {
  data <- generate_parallel_data(
    n = 1500, a_vec = c(0.6, 0.5), b_vec = c(0.6, 0.5), seed = 116
  )
  ex <- extract_parallel(data)
  res <- pmed(ex, method = "mbco")
  expect_lte(res@ie_ci_lower, res@ie_estimate)
  expect_gte(res@ie_ci_upper, res@ie_estimate)
  expect_gt(res@ie_ci_lower, 0)
  expect_lt(res@ie_ci_lower, res@ie_ci_upper)
})

test_that("mbco errors on a degenerate contrast (x_ref == x_value)", {
  data <- generate_parallel_data(n = 600, seed = 117)
  ex <- extract_parallel(data)
  expect_error(
    pmed(ex, method = "mbco", x_ref = 1, x_value = 1),
    "x_value|x_ref|contrast"
  )
})

test_that("profiled mbco joint interval matches the oracle for three mediators", {
  data <- generate_parallel_data(
    n = 1000, a_vec = c(0.4, 0.3, 0.5), b_vec = c(0.5, 0.4, 0.3), seed = 118
  )
  ex <- extract_parallel(data)
  res <- pmed(ex, method = "mbco")
  orc <- oracle_parallel_mbco_ci(data, meds = c("M1", "M2", "M3"), delta = 1)
  expect_equal(res@estimate, unname(orc["estimate"]), tolerance = 1e-6)
  expect_equal(res@ci_lower, unname(orc["lower"]), tolerance = 0.025)
  expect_equal(res@ci_upper, unname(orc["upper"]), tolerance = 0.025)
})

test_that("all methods handle covariates in the parallel mediator/outcome models", {
  data <- generate_parallel_data(n = 1500, n_cov = 1, seed = 119)
  ex <- extract_parallel(data, covariates = "C1")
  plug <- pmed(ex, method = "plugin")
  par <- pmed(ex, method = "parametric_bootstrap", n_boot = 400, seed = 1)
  npar <- pmed(ex, method = "nonparametric_bootstrap", n_boot = 200, seed = 1)
  mb <- pmed(ex, method = "mbco")
  # Plugin point estimate matches the simulator built from the covariate-adjusted
  # path estimates.
  orc <- oracle_parallel_pmed(
    ex@a_paths, ex@b_paths, ex@sigma_mediators, ex@sigma_y,
    delta = 1, n_sim = 3e6, seed = 8
  )
  expect_equal(plug@estimate, orc, tolerance = 0.012)
  expect_equal(par@estimate, plug@estimate, tolerance = 0.03)
  expect_equal(npar@estimate, plug@estimate, tolerance = 0.03)
  # MBCO interval valid and brackets the estimate with covariates present.
  expect_gt(mb@ci_lower, 0)
  expect_lt(mb@ci_upper, 1)
  expect_lte(mb@ci_lower, mb@estimate)
  expect_gte(mb@ci_upper, mb@estimate)
})

test_that("parametric bootstrap works on a lavaan-sourced parallel extract", {
  skip_if_not_installed("lavaan")
  data <- generate_parallel_data(n = 1200, seed = 120)
  ex <- extract_parallel_lavaan(data, meds = c("M1", "M2"))
  skip_if(is.null(ex), "lavaan parallel extraction unavailable")
  # The structural aliases a{j}/b{j} (present in both lm and lavaan extracts)
  # make the parametric draw source-agnostic; this errored before the fix.
  res <- pmed(ex, method = "parametric_bootstrap", n_boot = 400, seed = 1)
  expect_s7_class(res, PmedResult)
  expect_gt(res@ci_lower, 0)
  expect_lt(res@ci_upper, 1)
  expect_lte(res@ci_lower, res@ci_upper)
})

test_that("Gaussian guard fires on a non-Gaussian mediator and on non-plugin entry", {
  data <- generate_parallel_data(n = 600, seed = 122)
  ex <- extract_parallel(data)
  ex@sigma_mediators <- c(ex@sigma_mediators[1], NA_real_) # one non-Gaussian M
  expect_error(pmed(ex, method = "plugin"), "Gaussian")
  expect_error(pmed(ex, method = "parametric_bootstrap"), "Gaussian")
  expect_error(pmed(ex, method = "nonparametric_bootstrap"), "Gaussian")
  expect_error(pmed(ex, method = "mbco"), "Gaussian")
})

# ---- Failed draws and failed profile fits (Codex adversarial review, 2026-12-15) ----

.rare_treatment_extract <- function() {
  data <- generate_parallel_data(n = 80, seed = 301)
  data$X <- c(1, rep(0, nrow(data) - 1L)) # a single treated row
  extract_parallel(data)
}

test_that("nonparametric bootstrap withholds the interval when too many draws lose the treated row", {
  ex <- .rare_treatment_extract()
  r <- pmed(ex, method = "nonparametric_bootstrap", n_boot = 300, seed = 5)
  d <- r@diagnostics
  expect_false(r@converged)
  expect_true(is.na(r@ci_lower) && is.na(r@ci_upper))
  expect_equal(d$n_requested, 300L)
  expect_lt(d$n_valid, ceiling(0.99 * 300))
  expect_gt(d$failures[["rank_loss"]], 0L)
  expect_equal(d$n_valid + sum(d$failures), 300L)
  expect_identical(d$interval_status, "bootstrap_incomplete")
  # the point estimate falls back to the plugin value, not the selected draws
  expect_equal(r@estimate, pmed(ex, method = "plugin")@estimate)
})

test_that("a complete parallel bootstrap reports every draw as valid", {
  ex <- extract_parallel(generate_parallel_data(n = 600, seed = 302))
  for (m in c("parametric_bootstrap", "nonparametric_bootstrap")) {
    r <- pmed(ex, method = m, n_boot = 200, seed = 6)
    expect_true(r@converged, info = m)
    expect_equal(r@diagnostics$n_valid, 200L, info = m)
    expect_equal(sum(r@diagnostics$failures), 0L, info = m)
    expect_false(anyNA(r@boot_estimates), info = m)
  }
})

test_that("a parallel bootstrap with no valid draw errors", {
  testthat::local_mocked_bindings(
    .pmed_parallel_closed = function(...) NaN
  )
  ex <- extract_parallel(generate_parallel_data(n = 300, seed = 303))
  expect_error(pmed(ex, method = "parametric_bootstrap", n_boot = 50, seed = 1),
               "no valid draws")
})

test_that("mbco joint interval is invariant to the outcome units", {
  skip_if_not_installed("nloptr")
  data <- generate_parallel_data(n = 800, seed = 304)
  small <- data
  small$Y <- small$Y * 1e-5 # outcome variance far below the old absolute floor
  r1 <- pmed(extract_parallel(data), method = "mbco")
  r2 <- pmed(extract_parallel(small), method = "mbco")
  expect_true(r1@converged)
  expect_true(r2@converged)
  expect_equal(r2@ci_lower, r1@ci_lower, tolerance = 1e-7)
  expect_equal(r2@ci_upper, r1@ci_upper, tolerance = 1e-7)
  big <- data
  big$Y <- big$Y * 1e5
  r3 <- pmed(extract_parallel(big), method = "mbco")
  expect_equal(r3@ci_lower, r1@ci_lower, tolerance = 1e-7)
  expect_equal(r3@ci_upper, r1@ci_upper, tolerance = 1e-7)
})

test_that("mbco checks each joint endpoint against the likelihood-ratio cutoff", {
  skip_if_not_installed("nloptr")
  r <- pmed(extract_parallel(generate_parallel_data(n = 1500, seed = 113)), method = "mbco")
  expect_identical(r@diagnostics$pmed$status, "ok")
  expect_true(r@diagnostics$pmed$verified)
  expect_true(r@converged)
})

# ---- Second review round (Codex and probmed-reviewer, 2026-12-15) ----

test_that("nonparametric bootstrap counts a collinear covariate as rank loss", {
  data <- generate_parallel_data(n = 80, n_cov = 1, seed = 307)
  data$C1 <- c(1, rep(0, nrow(data) - 1L)) # sparse covariate: resamples without it alias C1
  ex <- extract_parallel(data, covariates = "C1")
  r <- pmed(ex, method = "nonparametric_bootstrap", n_boot = 300, seed = 7)
  expect_false(r@converged)
  expect_gt(r@diagnostics$failures[["rank_loss"]], 0L)
  expect_identical(r@diagnostics$point_method, "plugin")
  expect_true(is.na(r@ci_lower))
})

test_that("mbco is invariant to the mediator and treatment units", {
  skip_if_not_installed("nloptr")
  data <- generate_parallel_data(n = 800, seed = 308)
  base <- pmed(extract_parallel(data), method = "mbco")
  small_m <- data
  small_m[c("M1", "M2")] <- small_m[c("M1", "M2")] * 1e-9
  r <- pmed(extract_parallel(small_m), method = "mbco")
  expect_equal(r@ci_lower, base@ci_lower, tolerance = 1e-7)
  expect_equal(r@ci_upper, base@ci_upper, tolerance = 1e-7)
  # The product of the paths does not depend on the mediator's units.
  expect_equal(c(r@ie_ci_lower, r@ie_ci_upper), c(base@ie_ci_lower, base@ie_ci_upper), tolerance = 1e-7)
})


# --- Review findings (2026-12-15): refit eligibility, residual correlation, small contrast ---

test_that("mbco returns a verified interval for a small treatment contrast", {
  d <- generate_parallel_data(n = 800, seed = 3)
  ex <- extract_parallel(d)
  for (delta in c(0.1, 0.01)) {
    r <- pmed(ex, method = "mbco", x_ref = 0, x_value = delta)
    expect_true(r@converged, info = paste("delta =", delta))
    expect_true(r@ci_lower < r@estimate && r@estimate < r@ci_upper, info = paste("delta =", delta))
    # The interval is about the delta-method scale of P_med (within a factor of two).
    prep <- .mbco_prep_parallel(ex, 0, delta)
    den <- sqrt(2 * sum(prep$b_hat^2 * prep$Vm_hat) + 2 * prep$Vy_hat)
    wald <- 2 * 1.96 * stats::dnorm(stats::qnorm(r@estimate)) * delta * prep$sd_ie / den
    expect_gt(r@ci_upper - r@ci_lower, 0.5 * wald)
    expect_lt(r@ci_upper - r@ci_lower, 2 * wald)
  }
})

test_that("parallel inference refuses a fit that the refit cannot reproduce", {
  d <- generate_parallel_data(n = 400, seed = 5)
  ex <- extract_parallel(d)
  # Data that no longer match the supplied fit (as with weights or a changed estimator).
  bad <- ex
  bad@data$Y <- bad@data$Y + 2 * bad@data$M1
  expect_error(pmed(bad, method = "nonparametric_bootstrap", n_boot = 20, seed = 1),
               "reproduce")
  expect_error(pmed(bad, method = "mbco"), "reproduce")
  # The same eligibility message names the reason for a missing treatment term.
  no_tx <- ex
  no_tx@outcome_predictors <- setdiff(no_tx@outcome_predictors, no_tx@treatment)
  expect_error(pmed(no_tx, method = "mbco"), "treatment")
  # A faithful fit still runs.
  expect_no_error(pmed(ex, method = "nonparametric_bootstrap", n_boot = 20, seed = 1))
})

test_that("correlated mediator residuals enter P_med, and both probabilities are recorded", {
  set.seed(1)
  n <- 3000
  rho <- 0.8
  X <- stats::rnorm(n)
  e <- cbind(stats::rnorm(n), 0)
  e[, 2] <- rho * e[, 1] + sqrt(1 - rho^2) * stats::rnorm(n)
  d <- data.frame(X = X, M1 = 0.5 * X + e[, 1], M2 = 0.4 * X + e[, 2])
  d$Y <- 0.3 * X + d$M1 + d$M2 + stats::rnorm(n)
  ex <- extract_parallel(d)
  expect_no_warning(res <- pmed(ex, method = "plugin"))
  diag <- res@diagnostics$parallel
  expect_gt(diag$max_abs_residual_correlation, 0.7)
  # The full-covariance probability is the simulated truth (0.617), not the independent kernel's.
  expect_equal(diag$estimate_with_residual_correlation, 0.617, tolerance = 0.01)
  expect_identical(res@estimate, diag$estimate_with_residual_correlation)
  expect_gt(diag$estimate_independent_residuals - res@estimate, 0.02)
  # Independent residuals stay silent and record the diagnostic.
  ex0 <- extract_parallel(generate_parallel_data(n = 3000, seed = 2))
  expect_no_warning(res0 <- pmed(ex0, method = "plugin"))
  expect_lt(res0@diagnostics$parallel$max_abs_residual_correlation, 0.1)
})


test_that("mbco profile is smooth through the null and the two intervals agree on it", {
  # Near-null data (S_hat about 1.4 sd from 0): the profile at q = 0 is the S = 0 fit, and
  # moving q a hair away must not jump, in either direction.
  d <- generate_parallel_data(n = 800, a_vec = c(0.02, 0.01), b_vec = c(0.5, 0.6), seed = 1)
  ex <- extract_parallel(d)
  prep <- .mbco_prep_parallel(ex, 0, 1)
  lr <- function(q) 2 * (prep$ll_free - .mbco_ll_constrained_pmed_parallel(prep, q))
  lr0 <- 2 * (prep$ll_free - .mbco_ll_constrained_ie_parallel(prep, 0))
  expect_equal(lr(0), lr0, tolerance = 1e-3)
  for (q in c(1e-4, 7.6e-4, 8e-4, 3e-3)) {
    expect_equal(lr(q), lr0, tolerance = 0.5, info = paste("q =", q))
    expect_equal(lr(-q), lr0, tolerance = 0.8, info = paste("q =", -q))
  }
  expect_false(anyNA(c(lr(1e-3), lr(-1e-3), lr(2e-3), lr(-2e-3))))
  # P_med = 0.5 and an indirect effect of 0 are the same null, so a verified P_med interval
  # holds 0.5 exactly when the verified indirect-effect interval holds 0.
  res <- pmed(ex, method = "mbco")
  expect_true(res@converged)
  expect_equal(res@ci_lower < 0.5 && 0.5 < res@ci_upper,
               res@ie_ci_lower < 0 && 0 < res@ie_ci_upper)
})

test_that("the reproducibility check does not depend on measurement units", {
  d <- generate_parallel_data(n = 500, seed = 6)
  d$M1 <- d$M1 * 1e-3  # a_1 about 5e-4, b_1 about 5e2
  ex <- extract_parallel(d)
  expect_no_error(pmed(ex, method = "nonparametric_bootstrap", n_boot = 20, seed = 1))
  bad <- ex
  bad@a_paths[1] <- bad@a_paths[1] * 1.4
  expect_error(pmed(bad, method = "nonparametric_bootstrap", n_boot = 20, seed = 1), "reproduce")
})

lavaan_variants <- list(
  ml = list(),
  wishart = list(likelihood = "wishart"),
  eqs = list(mimic = "EQS")
)

test_that("the parallel reproducibility check accepts the lavaan ML, Wishart and EQS residual SD conventions", {
  skip_if_not_installed("lavaan")
  d <- generate_parallel_data(n = 200, seed = 3)
  for (nm in names(lavaan_variants)) {
    ex <- do.call(extract_parallel_lavaan, c(list(d, meds = c("M1", "M2")), lavaan_variants[[nm]]))
    skip_if(is.null(ex), "lavaan parallel extraction unavailable")
    for (method in c("nonparametric_bootstrap", "mbco")) {
      expect_no_error(probmed:::.pmed_parallel_require_reproducible(ex, method))
    }
  }
})

test_that("lavaan ML, Wishart and EQS parallel fits give nonparametric bootstrap and MBCO intervals", {
  skip_on_cran()
  skip_if_not_installed("lavaan")
  d <- generate_parallel_data(n = 200, seed = 3)
  for (nm in names(lavaan_variants)) {
    ex <- do.call(extract_parallel_lavaan, c(list(d, meds = c("M1", "M2")), lavaan_variants[[nm]]))
    skip_if(is.null(ex), "lavaan parallel extraction unavailable")
    boot <- pmed(ex, method = "nonparametric_bootstrap", n_boot = 20, seed = 1)
    expect_true(is.finite(boot@ci_lower) && is.finite(boot@ci_upper), info = nm)
    expect_lte(boot@ci_lower, boot@ci_upper)
    mb <- pmed(ex, method = "mbco")
    expect_true(mb@converged, info = nm)
    expect_true(mb@ci_lower < mb@estimate && mb@estimate < mb@ci_upper, info = nm)
  }
})

test_that("a lavaan GLS parallel fit stops exactly when a residual SD leaves the accepted band", {
  skip_on_cran()
  skip_if_not_installed("lavaan")
  # The parallel model fixes the mediator residual covariance at 0, so it is overidentified and
  # the GLS mediator residual variances absorb the sample residual correlation: the coefficients
  # match OLS, the outcome variance is the n - 1 one, but a mediator variance can fall below
  # RSS / n (variance ratio to RSS / n: minimum 0.972 over seeds 1 to 20 and 0.901 over seeds 1
  # to 200 at n = 200; 9 of the first 20 seeds stop). The band is computed here from lm()
  # deviances, not through the helper, and a seed whose ratio is within 1e-3 of a band edge is
  # not asserted (seed 2 sits 2.7e-4 from the lower edge).
  n <- 200
  tol <- 1e-3
  n_stop <- 0L
  n_pass <- 0L
  for (s in 1:6) {
    d <- generate_parallel_data(n = n, seed = s)
    ex <- extract_parallel_lavaan(d, meds = c("M1", "M2"), estimator = "GLS")
    skip_if(is.null(ex), "lavaan parallel extraction unavailable")
    fits <- list(stats::lm(M1 ~ X, d), stats::lm(M2 ~ X, d), stats::lm(Y ~ X + M1 + M2, d))
    sigma_given <- c(ex@sigma_mediators, ex@sigma_y)
    rss <- vapply(fits, stats::deviance, numeric(1))
    p <- vapply(fits, function(f) length(stats::coef(f)), numeric(1))
    ratio <- sigma_given^2 / (rss / n)  # variance relative to RSS / n
    lo <- 1 - tol
    hi <- n / (n - p) * (1 + tol)
    inside <- all(ratio >= lo & ratio <= hi)
    near_edge <- min(abs(ratio - lo), abs(ratio - hi)) < tol
    for (method in c("nonparametric_bootstrap", "mbco")) {
      res <- tryCatch(
        {
          probmed:::.pmed_parallel_require_reproducible(ex, method)
          "pass"
        },
        error = function(e) conditionMessage(e)
      )
      stopped <- !identical(res, "pass")
      info <- paste("seed", s, method, "ratios", paste(round(ratio, 5), collapse = "/"))
      if (stopped) {
        expect_match(res, "does not reproduce", fixed = TRUE, info = info)
        # The slopes match OLS, so the message points at the residual SDs and names the GLS cause.
        expect_match(res, "lavaan `estimator = \"GLS\"`", fixed = TRUE, info = info)
        n_stop <- n_stop + 1L
      } else {
        n_pass <- n_pass + 1L
      }
      if (!near_edge) expect_identical(stopped, !inside, info = info)
    }
    if (!near_edge && inside) {
      # A fit that passes must give a usable interval.
      boot <- pmed(ex, method = "nonparametric_bootstrap", n_boot = 20, seed = 1)
      expect_true(is.finite(boot@ci_lower) && is.finite(boot@ci_upper), info = paste("seed", s))
      expect_lte(boot@ci_lower, boot@ci_upper)
      mb <- pmed(ex, method = "mbco")
      expect_true(mb@converged, info = paste("seed", s))
      expect_true(is.finite(mb@ci_lower) && is.finite(mb@ci_upper), info = paste("seed", s))
      expect_true(mb@ci_lower < mb@estimate && mb@estimate < mb@ci_upper, info = paste("seed", s))
    }
  }
  expect_gt(n_stop, 0L)
  expect_gt(n_pass, 0L)
})

test_that("parallel residual SD band: inside [RSS/n, RSS/(n - p)] widened by 1e-3 passes, 2e-3 outside stops", {
  d <- generate_parallel_data(n = 400, seed = 5)
  ex <- extract_parallel(d)
  n <- nrow(d)
  for (side in c("M1", "M2", "Y")) {
    fit <- if (side == "Y") {
      stats::lm(Y ~ X + M1 + M2, d)
    } else {
      stats::lm(stats::reformulate("X", response = side), d)
    }
    rss <- stats::deviance(fit)
    p <- length(stats::coef(fit))
    lo <- rss / n
    hi <- rss / (n - p)
    with_sd <- function(sigma) {
      e <- ex
      if (side == "Y") e@sigma_y <- sigma else e@sigma_mediators[match(side, e@mediators)] <- sigma
      e
    }
    ok <- function(sigma) {
      expect_no_error(probmed:::.pmed_parallel_require_reproducible(with_sd(sigma), "nonparametric_bootstrap"))
    }
    bad <- function(sigma) {
      expect_error(
        probmed:::.pmed_parallel_require_reproducible(with_sd(sigma), "nonparametric_bootstrap"),
        "reproduce"
      )
    }
    ok(sqrt(hi))
    ok(sqrt(lo))
    ok(sqrt(rss / (n - 1)))
    ok(sqrt(lo * (1 - 5e-4)))
    bad(sqrt(lo * (1 - 2e-3)))
    ok(sqrt(hi * (1 + 5e-4)))
    bad(sqrt(hi * (1 + 2e-3)))
  }
})

test_that("parallel inference still stops on weights that leave the slopes unchanged and on a changed scale", {
  set.seed(8)
  n <- 400
  d <- data.frame(X = stats::rbinom(n, 1, 0.5))
  d$M1 <- 0.5 * d$X + stats::rnorm(n)
  d$M2 <- 0.4 * d$X + stats::rnorm(n)
  d$Y <- 0.3 * d$X + 0.5 * d$M1 + 0.6 * d$M2 + stats::rnorm(n)
  d$w <- ifelse(d$X == 1, 3, 1)
  d$w4 <- 4
  ok <- extract_parallel(d)
  expect_no_error(probmed:::.pmed_parallel_require_reproducible(ok, "nonparametric_bootstrap"))
  build <- function(w_m = NULL, w_y = NULL) {
    m1 <- if (is.null(w_m)) stats::lm(M1 ~ X, d) else stats::lm(M1 ~ X, d, weights = w)
    m2 <- stats::lm(M2 ~ X, d)
    y <- if (is.null(w_y)) stats::lm(Y ~ X + M1 + M2, d) else stats::lm(Y ~ X + M1 + M2, d, weights = w4)
    extract_unrecorded(
      object = m1, model_y = y, treatment = "X", mediator = c("M1", "M2"),
      mediator_models = list(m2), structure = "parallel", data = d
    )
  }
  # Weights constant within treatment groups: the slope and intercept equal the OLS ones,
  # so the path check passes and only the residual SD betrays the weighted fit.
  ex_m <- build(w_m = TRUE)
  expect_equal(ex_m@a_paths, ok@a_paths, tolerance = 1e-10)
  expect_error(pmed(ex_m, method = "nonparametric_bootstrap", n_boot = 20, seed = 1), "reproduce")
  expect_error(pmed(ex_m, method = "mbco"), "reproduce")
  # A constant weight leaves every outcome coefficient unchanged and doubles its SD.
  ex_y <- build(w_y = TRUE)
  expect_equal(ex_y@b_paths, ok@b_paths, tolerance = 1e-10)
  expect_error(pmed(ex_y, method = "nonparametric_bootstrap", n_boot = 20, seed = 1), "reproduce")
  expect_error(pmed(ex_y, method = "mbco"), "reproduce")
  # A changed outcome scale in the extract (data and paths untouched).
  scaled <- ok
  scaled@sigma_y <- 1.5 * scaled@sigma_y
  expect_error(probmed:::.pmed_parallel_require_reproducible(scaled, "mbco"), "reproduce")
})

test_that("an unchecked residual correlation is recorded, not silent", {
  d <- generate_parallel_data(n = 400, seed = 7)
  d$G <- factor(sample(c("a", "b", "c"), nrow(d), replace = TRUE))
  ex <- extract_parallel(d, covariates = "factor(G)")
  res <- suppressWarnings(pmed(ex, method = "plugin"))
  expect_false(res@diagnostics$parallel$residual_correlation_checked)
  expect_match(res@diagnostics$parallel$reason, "rebuilt")
})


test_that("mbco returns a verified interval for a contrast of 1e-5", {
  ex <- extract_parallel(generate_parallel_data(n = 800, seed = 3))
  r <- pmed(ex, method = "mbco", x_ref = 0, x_value = 1e-5)
  expect_true(r@converged)
  expect_true(r@ci_lower < r@estimate && r@estimate < r@ci_upper)
  expect_lt(r@ci_upper - r@ci_lower, 1e-5)
})

test_that("print and summary have one line on the residuals, and more only when it matters", {
  set.seed(1)
  n <- 3000
  X <- stats::rnorm(n)
  e1 <- stats::rnorm(n)
  e2 <- 0.8 * e1 + 0.6 * stats::rnorm(n)
  d <- data.frame(X = X, M1 = 0.5 * X + e1, M2 = 0.4 * X + e2)
  d$Y <- 0.3 * X + d$M1 + d$M2 + stats::rnorm(n)
  res <- suppressWarnings(pmed(extract_parallel(d), method = "plugin"))
  expect_output(print(res), "residual correlation: largest \\|r\\| = 0\\.[0-9]+")
  expect_output(print(res), "P_med with it = 0\\.6[0-9]{2}")
  expect_output(summary(res), "residual correlation: largest")
  # Hardly correlated: only the line that says where the correlation comes from.
  ok <- pmed(extract_parallel(generate_parallel_data(n = 3000, seed = 2)), method = "plugin")
  out <- paste(utils::capture.output(print(ok)), collapse = "\n")
  expect_false(grepl("residual correlation", out))
  expect_match(out, "Mediator residuals: correlation from the data \\(largest \\|r\\| = 0\\.0[0-9]\\)\\.")
  # A check that could not run says so.
  d$G <- factor(sample(c("a", "b", "c"), n, replace = TRUE))
  un <- suppressWarnings(pmed(extract_parallel(d, covariates = "factor(G)"), method = "plugin"))
  expect_output(print(un), "Mediator residuals: taken as uncorrelated \\(.+\\)\\.")
})


# --- Second adversarial review (Codex, 2026-12-15) ---

test_that("a converged inferior optimum cannot inflate the mbco profile (orthogonal design)", {
  # Orthogonal, centered X and unit-mean-square residuals, b2 = 0: the constrained surface has a
  # local optimum that SBPLX converges to while better starts hit the evaluation limit. The
  # profile at q = -0.0048 is 0.8497 (independent BFGS plus Nelder-Mead reference, pinning the
  # other path); the old code returned 4.67 and would reject a feasible value.
  set.seed(1)
  n <- 100
  Q <- qr.Q(qr(cbind(1, matrix(stats::rnorm(n * 6), n))))
  Z <- Q[, -1] * sqrt(n)
  X <- Z[, 1]
  M1 <- 0.15 * X + Z[, 2]
  M2 <- 0.001 * X + Z[, 3]
  d <- data.frame(X = X, M1 = M1, M2 = M2, Y = 0.05 * M1 + Z[, 4])
  prep <- .mbco_prep_parallel(extract_parallel(d), 0, 1)
  lr <- function(q) 2 * (prep$ll_free - .mbco_ll_constrained_pmed_parallel(prep, q))
  v <- lr(-0.0048)
  expect_false(is.na(v))
  expect_lt(v, 0.8497 + 0.05)  # never above the true profile (reference 0.8497: independent BFGS + Nelder-Mead)
  expect_equal(v, 0.8497, tolerance = 0.02)
  # The old search withheld this interval on some platforms.
  r <- pmed(extract_parallel(d), method = "mbco")
  expect_true(r@converged)
  expect_true(r@ci_lower < r@estimate && r@estimate < r@ci_upper)
})

test_that("mbco gives a verified interval on a non-degenerate design", {
  # n = 400, both b paths clearly nonzero. Over n = 200 and 400 and seeds 1 to 5 every fit
  # converged (10 of 10) with both endpoints "root", so the single seed is not borderline.
  d <- generate_parallel_data(n = 400, seed = 1)
  ex <- extract_parallel(d)
  r <- pmed(ex, method = "mbco")
  sc <- r@diagnostics$pmed
  why <- paste("ci = [", r@ci_lower, ",", r@ci_upper, "], status =", sc$status,
               ", endpoint_status =", paste(sc$endpoint_status, collapse = "/"))
  expect_true(r@converged, info = why)
  expect_true(isTRUE(sc$verified), info = why)
  expect_identical(sc$status, "ok", info = why)
  expect_identical(unname(sc$endpoint_status), c("root", "root"), info = why)
  expect_true(all(is.finite(c(r@ci_lower, r@ci_upper))), info = why)
  expect_true(r@ci_lower < r@estimate && r@estimate < r@ci_upper, info = why)
})

test_that("the refit check compares residual SDs, not only slopes", {
  d <- generate_parallel_data(n = 400, seed = 9)
  ex <- extract_parallel(d)
  # Same OLS slopes, ten times the outcome residual SD.
  fit <- stats::lm(Y ~ X + M1 + M2, d)
  bad <- ex
  bad@data$Y <- stats::fitted(fit) + 10 * stats::residuals(fit)
  expect_error(pmed(bad, method = "nonparametric_bootstrap", n_boot = 20, seed = 1), "residual SD")
  expect_error(pmed(bad, method = "mbco"), "residual SD")
  expect_no_error(pmed(ex, method = "nonparametric_bootstrap", n_boot = 20, seed = 1))
})

test_that("the residual check survives an outcome-only factor and missing rows", {
  set.seed(4)
  n <- 600
  d <- generate_parallel_data(n = n, seed = 10)
  d$G <- factor(sample(c("a", "b", "c"), n, replace = TRUE))
  extract_with <- function(data) {
    meds <- c("M1", "M2")
    m_models <- lapply(meds, function(m) stats::lm(stats::reformulate("X", response = m), data = data))
    y_model <- stats::lm(Y ~ X + M1 + M2 + G, data = data)  # G is in the outcome model only
    medfit::extract_mediation(
      object = m_models[[1]], model_y = y_model, treatment = "X", mediator = meds,
      mediator_models = m_models[-1], structure = "parallel", data = data
    )
  }
  # An outcome-only factor cannot be rebuilt from coefficient names, but the check only needs the
  # mediator models, so it still runs.
  res <- suppressWarnings(pmed(extract_with(d), method = "plugin"))
  expect_true(res@diagnostics$parallel$residual_correlation_checked)
  # Rows dropped from one mediator model do not abort the check.
  d_na <- d
  d_na$M1[sample(n, 15)] <- NA
  # pmed() stops on models fitted to different rows (#218), so call the diagnostic itself.
  ex_na <- suppressWarnings(extract_with(d_na))
  expect_error(pmed(ex_na, method = "plugin"), "different rows")
  res_na <- suppressWarnings(probmed:::.pmed_parallel_residual_check(
    probmed:::.pmed_parallel_plugin(ex_na, 0, 1), ex_na, 0, 1))
  expect_true(is.list(res_na@diagnostics$parallel))
  expect_true(is.finite(res_na@estimate))
})

# ---- Reproducibility message ----

test_that("the GLS hint appears only when the slopes match and a residual SD does not", {
  d <- generate_parallel_data(n = 200, seed = 1)
  ex <- extract_parallel(d)
  # Slopes off: the message is the general one, without the GLS hint.
  bad <- ex
  bad@a_paths <- bad@a_paths * 1.05
  msg <- tryCatch(probmed:::.pmed_parallel_require_reproducible(bad, "mbco"), error = conditionMessage)
  expect_match(msg, "does not reproduce", fixed = TRUE)
  expect_false(grepl("GLS", msg, fixed = TRUE))
  # Slopes right, a residual SD scaled by 10%: the hint appears.
  off <- ex
  off@sigma_y <- off@sigma_y * 1.1
  msg2 <- tryCatch(probmed:::.pmed_parallel_require_reproducible(off, "mbco"), error = conditionMessage)
  expect_match(msg2, "does not reproduce", fixed = TRUE)
  expect_match(msg2, "lavaan `estimator = \"GLS\"`", fixed = TRUE)
})
