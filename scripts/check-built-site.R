# Built-site assertions for the release gate (ADR-004 G9).
#
#   Rscript scripts/check-built-site.R <release site dir> <dev site dir>
#
# Each assert_* function takes a built site directory and returns a character vector of
# problems (empty means the rule holds), so tests can plant a defect in a fixture site.
# The Dev site directory must be named "dev": scripts/check-site-links.R infers its base
# URL from that name. Exit status 1 lists every problem and every broken internal link.

.root_url <- "https://data-wise.github.io/probmed/"
.install_plain <- 'devtools::install_github("Data-Wise/probmed")'
.install_dev <- 'devtools::install_github("Data-Wise/probmed", ref = "dev")'

.site_pages <- function(dir) {
  # Normalize first: on macOS a temp dir path and its resolved path differ by a prefix.
  dir <- normalizePath(dir)
  files <- list.files(dir, pattern = "[.]html$", recursive = TRUE, full.names = TRUE)
  docs <- lapply(files, xml2::read_html)
  names(docs) <- substring(files, nchar(dir) + 2L)
  docs
}

.page_text <- function(doc) gsub("[[:space:]]+", " ", xml2::xml_text(doc))

.page_hrefs <- function(doc) xml2::xml_attr(xml2::xml_find_all(doc, "//a[@href]"), "href")

# Absolute links into this site, split by what follows the root.
.own_links <- function(pages) {
  out <- lapply(names(pages), function(n) {
    h <- .page_hrefs(pages[[n]])
    h <- h[startsWith(h, .root_url)]
    if (length(h)) data.frame(page = n, href = h, stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, out)
  if (is.null(out)) data.frame(page = character(), href = character()) else out
}

assert_release_site <- function(dir) {
  pages <- .site_pages(dir)
  if (!"index.html" %in% names(pages)) return("G9 release: no index.html")
  out <- character()
  text <- vapply(pages, .page_text, character(1))
  if (!grepl(.install_plain, text[["index.html"]], fixed = TRUE)) {
    out <- c(out, "G9 release: home page lacks the plain install command")
  }
  for (n in names(text)[grepl('ref = "dev"', text, fixed = TRUE)]) {
    out <- c(out, paste0("G9 release: ", n, " contains ref = \"dev\""))
  }
  for (n in names(text)[grepl("Dev build", text, fixed = TRUE)]) {
    out <- c(out, paste0("G9 release: ", n, " links to the Dev build"))
  }
  links <- .own_links(pages)
  rest <- substring(links$href, nchar(.root_url) + 1L)
  # The Release/Dev switcher links to the bare Dev root; anything deeper is a leak.
  deeper <- links[startsWith(rest, "dev/") & nchar(rest) > nchar("dev/"), , drop = FALSE]
  for (i in seq_len(nrow(deeper))) {
    out <- c(out, sprintf("G9 release: %s links into the Dev site (%s)", deeper$page[i], deeper$href[i]))
  }
  if (!any(startsWith(rest, "articles/") | startsWith(rest, "#status-"))) {
    out <- c(out, "G9 release: no article or status link under the release root")
  }
  unique(out)
}

assert_dev_site <- function(dir) {
  pages <- .site_pages(dir)
  if (!"index.html" %in% names(pages)) return("G9 dev: no index.html")
  out <- character()
  text <- vapply(pages, .page_text, character(1))
  if (!grepl(.install_dev, text[["index.html"]], fixed = TRUE)) {
    out <- c(out, "G9 dev: home page lacks the dev install command")
  }
  if (!any(grepl("Dev build", text, fixed = TRUE))) {
    out <- c(out, "G9 dev: no page links to the Dev build")
  }
  for (n in names(text)[grepl("Release build", text, fixed = TRUE)]) {
    out <- c(out, paste0("G9 dev: ", n, " links to the Release build"))
  }
  links <- .own_links(pages)
  rest <- substring(links$href, nchar(.root_url) + 1L)
  # The switcher's bare Release root is allowed; deeper links must stay under dev/.
  leaks <- links[nzchar(rest) & !startsWith(rest, "dev/"), , drop = FALSE]
  for (i in seq_len(nrow(leaks))) {
    out <- c(out, sprintf("G9 dev: %s links to the Release site (%s)", leaks$page[i], leaks$href[i]))
  }
  if (!any(startsWith(rest, "dev/") & nchar(rest) > nchar("dev/"))) {
    out <- c(out, "G9 dev: no article or status link under /dev/")
  }
  unique(out)
}

check_built_sites <- function(release_dir, dev_dir, crawler = file.path(.script_dir(), "check-site-links.R")) {
  out <- c(assert_release_site(release_dir), assert_dev_site(dev_dir))
  env <- new.env()
  sys.source(crawler, envir = env)
  for (d in c(release_dir, dev_dir)) {
    broken <- env$.crawl_site(d)
    for (i in seq_len(nrow(broken))) {
      out <- c(out, sprintf("G9 crawl %s: %s -> %s (%s)", basename(d), broken$from[i],
                            broken$href[i], broken$problem[i]))
    }
  }
  out
}

.script_dir <- function() {
  file <- sub("^--file=", "", grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE))
  if (length(file)) dirname(normalizePath(file[1L])) else "scripts"
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  if (length(args) != 2L || !all(dir.exists(args))) {
    stop("usage: Rscript scripts/check-built-site.R <release dir> <dev dir>", call. = FALSE)
  }
  if (basename(normalizePath(args[2L])) != "dev") {
    stop("the Dev site directory must be named 'dev'", call. = FALSE)
  }
  problems <- check_built_sites(args[1L], args[2L])
  if (length(problems)) {
    message(paste(c("Built-site checks failed:", paste0("  ", problems)), collapse = "\n"))
    quit(status = 1L)
  }
  message("Built-site checks passed.")
}
