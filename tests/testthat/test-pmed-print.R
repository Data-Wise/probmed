## Coverage for the core PmedResult print/summary/plot methods (methods-print.R)
## and the PmedResult validator branches (classes.R). These are the package's
## primary user-facing output; every other estimator's print method is tested,
## but the flagship pmed() result's was not (methods-print.R was at 0%).

.pp_data <- function(n = 200, seed = 1) {
  set.seed(seed)
  data <- data.frame(X = stats::rnorm(n), C = stats::rnorm(n))
  data$M <- 0.5 * data$X + 0.3 * data$C + stats::rnorm(n)
  data$Y <- 0.4 * data$M + 0.2 * data$X + 0.2 * data$C + stats::rnorm(n)
  data
}

.pp_fit <- function(method, n_boot = 200L, seed = 1) {
  pmed(Y ~ X + M + C, formula_m = M ~ X + C, data = .pp_data(seed = seed),
       treatment = "X", mediator = "M", method = method, n_boot = n_boot)
}

test_that("print() covers the bootstrap result (CI + IE + n_boot branches)", {
  r <- .pp_fit("parametric_bootstrap")
  out <- capture.output(print(r))
  expect_true(any(grepl("P_med", out)))
  expect_true(any(grepl("CI: \\[", out)))          # ci_lower not NA -> CI branch
  expect_true(any(grepl("Natural Indirect Effect (outcome scale):", out, fixed = TRUE)))
  expect_true(any(grepl("Bootstrap samples", out)))# n_boot not NA branch
  expect_true(any(grepl("Interpretation", out)))
})

test_that("print() covers the plugin result (no-CI branch)", {
  r <- .pp_fit("plugin")
  out <- capture.output(print(r))
  expect_true(any(grepl("P_med", out)))
  # plugin has no CI: the "% CI: [" line must be absent
  expect_false(any(grepl("CI: \\[", out)))
})

test_that("summary() covers both the bootstrap-distribution and plain branches", {
  out_boot <- capture.output(summary(.pp_fit("parametric_bootstrap")))
  expect_true(any(grepl("Bootstrap Distribution", out_boot)))
  expect_true(any(grepl("Standard Error", out_boot)))

  out_plug <- capture.output(summary(.pp_fit("plugin")))
  # plugin: no boot_estimates -> distribution block absent, but still prints source
  expect_false(any(grepl("Bootstrap Distribution", out_plug)))
  expect_true(any(grepl("Sample size", out_plug)))
})

test_that("plot() draws for a bootstrap result and errors without a distribution", {
  r_boot <- .pp_fit("parametric_bootstrap")
  tf <- tempfile(fileext = ".pdf")
  grDevices::pdf(tf)
  expect_invisible(plot(r_boot))   # returns invisible(x)
  grDevices::dev.off()
  unlink(tf)

  # plugin has no bootstrap distribution -> the guard must stop()
  expect_error(plot(.pp_fit("plugin")), "No bootstrap distribution")
})

.pp_plot_error <- function(x) conditionMessage(expect_error(plot(x), "No bootstrap distribution"))

test_that("plot() names every bootstrap method for a single mediator without draws (#195)", {
  skip_if_not_installed("nloptr")
  for (method in c("plugin", "mbco")) {
    msg <- .pp_plot_error(.pp_fit(method))
    for (m in c("parametric_bootstrap", "nonparametric_bootstrap", "model_bootstrap")) {
      expect_match(msg, paste0("\"", m, "\""), fixed = TRUE, info = paste(method, m))
    }
    expect_no_match(msg, "@diagnostics", fixed = TRUE)
    expect_match(msg, "need observed mediators", fixed = TRUE)
  }
})

test_that("plot() draws a bootstrap in which only some draws failed", {
  r <- .pp_fit("parametric_bootstrap")
  S7::props(r) <- list(boot_estimates = replace(r@boot_estimates, 1:3, NA_real_))
  tf <- tempfile(fileext = ".pdf")
  grDevices::pdf(tf)
  on.exit({ grDevices::dev.off(); unlink(tf) })
  expect_no_error(plot(r))
})

test_that("plot() leaves out model_bootstrap for a parallel result without draws (#195)", {
  ex <- extract_parallel(generate_parallel_data(n = 200, seed = 101))
  msg <- .pp_plot_error(pmed(ex, method = "plugin"))
  expect_match(msg, "\"parametric_bootstrap\"", fixed = TRUE)
  expect_match(msg, "\"nonparametric_bootstrap\"", fixed = TRUE)
  expect_no_match(msg, "model_bootstrap", fixed = TRUE)
  expect_no_match(msg, "@diagnostics", fixed = TRUE)
  # The advice is right: the parallel method rejects model_bootstrap.
  expect_error(pmed(ex, method = "model_bootstrap", n_boot = 10L))
})

test_that("plot() says that every draw failed when a bootstrap ran (#195)", {
  failed <- list(coef_m = NULL, coef_y = NULL, dy = NULL, eta_y = NULL,
                 sigma_m_hat = NA_real_, sigma_y_hat = NA_real_, reason = "separated")
  r <- with_mocked_bindings(.pp_fit("model_bootstrap", n_boot = 20L),
                            .mb_draw = function(...) failed)
  expect_length(r@boot_estimates, 20L)
  msg <- .pp_plot_error(r)
  expect_match(msg, "none of the 20 draws", fixed = TRUE)
  # Both fields the message points to exist and explain the failure.
  expect_match(msg, "@diagnostics$failures", fixed = TRUE)
  expect_match(msg, "@diagnostics$n_valid", fixed = TRUE)
  expect_identical(r@diagnostics$n_valid, 0L)
  expect_identical(r@diagnostics$failures[["separated"]], 20L)
  # No advice to run another bootstrap.
  expect_no_match(msg, "parametric_bootstrap", fixed = TRUE)
})

test_that("PmedResult validator flags out-of-range estimate and bad ci bounds", {
  # estimate outside [0,1] -> warning branch (classes.R)
  expect_warning(
    PmedResult(estimate = 1.5, ci_lower = NA_real_, ci_upper = NA_real_,
               ci_level = 0.95, method = "plugin", x_ref = 0, x_value = 1,
               source_extract = NULL, converged = TRUE),
    "outside \\[0,1\\]"
  )
  # ci_lower > ci_upper -> validator error branch
  expect_error(
    PmedResult(estimate = 0.5, ci_lower = 0.8, ci_upper = 0.2,
               ci_level = 0.95, method = "plugin", x_ref = 0, x_value = 1,
               source_extract = NULL, converged = TRUE),
    "ci_lower must be"
  )
  # ci_level outside (0,1) -> validator error branch
  expect_error(
    PmedResult(estimate = 0.5, ci_lower = NA_real_, ci_upper = NA_real_,
               ci_level = 1.5, method = "plugin", x_ref = 0, x_value = 1,
               source_extract = NULL, converged = TRUE),
    "ci_level must be"
  )
})

test_that("null-coalescing operator returns fallback only on NULL", {
  `%||%` <- probmed:::`%||%`
  expect_equal(NULL %||% 3, 3)
  expect_equal(5 %||% 3, 5)
  expect_equal(NA %||% 3, NA)  # NA is not NULL -> returns NA
})

test_that("binary print and summary count ties with treatment held fixed", {
  d <- expand.grid(X = 0:1, M = 0:1, Y = 0:1, id = 1:20)
  fit <- pmed(Y ~ X + M, formula_m = M ~ X, data = d,
              family_m = binomial(), family_y = binomial(),
              treatment = "X", mediator = "M", method = "plugin",
              x_ref = 1, x_value = 0, n_sim = 20000, seed = 123)
  # Independent fair binary draws give 1/4 strict wins and 1/2 ties.
  expect_equal(fit@estimate, 0.25 + 0.5 * 0.5, tolerance = 0.02)
  for (out in list(capture.output(print(fit)), capture.output(summary(fit)))) {
    expect_true("  Compare Y(0, M(0)) with Y(0, M(1))." %in% out)
    expect_true("  P_med = P(first outcome is higher) + 0.5 * P(tie)." %in% out)
    expect_false(any(grepl("better off|P[(]Y[(]", out)))
  }
})

test_that("print() shows the outcome-model treatment level and interpretation for an X:M result", {
  d <- .pp_data(n = 300)
  d$Y <- d$Y + 0.3 * d$X * d$M
  fit <- function(outcome_treatment) {
    pmed(Y ~ X + M + X:M, formula_m = M ~ X, data = d, treatment = "X",
         mediator = "M", x_ref = -1, x_value = 2, outcome_treatment = outcome_treatment,
         method = "plugin", n_sim = 2000, seed = 1)
  }
  out_val <- capture.output(print(fit("x_value")))
  expect_true(any(grepl("a * theta_M(h) at h = 2", out_val, fixed = TRUE)))
  expect_true(any(grepl("Compare Y(2, M(2)) with Y(2, M(-1))", out_val, fixed = TRUE)))
  expect_true(any(grepl("outcome_treatment = \"x_value\"", out_val, fixed = TRUE)))
  expect_true(any(grepl("The outcome-model treatment level is X = 2", out_val, fixed = TRUE)))
  expect_false(any(grepl("held at", out_val, fixed = TRUE)))
  out_ref <- capture.output(summary(fit("x_ref")))
  expect_true(any(grepl("a * theta_M(h) at h = -1", out_ref, fixed = TRUE)))
  expect_true(any(grepl("Compare Y(-1, M(2)) with Y(-1, M(-1))", out_ref, fixed = TRUE)))
  expect_true(any(grepl("outcome_treatment = \"x_ref\"", out_ref, fixed = TRUE)))
  # An additive result keeps the original wording.
  out_add <- capture.output(print(.pp_fit("plugin")))
  expect_true(any(grepl("Natural Indirect Effect (outcome scale):", out_add, fixed = TRUE)))
  expect_false(any(grepl("outcome_treatment", out_add)))
})
