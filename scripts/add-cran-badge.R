# Run in the disposable Release site checkout before pkgdown reads its configuration.
fetch_cran_index <- function(url = "https://cran.r-project.org/src/contrib/PACKAGES.gz") {
  old <- options(timeout = 15)
  on.exit(options(old))
  f <- tempfile(fileext = ".gz")
  on.exit(unlink(f), add = TRUE)
  tryCatch({
    if (utils::download.file(url, f, mode = "wb", quiet = TRUE) != 0L) return(NULL)
    con <- gzfile(f, "rt")
    on.exit(close(con), add = TRUE, after = FALSE)
    as.data.frame(read.dcf(con, fields = c("Package", "Version")))
  }, error = function(e) NULL, warning = function(w) NULL)
}

add_cran_badge <- function(path, index) {
  version <- index$Version[index$Package %in% "probmed"]
  if (length(version) != 1L || is.na(version) || !grepl("^[0-9]+([.-][0-9]+)+$", version)) {
    return(invisible(FALSE))
  }
  lines <- readLines(path, encoding = "UTF-8")
  url <- "https://cran.r-project.org/package=probmed"
  if (any(grepl(url, lines, fixed = TRUE))) return(invisible(FALSE))
  i <- which(trimws(lines) == '<div class="pm-package">')
  stopifnot(length(i) == 1L)
  indent <- sub("<div.*$", "", lines[i])
  badge <- paste0(indent, '<a href="', url, '"><span>CRAN</span> <span>', version, "</span></a>")
  writeLines(append(lines, badge, after = i), path)
  invisible(TRUE)
}

if (sys.nframe() == 0L) {
  index <- fetch_cran_index()
  if (is.null(index)) message("CRAN index unavailable, omitting badge")
  add_cran_badge("_pkgdown.yml", index)
}
