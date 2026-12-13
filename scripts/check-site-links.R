#!/usr/bin/env Rscript
# Crawl a built pkgdown site and report broken internal links and missing fragments.
# External links (http, https, mailto, ...) are not checked here.
#
# Usage: Rscript scripts/check-site-links.R <site dir>
# Exit status is 1 when any internal link is broken, so it can gate a build.

.page_ids <- function(doc) {
  ids <- xml2::xml_attr(xml2::xml_find_all(doc, "//*[@id]"), "id")
  named <- xml2::xml_attr(xml2::xml_find_all(doc, "//a[@name]"), "name")
  c(ids, named)
}

.resolve_target <- function(site_dir, from_file, path) {
  base <- if (startsWith(path, "/")) site_dir else dirname(from_file)
  target <- normalizePath(file.path(base, path), mustWork = FALSE)
  if (dir.exists(target)) {
    target <- file.path(target, "index.html")
  }
  target
}

.crawl_site <- function(site_dir, base_url = "https://data-wise.github.io/probmed/") {
  site_dir <- normalizePath(site_dir)
  # pkgdown writes the standalone development build to docs/dev.
  if (missing(base_url) && basename(site_dir) == "dev") {
    base_url <- paste0(base_url, "dev/")
  }
  release <- "https://data-wise.github.io/probmed/"
  standalone_release <- identical(base_url, release) && !dir.exists(file.path(site_dir, "dev"))
  files <- list.files(site_dir, pattern = "[.]html$", recursive = TRUE, full.names = TRUE)
  docs <- new.env()
  load_doc <- function(f) {
    if (is.null(docs[[f]])) {
      docs[[f]] <- xml2::read_html(f)
    }
    docs[[f]]
  }
  found <- list()
  for (f in files) {
    nodes <- xml2::xml_find_all(load_doc(f), "//a[@href]")
    for (href in unique(xml2::xml_attr(nodes, "href"))) {
      # A standalone release build has no dev tree. Its absolute switch
      # destination is checked live. Combined builds must resolve it locally.
      if (standalone_release && identical(href, paste0(release, "dev/"))) next
      if (nzchar(base_url) && startsWith(href, base_url)) {
        # an absolute link to this site's own URL: check it against the built files
        href_local <- paste0("/", substring(href, nchar(base_url) + 1L))
      } else {
        href_local <- href
      }
      if (identical(href, "") || grepl("^([a-z][a-z0-9+.-]*:|//)", href_local, ignore.case = TRUE)) {
        next
      }
      has_fragment <- grepl("#", href_local, fixed = TRUE)
      path <- sub("[?].*$", "", sub("#.*$", "", href_local))
      fragment <- if (has_fragment) utils::URLdecode(sub("^[^#]*#", "", href_local)) else ""
      target <- if (nzchar(path)) .resolve_target(site_dir, f, path) else f
      problem <- NA_character_
      if (!file.exists(target)) {
        problem <- "missing page"
      } else if (nzchar(fragment) && grepl("[.]html$", target) &&
        !(fragment %in% .page_ids(load_doc(target)))) {
        problem <- "missing fragment"
      }
      if (!is.na(problem)) {
        found[[length(found) + 1L]] <- data.frame(
          from = substring(f, nchar(site_dir) + 2L),
          href = href,
          problem = problem,
          stringsAsFactors = FALSE
        )
      }
    }
  }
  if (length(found) == 0L) {
    return(data.frame(from = character(), href = character(), problem = character()))
  }
  do.call(rbind, found)
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  if (length(args) != 1L || !dir.exists(args[1])) {
    stop("usage: Rscript scripts/check-site-links.R <site dir>", call. = FALSE)
  }
  n_pages <- length(list.files(args[1], pattern = "[.]html$", recursive = TRUE))
  found <- .crawl_site(args[1])
  cat(sprintf("Checked %d pages, %d broken internal links\n", n_pages, nrow(found)))
  if (nrow(found) > 0L) {
    print(found, row.names = FALSE)
    quit(status = 1L)
  }
}
