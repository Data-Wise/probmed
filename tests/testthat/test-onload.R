test_that("the catalog print method is registered when the package loads", {
  expect_false(is.null(
    utils::getS3method("print", "probmed_sensitivity_catalog", optional = TRUE)
  ))
})

test_that("the package defines .onLoad once, so collation order cannot drop a registration", {
  r_dir <- testthat::test_path("..", "..", "R")
  skip_if_not(dir.exists(r_dir), "R/ sources are not available")
  files <- list.files(r_dir, pattern = "[.]R$", full.names = TRUE)
  n <- vapply(files, function(f) {
    sum(grepl("^[.]onLoad\\s*(<-|=)", readLines(f, warn = FALSE)))
  }, integer(1))
  expect_identical(sum(n), 1L)
})
