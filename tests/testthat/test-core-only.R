# Guard for the CRAN core build (`production` branch). The tree must contain no
# modern-estimand or parallel-mediation code: those results are not yet published.
# This file belongs only to core builds. The namespace check runs without
# the source marker, which is omitted from the tarball.

.dropped_names <- c(
  "sobol_pmed", "sobol_from_theta", "SobolPmedResult",
  "ward_residual", "GaugePmedResult", "g_hat_eif",
  "incr_pmed", "incr_sensitivity", "IncrPmedResult",
  "wasserstein_pmed", "WassersteinPmedResult", "pmedW_dr", "pmedW_md", "sinkhorn_div",
  "rg_flow_contrast", "rg_coarse_grain", "RgFlowResult",
  "pmed_sensitivity", "PmedSensitivity",
  "pmed_probability_sensitivity", "PmedProbabilitySensitivity",
  "sensitivity_catalog", "sensitivity_info", "probmed-sensitivity",
  "multilevel_designs", "ParallelMediationData",
  "pmed_parallel", "mbco_parallel",
  # dropped articles (dangling links)
  "parallel-mediation", "gauge-residual", "incremental-pmed", "modern-estimands",
  "technical-note-validation", "sensitivity-analysis", "start-here", "package-comparison"
)

.dropped_files <- c(
  "R/sobol-pmed.R", "R/gauge-pmed.R", "R/wasserstein-pmed.R", "R/wasserstein-observed.R",
  "R/rg-flow.R", "R/incremental-pmed.R", "R/incremental-sensitivity.R", "R/corner.R",
  "R/sensitivity-catalog.R", "R/sensitivity-probability.R",
  "tests/testthat/test-sensitivity-catalog.R", "tests/testthat/_sens_ids.txt",
  "tests/testthat/test-sensitivity-probability.R",
  "tests/testthat/test-sensitivity-probability-oracle.R",
  "R/sensitivity.R", "R/compute-parallel.R", "R/compute-parallel-mbco.R",
  "vignettes/technical-note-validation.qmd", "data/multilevel_designs.rda"
)

# Problems found in a package tree: dropped files present, or dropped names mentioned in
# R/, NAMESPACE, man/, vignettes/ or README.md. Pure: takes a directory, returns character().
.core_tree_problems <- function(root) {
  problems <- character()
  present <- .dropped_files[file.exists(file.path(root, .dropped_files))]
  if (length(present)) problems <- c(problems, paste("dropped file present:", present))
  files <- c(
    list.files(file.path(root, c("R", "man", "vignettes")), full.names = TRUE, recursive = TRUE,
               pattern = "[.](R|Rd|qmd|Rmd|md)$"),
    file.path(root, c("NAMESPACE", "README.md", "NEWS.md"))
  )
  files <- files[file.exists(files)]
  for (f in files) {
    txt <- paste(readLines(f, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
    hit <- .dropped_names[vapply(tolower(.dropped_names), grepl, logical(1), x = tolower(txt), fixed = TRUE)]
    if (length(hit)) {
      problems <- c(problems, sprintf("%s mentions: %s", sub(paste0(root, "/"), "", f, fixed = TRUE),
                                      paste(hit, collapse = ", ")))
    }
  }
  problems
}

# Relative .html links in vignettes that shipped vignettes cannot resolve (win-builder NOTE).
# Vignettes excluded by .Rbuildignore do not count as shipped.
.dead_vignette_links <- function(root) {
  ignore <- readLines(file.path(root, ".Rbuildignore"), warn = FALSE)
  shipped <- list.files(file.path(root, "vignettes"), pattern = "[.](qmd|Rmd)$")
  shipped <- shipped[!vapply(shipped, function(f) any(grepl(paste0("^\\^vignettes/", sub("[.](qmd|Rmd)$", "", f)),
                                                           ignore)), logical(1))]
  stems <- sub("[.](qmd|Rmd)$", "", shipped)
  out <- character()
  for (f in shipped) {
    txt <- paste(readLines(file.path(root, "vignettes", f), warn = FALSE), collapse = "\n")
    m <- regmatches(txt, gregexpr("\\]\\(([A-Za-z0-9_-]+)[.]html[^)]*\\)", txt, ignore.case = TRUE))[[1]]
    ids <- sub("^\\]\\(([A-Za-z0-9_-]+)[.]html.*", "\\1", m, ignore.case = TRUE)
    out <- c(out, sprintf("%s links to %s.html", f, ids[!ids %in% stems]))
  }
  out
}

test_that("guard catches a planted dropped file and a planted name (positive control)", {
  tmp <- tempfile("core-guard-")
  dir.create(file.path(tmp, "R"), recursive = TRUE)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  writeLines("x <- 1", file.path(tmp, "R", "ok.R"))
  expect_length(.core_tree_problems(tmp), 0L)

  writeLines("sensitivity_catalog <- function() 1", file.path(tmp, "R", "ok.R"))
  expect_match(.core_tree_problems(tmp), "mentions: sensitivity_catalog", all = FALSE)

  writeLines("sobol_pmed <- function() 1", file.path(tmp, "R", "ok.R"))
  expect_match(.core_tree_problems(tmp), "mentions: sobol_pmed", all = FALSE)

  writeLines("x <- 1", file.path(tmp, "R", "ok.R"))
  writeLines("x <- 1", file.path(tmp, "R", "corner.R"))
  expect_match(.core_tree_problems(tmp), "dropped file present: R/corner.R", all = FALSE)
})

test_that("relative links must resolve to a shipped article", {
  tmp <- tempfile("core-links-")
  dir.create(file.path(tmp, "vignettes"), recursive = TRUE)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  writeLines("^vignettes/hidden[.](qmd|Rmd)$", file.path(tmp, ".Rbuildignore"))
  writeLines("", file.path(tmp, "vignettes/hidden.qmd"))
  writeLines(c("[ok](intro.html)", "[excluded](hidden.HTML)", "[missing](absent.html)"),
             file.path(tmp, "vignettes/intro.Rmd"))
  expect_equal(.dead_vignette_links(tmp), paste("intro.Rmd links to", c("hidden.html", "absent.html")))
})

test_that("the core namespace exports only the single-mediator API", {
  expect_setequal(getNamespaceExports("probmed"), c("PmedResult", "extract_mediation", "pmed"))
})

test_that("the core source tree contains no excluded code or links", {
  root <- normalizePath(testthat::test_path("..", ".."), mustWork = FALSE)
  desc <- file.path(root, "DESCRIPTION")
  skip_if_not(file.exists(desc), "source tree not available (installed-package test run)")
  is_core <- file.exists(file.path(root, ".cran-core"))
  skip_if_not(is_core, "not a cran-core build")
  expect_identical(.core_tree_problems(root), character())
  expect_identical(.dead_vignette_links(root), character())
})
