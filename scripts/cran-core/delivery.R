# Run with the developer library. The minimal installation test stays isolated.
modules <- paste0(c(
  "aaa-imports", "classes", "compute-bootstrap", "compute-core", "compute-mbco",
  "compute-mbco-verified", "compute-model-bootstrap", "generics", "methods-pmed",
  "methods-print", "probmed-package", "separation", "standardize", "support-guard",
  "utils", "zzz"
), ".R")
articles <- c("confidence-intervals", "cookbook", "introduction", "technical-note-estimand")
site_only <- c("lavaan-integration", "mediation-integration")
docs <- as.vector(outer(articles, c(".Rmd", ".html", ".R"), paste0))
assets <- c("WORDLIST", file.path("doc", docs))
# R CMD INSTALL started copying README.md in R 4.6.
metadata_files <- function(is_installed, version = getRversion()) {
  c("DESCRIPTION", "NEWS.md", "NAMESPACE",
    if (!is_installed || numeric_version(version) >= "4.6.0") "README.md")
}
installed <- c(
  assets, metadata_files(TRUE), "INDEX", "LICENSE",
  "doc/index.html", "html/00Index.html", "html/R.css", "help/AnIndex", "help/aliases.rds",
  "help/figures/logo.png", "help/paths.rds", "help/probmed.rdb", "help/probmed.rdx",
  "R/probmed", "R/probmed.rdb", "R/probmed.rdx",
  paste0("Meta/", c("Rd", "features", "hsearch", "links", "nsInfo", "package", "vignette"), ".rds")
)

inventory <- function(dir, expected, recursive = TRUE) {
  actual <- list.files(dir, recursive = recursive, all.files = TRUE, no.. = TRUE)
  diff <- c(setdiff(actual, expected), setdiff(expected, actual))
  if (length(diff)) file.path(dir, diff)
}

excluded <- paste(c(
  "sobol", "wasserstein", "sinkhorn", "sensitiv(ity|ities)", "parallel[-_ ]?mediat",
  "gauge[-_ ]?(pmed|residual)", "ward_residual", "rg[-_ ]?flow", "incremental[-_ ]?pmed",
  "incr_pmed", "pmedW_(dr|md)", "g_hat_eif", "rg_coarse_grain", "pmed_parallel", "mbco_parallel", "modern[-_ ]estimands", "technical-note-validation", "validation record",
  "package-comparison", "start-here", "multilevel_designs", "inst/sim", "docs/reports",
  "calibration (study|coverage|run|design|harness)", "observed coverage", "tested lattice",
  "0[.]5 mean(s|ing) no mediation"
), collapse = "|")
leaks <- function(text) {
  any(grepl(excluded, paste(text, collapse = " "), ignore.case = TRUE))
}
bad_page <- function(f) {
  page <- xml2::read_html(f)
  xml2::xml_remove(xml2::xml_find_all(page, "//script|//style"))
  attrs <- xml2::xml_find_all(page, "//@alt|//@title|//meta/@content")
  links <- xml2::xml_text(xml2::xml_find_all(page, "//@href|//@src"))
  links <- utils::URLdecode(links[!grepl("^data:", links, ignore.case = TRUE)])
  local <- sub("[?#].*", "", links)
  local <- local[grepl("^[^:/][^:]*[.]html$", local, ignore.case = TRUE)]
  # R generates this link to its global help server outside the package.
  if (basename(f) == "index.html") local <- setdiff(local, "../../../doc/html/index.html")
  leaks(c(xml2::xml_text(page), xml2::xml_text(attrs), links)) ||
    (basename(dirname(f)) == "doc" && any(!file.exists(file.path(dirname(f), local))))
}
scan_files <- function(paths) {
  paths[vapply(paths, function(f) {
    if (grepl("[.]html$", f, ignore.case = TRUE)) bad_page(f) else leaks(readLines(f, warn = FALSE))
  }, logical(1))]
}
bad_index <- function(index) {
  stems <- sub("[.]Rmd$", "", index$File)
  !identical(sort(stems), sort(articles)) ||
    !identical(index$File, paste0(stems, ".Rmd")) ||
    !identical(index$PDF, paste0(stems, ".html")) ||
    !identical(index$R, paste0(stems, ".R")) ||
    length(index$Title) != length(articles) || anyNA(index$Title) || any(!nzchar(index$Title)) || leaks(unlist(index))
}

# Rebuild separators after filtering, regardless of dependency order.
rewrite_deps <- function(lines, field, transform) {
  start <- which(startsWith(lines, paste0(field, ":")))
  if (length(start) != 1L) stop("Expected one ", field, " field")
  end <- start
  while (end < length(lines) && grepl("^[[:space:]]", lines[end + 1L])) end <- end + 1L
  raw <- paste(sub("^[^ ]+:", "", lines[start:end]), collapse = " ")
  entries <- trimws(strsplit(raw, ",", fixed = TRUE)[[1]])
  entries <- transform(entries)
  formatted <- paste0("    ", entries, ifelse(seq_along(entries) < length(entries), ",", ""))
  c(lines[seq_len(start - 1L)], paste0(field, ":"), formatted, lines[-seq_len(end)])
}

dep_names <- function(entries) trimws(sub("[(].*", "", entries))

core_suggests <- function(lines) rewrite_deps(lines, "Suggests", function(entries) {
  packages <- dep_names(entries)
  # knitr 1.42 drops xfun::isFALSE. Older renderers can fail on R 4.4.
  for (pkg in c("knitr", "rmarkdown")) {
    k <- which(packages == pkg)
    if (length(k) != 1L) stop("Expected one ", pkg, " entry")
    minimum <- if (pkg == "knitr") "1.42" else "2.25"
    if (entries[k] != pkg) {
      pattern <- paste0("^", pkg, " *[(]>= *([0-9.-]+)[)]$")
      match <- regmatches(entries[k], regexec(pattern, entries[k]))[[1]]
      if (!length(match)) stop("Review unsupported ", pkg, " constraint")
      if (numeric_version(match[2]) >= minimum) next
    }
    entries[k] <- paste0(pkg, " (>= ", minimum, ")")
  }
  if (any(packages == "nloptr" & entries != "nloptr")) stop("Review nloptr constraint")
  entries[!packages %in% c("alabama", "EValue", "nloptr", "quarto", "xml2", "yaml")]
})

core_imports <- function(lines) rewrite_deps(lines, "Imports", function(entries) {
  if (!"nloptr" %in% dep_names(entries)) entries <- c(entries, "nloptr")
  entries[order(tolower(dep_names(entries)), method = "radix")]
})
