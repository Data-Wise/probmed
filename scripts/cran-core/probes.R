script <- sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE))
source(file.path(dirname(script), "delivery.R"))
probe <- function(name, ok) {
  if (!isTRUE(ok)) stop("FAIL ", name)
  cat("PASS", name, "\n")
}
probe("archive requires README", "README.md" %in% metadata_files(FALSE, "4.4.3"))
probe("R 4.5 omits installed README", !"README.md" %in% metadata_files(TRUE, "4.5.3"))
probe("R 4.6 installs README", "README.md" %in% metadata_files(TRUE, "4.6.0"))
# All mutations are confined to this temporary tree.
root <- tempfile()
dir.create(root)
sets <- list(R = modules, vignettes = paste0(articles, ".Rmd"), inst = assets, installed = installed)
for (name in names(sets)) {
  paths <- sets[[name]]
  dir <- tempfile(tmpdir = root)
  for (d in unique(dirname(paths))) dir.create(file.path(dir, d), recursive = TRUE, showWarnings = FALSE)
  stopifnot(all(file.create(file.path(dir, paths))))
  probe(paste("clean", name), !length(inventory(dir, paths)))
  path <- file.path(dir, paths[1L])
  stopifnot(file.remove(path))
  probe(paste(name, "missing", paths[1L]), identical(inventory(dir, paths), path))
  stopifnot(file.create(path))
  extra <- switch(name, R = "unknown.R", vignettes = "technical-note-validation.Rmd",
                  inst = "results/synthetic.csv", installed = "doc/extra.html")
  path <- file.path(dir, extra)
  dir.create(dirname(path), showWarnings = FALSE)
  stopifnot(file.create(path))
  probe(extra, identical(inventory(dir, paths), path))
}
dir <- file.path(root, "doc")
dir.create(dir)
for (ext in c("html", "Rmd", "Rd", "R", "md")) {
  f <- file.path(dir, paste0("introduction.", ext))
  writeLines("Core example", f)
  probe(paste("clean", ext), !length(scan_files(f)))
  writeLines("Synthetic WaSsErStEiN marker", f)
  probe(paste("prose", ext), identical(scan_files(f), f))
}
f <- file.path(dir, "introduction.html")
for (link in c("missing.HTML", "https://example.org/Technical-Note-VALIDATION.html")) {
  writeLines(sprintf('<a href="%s">example</a>', link), f)
  probe(link, identical(scan_files(f), f))
}
index <- data.frame(File = paste0(articles, ".Rmd"), Title = articles,
                    PDF = paste0(articles, ".html"), R = paste0(articles, ".R"))
probe("clean index", !bad_index(index))
probe("index target", bad_index(transform(index, PDF = rev(PDF))))
probe("index title", bad_index(transform(index, Title = "SoBoL")))

input <- c("Suggests: quarto, testthat (>= 3.2.2),", "    knitr, yaml, another, rmarkdown", "License: MIT")
expected <- c("Suggests:", "    testthat (>= 3.2.2),", "    knitr (>= 1.42),", "    another,",
              "    rmarkdown (>= 2.25)", "License: MIT")
probe("retain dependencies after testthat", identical(core_suggests(input), expected))
probe("stable core Suggests", identical(core_suggests(expected), expected))
strong <- sub("1.42", "1.50", expected, fixed = TRUE)
probe("preserve stronger knitr", identical(core_suggests(strong), strong))
probe("raise old knitr", identical(core_suggests(sub("1.42", "1.3", expected, fixed = TRUE)), expected))

deps <- c("Imports: stats, methods", "Suggests: knitr, nloptr, rmarkdown")
want <- c("Imports:", "    methods,", "    nloptr,", "    stats", "Suggests:",
          "    knitr (>= 1.42),", "    rmarkdown (>= 2.25)")
probe("direct optimizer", identical(core_imports(core_suggests(deps)), want))
probe("stable optimizer", identical(core_imports(core_suggests(want)), want))
probe("review constrained optimizer", inherits(try(core_suggests(
  sub("nloptr", "nloptr (>= 2)", deps)), silent = TRUE), "try-error"))
