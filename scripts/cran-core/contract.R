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
  if (mode == "installed") {
    grDevices::pdf("bootstrap.pdf")
    tryCatch(graphics::plot(fit), finally = grDevices::dev.off())
    stopifnot(file.size("bootstrap.pdf") > 0)
  }
  c(fit@estimate, fit@ci_lower, fit@ci_upper, fit@boot_estimates)
}
if (mode == "fixtures") {
  pkgload::load_all("core", helpers = FALSE, export_all = FALSE)
  for (suffix in c("core-only", "mbco-null-score", "mbco-null-t5-baseline")) {
    path <- paste0("core/tests/testthat/test-", suffix, ".R")
    result <- as.data.frame(testthat::test_file(path, reporter = "summary", stop_on_failure = TRUE))
    stopifnot(nrow(result) > 0L, !any(result$skipped), !any(result$warning))
    cat(suffix, nrow(result), "tests,", sum(result$passed), "expectations passed\n")
  }
  quit()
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
if (mode %in% c("archive", "delivery")) {
  script <- sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE))
  source(file.path(dirname(script), "delivery.R"))
  root <- if (mode == "delivery") "lib/probmed" else "probmed"
  asset_dir <- if (mode == "delivery") root else "probmed/inst"
  index <- if (mode == "delivery") "Meta/vignette.rds" else "build/vignette.rds"
  check("vignette index", if (bad_index(readRDS(file.path(root, index)))) index)
  check("documentation", scan_files(c(
    file.path(root, metadata_files(mode == "delivery")),
    file.path(asset_dir, "WORDLIST"), list.files(file.path(asset_dir, "doc"), full.names = TRUE)
  )))
}
if (mode == "delivery") {
  check("installed inventory", inventory(root, installed))
  rd <- tools::Rd_db("probmed", lib.loc = "lib")
  check("installed help", names(rd)[vapply(rd, function(x) leaks(unlist(x)), logical(1))])
  check("installed metadata", scan_files(file.path(root, c("html/00Index.html", "INDEX", "help/AnIndex"))))
} else if (mode == "installed") {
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
  check("modules", c(inventory("core/R", modules), inventory("probmed/R", modules)))
  check("article inventory", c(
    inventory("core/vignettes", c(".gitignore", paste0(articles, ".Rmd"), paste0(site_only, ".qmd"))),
    inventory("probmed/vignettes", paste0(articles, ".Rmd"))
  ))
  top <- c(metadata_files(FALSE), "LICENSE", "R", "build", "inst", "man", "tests", "vignettes")
  check("archive top level", inventory("probmed", top, recursive = FALSE))
  check("archive assets", inventory("probmed/inst", assets))
  check("unused LazyData", if ("LazyData" %in% colnames(read.dcf("core/DESCRIPTION"))) "core/DESCRIPTION")
  check("archive data", grep("^data/", files("probmed"), value = TRUE))
  check("test inventory", blocked(files("probmed/tests")))
  check("help", scan_files(list.files("probmed/man", full.names = TRUE, pattern = "[.]Rd$")))
  man <- list.files("probmed/man", full.names = TRUE, pattern = "[.]Rd$")
  rd <- paste(unlist(lapply(man, readLines)), collapse = " ")
  calls <- regmatches(rd, gregexpr("vignette\\s*\\(\\s*['\"][^'\"]+['\"]", rd))[[1L]]
  targets <- sub("['\"]$", "", sub("^.*?['\"]", "", calls))
  check("vignette targets", setdiff(targets, articles))
  check("citation status", if (grepl("In Press", rd, ignore.case = TRUE)) "probmed/man/probmed-package.Rd")
  check("compatibility evidence", if (!any(grepl("medfit 0.21.3 and S7 0.2.1 on R 4.1.3", readLines("probmed/README.md"),
    fixed = TRUE))) "probmed/README.md")
  # R CMD build can wrap a constraint onto a continuation line.
  desc <- read.dcf("probmed/DESCRIPTION")
  suggests <- trimws(strsplit(gsub("[[:space:]]+", " ", desc[1, "Suggests"]), ",")[[1]])
  floors <- c(knitr = "1.42", rmarkdown = "2.25", testthat = "3.2.2")
  for (pkg in names(floors)) {
    pattern <- paste0("^", pkg, " *[(]>= *([0-9.-]+)[)]$")
    entry <- grep(pattern, suggests, value = TRUE)
    check(paste(pkg, "minimum"), if (length(entry) != 1L ||
      numeric_version(sub(pattern, "\\1", entry)) < floors[[pkg]]) "probmed/DESCRIPTION")
  }
  check("vignette builder", if (read.dcf("probmed/DESCRIPTION")[1, "VignetteBuilder"] != "knitr") "probmed/DESCRIPTION")
  check("package links", if (sum(grepl("Useful links", readLines("probmed/man/probmed-package.Rd"))) != 1L)
    "probmed-package.Rd")
  guides <- c("probmed/man/pmed-formula.Rd", "probmed/vignettes/confidence-intervals.Rmd",
              "probmed/vignettes/introduction.Rmd")
  check("bootstrap caveats", guides[!vapply(guides, function(f) {
    text <- paste(readLines(f), collapse = " ")
    grepl("model bootstrap", text, ignore.case = TRUE) &&
      grepl("nominal coverage is not guaranteed", text, ignore.case = TRUE)
  }, logical(1))])
  check("core installation", if (!any(grepl('pak::pak("data-wise/probmed@production")',
    readLines("probmed/README.md"), fixed = TRUE))) "README.md")
  news <- paste(readLines("probmed/NEWS.md"), collapse = " ")
  check("upgrade notice", if (!grepl("excludes experimental estimators", news, fixed = TRUE) ||
    !grepl("multiple mediators", news, fixed = TRUE)) "NEWS.md")
  check("vignettes", scan_files(list.files("probmed/vignettes", full.names = TRUE, pattern = "[.]Rmd$")))
  check("cookbook sections", setdiff(
    c("## Missing values", "## Reproducibility"),
    readLines("probmed/vignettes/cookbook.Rmd")
  ))
  check("metadata", scan_files(c("core/_pkgdown.yml", "core/README.md")))
  tests <- files("probmed/tests/testthat")
  check("offline scorer tests", intersect(tests, c("test-mbco-null-score.R", "test-mbco-null-t5-baseline.R")))
  check("retained core tests", setdiff(c("test-mbco-null.R", "test-pmed-mbco.R", "test-core-only.R"), tests))
  check("fixture independence", grep("inst.*[\"']sim[\"']|system.file[(][\"']sim[\"']",
    unlist(lapply(file.path("probmed/tests/testthat", grep("[.]R$", tests, value = TRUE)),
      readLines,
      warn = FALSE
    )),
    value = TRUE
  ))
  imports <- strsplit(desc[1, "Imports"], ",")[[1]]
  check("optimizer import", if (sum(dep_names(imports) == "nloptr") != 1L ||
    "nloptr" %in% dep_names(suggests)) "probmed/DESCRIPTION")
  check("core imports", intersect(c("graphics", "grDevices"), trimws(imports)))
  check("excluded suggestions", intersect(
    c("alabama", "EValue", "quarto", "xml2", "yaml"),
    dep_names(suggests)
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
