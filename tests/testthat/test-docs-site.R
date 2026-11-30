# Guards for the pkgdown site sources (docs-only redesign; see tasks/SPEC-site-redesign.md).
# README.qmd, _pkgdown.yml and vignettes/ are .Rbuildignore'd or absent from an installed
# package, so every file-reading test skips on CRAN and when the file is missing.

.site_path <- function(...) {
  testthat::skip_on_cran()
  path <- testthat::test_path("..", "..", ...)
  if (!file.exists(path)) {
    testthat::skip(paste("not present in this build:", paste(c(...), collapse = "/")))
  }
  path
}

# Lines that assert availability on, or submission to, CRAN. Negations ("Not on CRAN yet",
# "do not authorize ... submission") and statements about medfit are allowed.
.cran_claim_problems <- function(lines) {
  claim <- grepl("submitted to CRAN|on CRAN|from CRAN", lines, ignore.case = TRUE)
  allowed <- grepl(
    "not (yet )?(on|submitted|available)|do(es)? not authorize|no cran submission|medfit",
    lines,
    ignore.case = TRUE
  )
  lines[claim & !allowed]
}

# --- Criterion 6: no page claims probmed is on CRAN or submitted --------------

testthat::test_that("the CRAN-claim guard flags an availability or submission claim", {
  bad <- c(
    "probmed is available on CRAN.",
    "probmed has been submitted to CRAN.",
    "Install probmed from CRAN with install.packages()."
  )
  for (line in bad) {
    testthat::expect_length(.cran_claim_problems(line), 1L)
  }
})

testthat::test_that("the CRAN-claim guard accepts negations and other packages", {
  ok <- c(
    "# install.packages(\"probmed\") # Not on CRAN yet",
    "probmed requires `medfit` 0.21.3 or later from CRAN, which loads with S7 1.0.0.",
    "passing checks do not authorize a CRAN or manuscript submission.",
    "No CRAN submission is authorized."
  )
  testthat::expect_length(.cran_claim_problems(ok), 0L)
})

testthat::test_that("no site source claims probmed is on CRAN or submitted", {
  files <- c(
    .site_path("README.qmd"),
    .site_path("_pkgdown.yml"),
    list.files(.site_path("vignettes"), pattern = "[.]qmd$", full.names = TRUE)
  )
  problems <- unlist(lapply(files, function(f) {
    hits <- .cran_claim_problems(readLines(f, warn = FALSE))
    if (length(hits)) paste0(basename(f), ": ", hits) else character()
  }))
  testthat::expect_length(problems, 0L)
})
