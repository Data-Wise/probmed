# Guards for the pkgdown site sources (docs-only redesign; see tasks/SPEC-site-redesign.md).
# README.qmd, _pkgdown.yml and vignettes/ are .Rbuildignore'd or absent from an installed
# package, so every file-reading test skips on CRAN and when the site sources are absent.
# Inside a source tree a missing file is an error, not a skip.

.site_path <- function(...) {
  testthat::skip_on_cran()
  if (!file.exists(testthat::test_path("..", "..", "_pkgdown.yml"))) {
    testthat::skip("site sources are not part of this build")
  }
  path <- testthat::test_path("..", "..", ...)
  if (!file.exists(path)) {
    stop("missing site file: ", paste(c(...), collapse = "/"), call. = FALSE)
  }
  path
}

# Lines that assert availability on, or submission to, CRAN. Negations ("Not on CRAN yet",
# "do not authorize ... submission") and statements about medfit are allowed.
.cran_claim_problems <- function(lines) {
  claim <- grepl("submitted to CRAN|on CRAN|from CRAN", lines, ignore.case = TRUE)
  allowed <- grepl(
    "not (yet )?(on|submitted|available)|do(es)? not authorize|no cran submission|medfit",
    lines,
    ignore.case = TRUE
  )
  lines[claim & !allowed]
}

# --- Criterion 6: no page claims probmed is on CRAN or submitted --------------

testthat::test_that("the CRAN-claim guard flags an availability or submission claim", {
  bad <- c(
    "probmed is available on CRAN.",
    "probmed has been submitted to CRAN.",
    "Install probmed from CRAN with install.packages()."
  )
  for (line in bad) {
    testthat::expect_length(.cran_claim_problems(line), 1L)
  }
})

testthat::test_that("the CRAN-claim guard accepts negations and other packages", {
  ok <- c(
    "# install.packages(\"probmed\") # Not on CRAN yet",
    "probmed requires `medfit` 0.21.3 or later from CRAN, which loads with S7 1.0.0.",
    "passing checks do not authorize a CRAN or manuscript submission.",
    "No CRAN submission is authorized."
  )
  testthat::expect_length(.cran_claim_problems(ok), 0L)
})

testthat::test_that("no site source claims probmed is on CRAN or submitted", {
  files <- c(
    .site_path("README.qmd"),
    .site_path("_pkgdown.yml"),
    list.files(.site_path("vignettes"), pattern = "[.]qmd$", full.names = TRUE)
  )
  problems <- unlist(lapply(files, function(f) {
    hits <- .cran_claim_problems(readLines(f, warn = FALSE))
    if (length(hits)) paste0(basename(f), ": ", hits) else character()
  }))
  testthat::expect_length(problems, 0L)
})

# --- Criterion 7: the link crawler -------------------------------------------

.load_crawler <- function() {
  testthat::skip_if_not_installed("xml2")
  env <- new.env()
  sys.source(.site_path("scripts", "check-site-links.R"), envir = env)
  env
}

.new_fixture_dir <- function() {
  dir <- tempfile("site-fixture-")
  dir.create(dir)
  dir
}

.write_fixture_site <- function(dir, index_links) {
  writeLines(
    c("<html><body><h1 id=\"top\">Top</h1>", index_links, "</body></html>"),
    file.path(dir, "index.html")
  )
  dir.create(file.path(dir, "articles"))
  writeLines(
    "<html><body><h2 id=\"sec\">Section</h2><a href=\"../index.html\">home</a></body></html>",
    file.path(dir, "articles", "a.html")
  )
}

testthat::test_that("the crawler reports a missing page and a missing fragment", {
  crawler <- .load_crawler()
  dir <- .new_fixture_dir()
  .write_fixture_site(dir, c(
    "<a href=\"articles/a.html\">ok</a>",
    "<a href=\"articles/a.html#sec\">ok fragment</a>",
    "<a href=\"#top\">same page</a>",
    "<a href=\"https://example.org/x\">external</a>",
    "<a href=\"articles/missing.html\">broken page</a>",
    "<a href=\"articles/a.html#nope\">broken fragment</a>"
  ))
  found <- crawler$.crawl_site(dir)
  testthat::expect_setequal(
    found$href,
    c("articles/missing.html", "articles/a.html#nope")
  )
  unlink(dir, recursive = TRUE)
})

testthat::test_that("the crawler accepts a site with only good links", {
  crawler <- .load_crawler()
  dir <- .new_fixture_dir()
  .write_fixture_site(dir, c(
    "<a href=\"articles/a.html#sec\">ok</a>",
    "<a href=\"articles/\">directory index is missing here</a>"
  ))
  writeLines("<html><body></body></html>", file.path(dir, "articles", "index.html"))
  testthat::expect_equal(nrow(crawler$.crawl_site(dir)), 0L)
  unlink(dir, recursive = TRUE)
})
