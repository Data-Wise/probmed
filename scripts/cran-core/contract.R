# Run via scripts/test-cran-core.sh in the isolated fixture directory.
mode <- commandArgs(TRUE)[1L]
snapshot <- function() {
  set.seed(324)
  d <- data.frame(x = stats::rnorm(200))
  d$m <- 0.5 * d$x + stats::rnorm(200)
  d$y <- 0.4 * d$m + 0.2 * d$x + stats::rnorm(200)
  fit <- probmed::pmed(y ~ x + m,
    formula_m = m ~ x, data = d,
    treatment = "x", mediator = "m", method = "parametric_bootstrap",
    n_boot = 100, seed = 789
  )
  stopifnot(is.finite(fit@estimate), fit@ci_lower < fit@ci_upper)
  c(fit@estimate, fit@ci_lower, fit@ci_upper, fit@boot_estimates)
}
if (mode == "dev") {
  pkgload::load_all("dev", helpers = FALSE, export_all = FALSE)
  saveRDS(snapshot(), "expected.rds")
  quit()
}

# Populate a temporary library from the declared hard dependencies only.
if (mode == "dependencies") {
  db <- utils::installed.packages()
  imports <- read.dcf("probmed/DESCRIPTION")[1, "Imports"]
  direct <- sub(" .*", "", trimws(strsplit(imports, ",")[[1]]))
  needed <- unique(c(direct, unlist(tools::package_dependencies(direct, db, recursive = TRUE))))
  extra <- setdiff(needed, rownames(utils::installed.packages(lib.loc = .Library)))
  stopifnot(all(file.symlink(find.package(extra), file.path("lib", extra))))
  cat("nloptr required by dependency chain:", "nloptr" %in% needed, "\n")
  quit()
}

files <- function(root) {
  list.files(root, recursive = TRUE, all.files = TRUE, no.. = TRUE) |>
    grep(pattern = "^\\.git/", invert = TRUE, value = TRUE)
}
contents <- function(root) {
  paths <- files(root)
  stats::setNames(unname(tools::md5sum(file.path(root, paths))), paths)
}
api <- c("PmedResult", "extract_mediation", "pmed")
blocked <- function(paths) {
  grep("^(inst/)?sim/|(^|/)[^/]*(sensitiv|_sens_ids)|^data/", paths,
    value = TRUE, ignore.case = TRUE
  )
}
mentions <- function(paths) {
  terms <- paste(c(
    "pmed_sensitivity", "pmed_probability_sensitivity",
    "sensitivity_(catalog|info)", "PmedProbabilitySensitivity",
    "sensitivity-analysis[.]html", "0[.]5 means no mediation",
    "0[.]5 meaning no mediation"
  ), collapse = "|")
  paths[vapply(paths, function(f) {
    any(grepl(terms, readLines(f, warn = FALSE), ignore.case = TRUE))
  }, logical(1))]
}
# Accumulate independent failures so an export leak cannot mask a fixture leak.
failures <- character()
check <- function(label, violations) {
  if (length(violations)) {
    failures <<- c(failures, label)
    cat("FAIL", label, length(violations), paste(utils::head(violations, 4), collapse = ", "), "\n")
  } else {
    cat("PASS", label, "\n")
  }
}
if (mode == "installed") {
  lib <- normalizePath("lib")
  stopifnot(all(.libPaths() %in% c(lib, normalizePath(.Library))))
  library(probmed, lib.loc = lib)
  stopifnot(identical(find.package("probmed"), file.path(lib, "probmed")))
  exports <- getNamespaceExports("probmed")
  check("optimizer available", if (!requireNamespace("nloptr", quietly = TRUE)) "missing nloptr")
  check("installed exports", c(setdiff(exports, api), setdiff(api, exports)))
  check("installed helpers", grep("^[.](sens_|pps_)", ls(asNamespace("probmed"), all.names = TRUE),
    value = TRUE
  ))
  check("installed simulations", blocked(grep("^sim/", files(find.package("probmed")), value = TRUE)))
  check("seeded bootstrap parity", if (!identical(snapshot(), readRDS("expected.rds"))) "estimates differ")
} else {
  ns <- readLines("probmed/NAMESPACE")
  exports <- sub("^export[(](.*)[)]$", "\\1", grep("^export[(]", ns, value = TRUE))
  check("archive exports", c(setdiff(exports, api), setdiff(api, exports)))
  if (dir.exists("first")) check("generator repeatability", if (!identical(contents("first"), contents("core"))) "tree drift")
  check("source modules", blocked(files("core/R")))
  check("archive modules", blocked(files("probmed/R")))
  check("archive data", grep("^data/", files("probmed"), value = TRUE))
  check("test inventory", blocked(files("probmed/tests")))
  check("tarball simulations", blocked(grep("^inst/", files("probmed"), value = TRUE)))
  check("help", mentions(list.files("probmed/man", full.names = TRUE, pattern = "[.]Rd$")))
  check("vignettes", mentions(list.files("probmed/vignettes", full.names = TRUE, pattern = "[.]qmd$")))
  check("metadata", mentions(c("probmed/DESCRIPTION", "core/README.md")))
  fixture <- "probmed/tests/testthat/test-mbco-null-t5-baseline.R"
  check("fixture independence", if (!file.exists(fixture)) {
    "missing T5 tests"
  } else {
    grep("system.file[(].sim.|t5_baseline_dir.*inst", readLines(fixture), value = TRUE)
  })
  check("excluded suggestions", intersect(
    c("alabama", "EValue", "xml2", "yaml"),
    trimws(sub(" *\\(.*", "", strsplit(read.dcf("probmed/DESCRIPTION")[1, "Suggests"], ",")[[1]]))
  ))
  # Verify the test predicates with harmless synthetic inventory entries.
  stopifnot(
    length(blocked(c(
      "R/sensitivity-catalog.R", "test-sensitivity-probability.R",
      "_sens_ids.txt", "inst/sim/example.csv", "sim/example.R"
    ))) == 5L,
    !length(blocked(c("compute-core.R", "test-pmed-glm.R")))
  )
  stopifnot(!file.exists("probmed/.cran-core"))
}
cat("Failed contracts:", length(failures), "\n")
if (length(failures)) quit(status = 1L)
