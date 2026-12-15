# Runs test files and fails on any failure, error or skip (ADR-004: the release gate must
# not pass because a test skipped). PROBMED_REQUIRE_SITE_TESTS=true only converts the
# file-exists skip, so the other skips (skip_on_cran, missing xml2, yaml, pkgdown, quarto)
# are caught here from the results.
#
#   NOT_CRAN=true PROBMED_REQUIRE_SITE_TESTS=true Rscript scripts/run-tests-no-skip.R FILE...

summarize_no_skip <- function(results) {
  df <- as.data.frame(results)
  problems <- character()
  bad <- df[df$failed > 0L | df$error | df$skipped, , drop = FALSE]
  for (i in seq_len(nrow(bad))) {
    kind <- if (bad$error[i]) "error" else if (bad$failed[i] > 0L) "failure" else "skipped"
    problems <- c(problems, sprintf("%s: %s (%s)", bad$file[i], bad$test[i], kind))
  }
  problems
}

if (sys.nframe() == 0L) {
  files <- commandArgs(trailingOnly = TRUE)
  if (!length(files)) stop("give at least one test file", call. = FALSE)
  Sys.setenv(NOT_CRAN = "true", PROBMED_REQUIRE_SITE_TESTS = "true")
  suppressMessages(devtools::load_all(".", quiet = TRUE))
  problems <- character()
  total <- 0L
  for (f in files) {
    res <- testthat::test_file(f, reporter = "silent", stop_on_failure = FALSE)
    total <- total + nrow(as.data.frame(res))
    problems <- c(problems, summarize_no_skip(res))
  }
  if (length(problems)) {
    message(paste(c("Tests failed or skipped:", paste0("  ", problems)), collapse = "\n"))
    quit(status = 1L)
  }
  message(sprintf("%d tests in %d files: none failed or skipped.", total, length(files)))
}
