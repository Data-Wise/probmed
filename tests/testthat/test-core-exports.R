# ADR-003 R4: dev is core-only. The package exports exactly the core API and
# carries none of the removed extension code.

.core_exports <- c("pmed", "PmedResult", "extract_mediation")

.removed_exports <- c(
  "GaugePmedResult", "IncrPmedResult", "PmedProbabilitySensitivity",
  "PmedSensitivity", "RgFlowResult", "SobolPmedResult", "WassersteinPmedResult",
  "g_hat_eif", "incr_pmed", "incr_sensitivity", "pmedW_dr", "pmedW_md",
  "pmed_probability_sensitivity", "pmed_sensitivity", "rg_coarse_grain",
  "rg_flow_contrast", "sensitivity_catalog", "sensitivity_info", "sinkhorn_div",
  "sobol_from_theta", "sobol_pmed", "ward_residual", "wasserstein_pmed",
  "multilevel_designs"
)

.namespace_exports <- function() {
  path <- system.file("NAMESPACE", package = "probmed")
  if (!nzchar(path)) path <- testthat::test_path("..", "..", "NAMESPACE")
  testthat::skip_if_not(file.exists(path), "NAMESPACE file not available")
  lines <- readLines(path, warn = FALSE)
  sub("^export\\((.*)\\)$", "\\1", grep("^export\\(", lines, value = TRUE))
}

testthat::test_that("NAMESPACE exports exactly the core API", {
  testthat::expect_setequal(.namespace_exports(), .core_exports)
})

testthat::test_that("no removed extension function, class or dataset is defined", {
  ns <- asNamespace("probmed")
  for (name in .removed_exports) {
    testthat::expect_false(exists(name, envir = ns, inherits = FALSE), info = name)
  }
})

testthat::test_that("the removed extension helpers are not exposed through the S7 generic", {
  testthat::expect_false(exists(".pmed_compute_parallel", envir = asNamespace("probmed"),
                                inherits = FALSE))
})
