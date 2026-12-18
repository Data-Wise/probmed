# Run in the disposable site checkout before pkgdown reads its configuration.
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
  # Same markup and colors as medfit's CRAN badge; shields reads the version itself.
  anchor <- grep('<a href="https://github.com/Data-Wise/probmed/releases/latest">', lines, fixed = TRUE)
  stopifnot(length(anchor) == 1L)
  indent <- sub("<a .*$", "", lines[anchor])
  badge <- paste0(
    indent, '<a href="', url, '"><img alt="Current CRAN version" width="104" height="22" ',
    'src="https://img.shields.io/cran/v/probmed?label=CRAN&amp;color=0b5d5e&amp;labelColor=49465f"></a>'
  )
  writeLines(append(lines, badge, after = anchor), path)
  invisible(TRUE)
}

if (sys.nframe() == 0L) {
  index <- fetch_cran_index()
  if (is.null(index)) message("CRAN index unavailable, omitting badge")
  add_cran_badge("_pkgdown.yml", index)
}
