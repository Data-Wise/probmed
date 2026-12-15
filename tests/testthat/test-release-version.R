# A development version (a fourth component, such as 0.5.0.9000) must not reach main.
# main builds the release site with pkgdown's "auto" mode, which writes a development
# version to docs/dev instead of the site root. dev is allowed to carry one.
# The check runs for pull requests into main and pushes to main (GitHub Actions sets
# GITHUB_BASE_REF or GITHUB_REF_NAME), and anywhere with PROBMED_CHECK_RELEASE_VERSION=true.

.is_dev_version <- function(version) {
  length(unclass(numeric_version(as.character(version)))[[1L]]) > 3L
}

testthat::test_that("a development version is recognized", {
  testthat::expect_true(.is_dev_version("0.5.0.9000"))
  testthat::expect_true(.is_dev_version(package_version("0.5.1.9001")))
  testthat::expect_false(.is_dev_version("0.5.0"))
  testthat::expect_false(.is_dev_version("1.2-3"))
})

testthat::test_that("main carries a release version, not a development version", {
  on_main <- identical(Sys.getenv("GITHUB_BASE_REF"), "main") ||
    identical(Sys.getenv("GITHUB_REF_NAME"), "main") ||
    identical(Sys.getenv("PROBMED_CHECK_RELEASE_VERSION"), "true")
  testthat::skip_if_not(on_main, "only checked for pull requests into main and pushes to main")
  version <- utils::packageVersion("probmed")
  testthat::expect_false(
    .is_dev_version(version),
    info = paste0("DESCRIPTION has version ", version, ". Set the release version before it reaches main.")
  )
})
