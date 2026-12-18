test_that("no-confounding case reduces to the point estimate", {
  s <- pmed_sensitivity(indirect = 0.30, total = 0.50)
  ## b = 0 is on the default symmetric grid (midpoint).
  i0 <- which(abs(s@bias_grid) < 1e-12)
  expect_length(i0, 1L)
  expect_equal(s@p_med_bias[i0], s@p_med)
  expect_equal(s@p_med, 0.30 / 0.50)
})

test_that("known-input numeric checks for bias propagation", {
  s <- pmed_sensitivity(indirect = 0.30, total = 0.50, threshold = 0)
  ## P_med(b) = (0.3 + b) / 0.5
  expect_equal(s@p_med_bias, (0.30 + s@bias_grid) / 0.50)
  ## tipping bias zeroing the indirect effect: b = -indirect.
  expect_equal(s@tipping_indirect, -0.30)
  ## tipping bias for P_med -> 0 : b = 0*total - indirect = -indirect.
  expect_equal(s@tipping_threshold, -0.30)
})

test_that("threshold tipping bias solves (indirect + b)/total = threshold", {
  s <- pmed_sensitivity(indirect = 0.20, total = 0.80, threshold = 0.10)
  b <- s@tipping_threshold
  expect_equal((0.20 + b) / 0.80, 0.10)
  ## explicit value: b = 0.10*0.80 - 0.20 = -0.12
  expect_equal(b, -0.12)
})

test_that("custom bias grid is honored and propagated", {
  g <- c(-0.1, 0, 0.1)
  s <- pmed_sensitivity(indirect = 0.40, total = 1.00, bias_grid = g)
  expect_equal(s@bias_grid, g)
  expect_equal(s@p_med_bias, c(0.30, 0.40, 0.50))
})

test_that("extracts components from an object exposing IIE and OE", {
  fit <- list(IIE = 0.3, OE = 0.5, p_med = 0.6)
  s <- pmed_sensitivity(fit, threshold = 0)
  expect_equal(s@indirect, 0.3)
  expect_equal(s@total, 0.5)
  expect_equal(s@tipping_indirect, -0.3)
})

test_that("direct indirect/total override an object", {
  fit <- list(indirect = 0.3, total = 0.5)
  s <- pmed_sensitivity(fit, indirect = 0.10, total = 0.40)
  expect_equal(s@indirect, 0.10)
  expect_equal(s@total, 0.40)
})

test_that("zero or non-finite denominator errors", {
  expect_error(pmed_sensitivity(indirect = 0.3, total = 0), "undefined")
  expect_error(pmed_sensitivity(indirect = 0.3, total = NA_real_), "undefined")
})

test_that("missing components raise an informative error", {
  expect_error(pmed_sensitivity(object = list(foo = 1)),
               "indirect/total")
})

test_that("print method runs without error", {
  s <- pmed_sensitivity(indirect = 0.3, total = 0.5, threshold = 0,
                        scale = "Delta")
  expect_output(print(s), "sensitivity")
  expect_output(print(s), "Tipping")
})

test_that("the E-value scale label is normalized and the interpreted risk ratio is shown", {
  skip_if_not_installed("EValue")
  for (lab in c("log_rr", "LOG_RR", "log-rr", "logRR", "log RR")) {
    expect_no_error(pmed_sensitivity(indirect = log(1.5), total = log(2), evalue = TRUE,
                                     scale = lab))
  }
  expect_error(pmed_sensitivity(indirect = log(1.5), total = log(2), evalue = TRUE,
                                scale = "log_ratio"), "log risk ratio")
  s <- pmed_sensitivity(indirect = log(1.5), total = log(2), evalue = TRUE, se = 0.1,
                        scale = "log_rr")
  expect_output(print(s), "E-value for RR = exp\\(indirect\\) = 1\\.500")
  # A value that cannot be a log risk ratio stops, whatever the label says.
  expect_error(pmed_sensitivity(indirect = 30, total = 50, evalue = TRUE, scale = "log_rr"),
               "mean difference")
  expect_error(pmed_sensitivity(indirect = Inf, total = 1, evalue = TRUE, scale = "log_rr"))
})

test_that("a declared log risk ratio of a large but possible size warns instead of stopping", {
  skip_if_not_installed("EValue")
  # RR = 2000 (risks of 0.2 and 0.0001) is valid; only an absurd size is refused.
  expect_warning(
    s <- pmed_sensitivity(indirect = log(2000), total = log(2500), evalue = TRUE, scale = "log_rr"),
    class = "probmed_large_risk_ratio"
  )
  expect_true(is.finite(s@evalue[["point"]]))
  expect_error(pmed_sensitivity(indirect = 20, total = 25, evalue = TRUE, scale = "log_rr"),
               "mean difference")
})

test_that("E-value summary needs a log risk-ratio indirect effect and is unit-checked", {
  # A mean difference has no E-value: the figure changes when only the units change.
  expect_error(pmed_sensitivity(indirect = 0.3, total = 0.5, evalue = TRUE),
               "log risk ratio")
  expect_error(pmed_sensitivity(indirect = 30, total = 50, evalue = TRUE, scale = "Delta"),
               "log risk ratio")
  if (requireNamespace("EValue", quietly = TRUE)) {
    s <- pmed_sensitivity(indirect = log(1.5), total = log(2), evalue = TRUE, se = 0.1,
                          scale = "log_rr")
    expect_equal(unname(s@evalue["point"]),
                 unname(EValue::evalues.RR(est = 1.5, lo = exp(log(1.5) - 1.96 * 0.1), hi = NA)["E-values", "point"]))
    # A protective effect works as well.
    p <- pmed_sensitivity(indirect = log(0.6), total = log(0.5), evalue = TRUE, scale = "log_rr")
    expect_true(is.finite(p@evalue[["point"]]))
    # With a standard error, the CI bound for a protective effect is also finite.
    q <- pmed_sensitivity(indirect = log(0.6), total = log(0.5), evalue = TRUE, se = 0.1,
                          scale = "log_rr")
    expect_true(is.finite(q@evalue[["lower"]]))
  } else {
    expect_warning(
      pmed_sensitivity(indirect = 0.3, total = 0.5, evalue = TRUE, scale = "log_rr"),
      "EValue"
    )
  }
})
