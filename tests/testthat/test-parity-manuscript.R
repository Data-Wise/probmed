# Pure pieces of scripts/parity-manuscript.R (parity gate Layer B) and the
# planted defects that each accuracy row must catch. The script itself needs
# RMediation and is a manual release step; it is not run here.

script <- testthat::test_path("..", "..", "scripts", "parity-manuscript.R")
skip_if_not(file.exists(script), "scripts/ is not available (installed or built package)")
source(script, local = TRUE)

test_that("the accuracy tolerances are pinned", {
  expect_identical(
    parity_tolerances(),
    list(pin = 1e-8, sigma = 1e-8, exact = 1e-8, mbco_limit = 1e-6, mbco_lr = 1e-6,
         plugin_n_sim = 2e7, binary_n_sim = 2e6, se_mult = 4)
  )
  # At n_sim = 2e7 the 4 SE band is below the 6.4e-4 gap between the OLS and ML
  # sigma conventions, so the plugin row can see that change.
  p <- 0.679
  expect_lt(4 * sqrt(p * (1 - p) / parity_tolerances()$plugin_n_sim), 6.4e-4)
})

test_that("row statuses follow the kind and the tolerance", {
  expect_identical(parity_row("a", 1, 1.0000001, 1e-6)$status, "PASS")
  expect_identical(parity_row("a", 1, 1.01, 1e-6)$status, "FAIL")
  expect_identical(parity_row("a", NA_real_, 1, 1e-6)$status, "FAIL")
  expect_identical(parity_row("d", 1, 1, 1e-8, "drift")$status, "SAME")
  expect_identical(parity_row("d", 1.1, 1, 1e-8, "drift")$status, "DRIFT")
  expect_identical(parity_row("i", 5, 1, 0, "info")$status, "NOTE")
})

test_that("only a failed accuracy row changes the exit status", {
  ok <- rbind(parity_row("a", 1, 1, 1e-6), parity_row("d", 2, 1, 1e-8, "drift"))
  expect_identical(parity_exit_status(ok), 0L)
  bad <- rbind(ok, parity_row("a2", 2, 1, 1e-6))
  expect_identical(parity_exit_status(bad), 1L)
})

test_that("planted defects fail the rows meant to catch them", {
  k <- parity_imagery_constants()
  d <- parity_generate_standin()
  s <- parity_suff_stats(d)
  # A changed dataset (one row dropped) fails the dataset-pin rows.
  s_drop <- parity_suff_stats(d[-1, ])
  expect_identical(parity_row("n", s_drop$n, s$n, 1e-8)$status, "FAIL")
  expect_identical(parity_row("sse_m", s_drop$sse_m, s$sse_m, 1e-8)$status, "FAIL")
  # The ML sigma fails the sigma-convention row (the plugin row cannot see it).
  sigma_ml <- sqrt(k$sse_m / k$n)
  expect_identical(
    parity_row("sigma_m", sigma_ml, k$sigma_m_ols, 1e-8)$status, "FAIL"
  )
  expect_identical(
    parity_row("sigma_m", k$sigma_m_ols, k$sigma_m_ols, 1e-8)$status, "PASS"
  )
  # A wrong binary reference (off by 5e-3) fails the binary accuracy row, whose
  # tolerance is 4 SE at n_sim = 2e6 (about 1.4e-3).
  b <- 0.6286
  expect_identical(
    parity_row("bin", b, b + 5e-3, 4 * sqrt(b * (1 - b) / 2e6))$status, "FAIL"
  )
  # A limit moved by 1e-5, or a missing (NA) limit, fails the MBCO limit row.
  expect_identical(parity_row("lim", 0.6408966 + 1e-5, 0.6408966, 1e-6)$status, "FAIL")
  expect_identical(parity_row("lim", NA_real_, 0.6408966, 1e-6)$status, "FAIL")
  # At the script's plugin n_sim = 2e7 the 4 SE tolerance is below the ML-sigma shift, so the row can see it.
  ols <- parity_closed_form(k$a, k$b, k$sigma_m_ols, k$sigma_y_ols)
  ml <- parity_closed_form(k$a, k$b, sigma_ml, sqrt(k$sse_y / k$n))
  tol <- 4 * sqrt(ols * (1 - ols) / 2e7)
  expect_gt(ml - ols, tol)
})

test_that("the sensitivity references give the paper's values, and a wrong one fails its row", {
  k <- parity_imagery_constants()
  paper <- parity_baselines()$sensitivity
  expect_identical(paper, c("-0.6" = 0.778802548507, "0.6" = 0.403398280995))
  expect_lt(max(abs(vapply(c(-0.6, 0.6), parity_sensitivity, 0, k = k) - paper)), 1e-10)
  expect_equal(parity_sensitivity_crossing(k), 0.42199, tolerance = 1e-5)
  expect_equal(parity_sensitivity(k, parity_sensitivity_crossing(k)), 0.5, tolerance = 1e-12)
  # The value without confounding is the plug-in.
  expect_identical(parity_sensitivity(k, 0), parity_closed_form(k$a, k$b, k$sigma_m_ols, k$sigma_y_ols))
  # Planted defects: the ML residual SD, and the fitted outcome SD without its correction for rho.
  ml <- replace(k, "sigma_y_ols", sqrt(k$sse_y / k$n))
  expect_identical(parity_row("ml", parity_sensitivity(ml, 0.6), paper[["0.6"]], 1e-8)$status, "FAIL")
  plain <- parity_closed_form(k$a, k$b - 0.6 * k$sigma_y_ols / k$sigma_m_ols, k$sigma_m_ols, k$sigma_y_ols)
  expect_identical(parity_row("plain", plain, paper[["0.6"]], 1e-8)$status, "FAIL")
})

test_that("the raw-data profile gives LR = cutoff at the solver limits and fails a shifted limit", {
  skip_on_cran()
  d <- parity_generate_standin()
  ref <- parity_mbco_interval(parity_suff_stats(d))
  crit <- stats::qchisq(0.95, 1)
  ll_free <- parity_raw_free_ll(d)
  lr <- function(p) 2 * (ll_free - parity_raw_profile_ll(d, p))
  expect_lt(abs(lr(ref[["lower"]]) - crit), 1e-6)
  expect_lt(abs(lr(ref[["upper"]]) - crit), 1e-6)
  # Planted defect: a limit moved by 1e-4 breaks the row.
  expect_gt(abs(lr(ref[["lower"]] + 1e-4) - crit), 1e-6)
  # Planted defect: a perturbed cutoff breaks the row.
  expect_identical(
    parity_row("lr", lr(ref[["lower"]]), crit + 1e-3, 1e-6)$status, "FAIL"
  )
})

test_that("the eight classroom rows are all there, named, and show a changed value as DRIFT", {
  ref <- parity_baselines()$classrooms
  # Table of the supplement, from expected.csv of its replication archive (rounded there to three digits).
  expect_identical(ref, c("1" = 0.6328, "2" = 0.6188, "3" = 0.6973, "4" = 0.6995, "5" = 0.7074, "6" = 0.6511, "7" = 0.7344, "8" = 0.6640))
  rows <- parity_classroom_rows(ref)
  expect_identical(rows$label, paste("classroom", 1:8, "plugin P_med (supplement)"))
  expect_identical(rows$status, rep("SAME", 8L))
  expect_identical(parity_classroom_rows(rev(ref)), rows)
  moved <- parity_classroom_rows(replace(ref, "3", 0.6974))
  expect_identical(moved$status, replace(rep("SAME", 8L), 3L, "DRIFT"))
  expect_identical(parity_classroom_rows(replace(ref, "3", NA))$status[3], "DRIFT")
  # Drift never fails the script.
  expect_identical(parity_exit_status(moved), 0L)
  expect_error(parity_classroom_rows(ref[-1]), "eight classrooms", fixed = TRUE)
  expect_error(parity_classroom_rows(unname(ref)), "eight classrooms", fixed = TRUE)
  expect_error(parity_classroom_rows(c(ref, "9" = 0.5)), "eight classrooms", fixed = TRUE)
})
