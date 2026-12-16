# ADR-003 R4 + amendment 2026-12-15: dev exports the core API and the restored
# sensitivity tools (pmed_sensitivity, pmed_probability_sensitivity,
# sensitivity_catalog, sensitivity_info) and carries none of the other removed
# extension code. Parallel mediation is a pmed() method, not an export.

.core_exports <- c("pmed", "PmedResult", "extract_mediation",
                   "PmedSensitivity", "PmedProbabilitySensitivity",
                   "pmed_sensitivity", "pmed_probability_sensitivity",
                   "sensitivity_catalog", "sensitivity_info")

.removed_exports <- c(
  "GaugePmedResult", "IncrPmedResult", "RgFlowResult", "SobolPmedResult",
  "WassersteinPmedResult", "g_hat_eif", "incr_pmed", "incr_sensitivity",
  "pmedW_dr", "pmedW_md", "rg_coarse_grain", "rg_flow_contrast",
  "sinkhorn_div", "sobol_from_theta", "sobol_pmed", "ward_residual",
  "wasserstein_pmed"
)

.namespace_exports <- function() {
  path <- system.file("NAMESPACE", package = "probmed")
  if (!nzchar(path)) path <- testthat::test_path("..", "..", "NAMESPACE")
  testthat::skip_if_not(file.exists(path), "NAMESPACE file not available")
  lines <- readLines(path, warn = FALSE)
  sub("^export\\((.*)\\)$", "\\1", grep("^export\\(", lines, value = TRUE))
}

testthat::test_that("NAMESPACE exports exactly the core and restored sensitivity API", {
  testthat::expect_setequal(.namespace_exports(), .core_exports)
})

testthat::test_that("no removed extension function or class is defined", {
  ns <- asNamespace("probmed")
  for (name in .removed_exports) {
    testthat::expect_false(exists(name, envir = ns, inherits = FALSE), info = name)
  }
})
