# Planted-defect controls for the G9 pieces (ADR-004): scripts/prepare-site-flavor.R,
# scripts/check-built-site.R and the workflow wiring. scripts/ is .Rbuildignore'd, so these
# skip in a built package; PROBMED_REQUIRE_SITE_TESTS=true turns the skip into an error.

.g9_script <- function(name) {
  path <- testthat::test_path("..", "..", "scripts", name)
  if (!file.exists(path)) {
    if (identical(Sys.getenv("PROBMED_REQUIRE_SITE_TESTS"), "true")) {
      stop("missing scripts/", name, call. = FALSE)
    }
    testthat::skip("scripts/ is not part of this build")
  }
  testthat::skip_if_not_installed("xml2")
  path
}

.g9_env <- function(name) {
  env <- new.env()
  sys.source(.g9_script(name), envir = env)
  env
}

.g9_root <- "https://data-wise.github.io/probmed/"

.g9_page <- function(path, body) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  writeLines(paste0("<html><body>", paste(body, collapse = "\n"), "</body></html>"), path)
}

# A minimal pair of sites that satisfy every G9 assertion.
.g9_sites <- function() {
  base <- tempfile("g9-")
  rel <- file.path(base, "release")
  dev <- file.path(base, "dev")
  .g9_page(file.path(rel, "index.html"), c(
    '<pre>devtools::install_github("Data-Wise/probmed")</pre>',
    sprintf('<a href="%sdev/">Dev</a>', .g9_root),
    sprintf('<a href="%sarticles/a.html">A</a>', .g9_root),
    sprintf('<a href="%s#status-and-known-limitations">Status</a>', .g9_root),
    '<a href="https://github.com/x/actions?query=branch%3Amain">Release build</a>',
    '<h2 id="status-and-known-limitations">Status</h2>'
  ))
  .g9_page(file.path(rel, "articles", "a.html"), '<p>article</p>')
  .g9_page(file.path(dev, "index.html"), c(
    '<pre>devtools::install_github("Data-Wise/probmed", ref = "dev")</pre>',
    sprintf('<a href="%s">Release</a>', .g9_root),
    '<a href="https://github.com/x/actions?query=branch%3Adev">Dev build</a>',
    sprintf('<a href="%sdev/articles/a.html">A</a>', .g9_root),
    sprintf('<a href="%sdev/#status-and-known-limitations">Status</a>', .g9_root),
    '<h2 id="status-and-known-limitations">Status</h2>'
  ))
  .g9_page(file.path(dev, "articles", "a.html"), '<p>article</p>')
  list(base = base, release = rel, dev = dev)
}

.g9_edit <- function(path, from, to) {
  x <- readLines(path, warn = FALSE)
  stopifnot(any(grepl(from, x, fixed = TRUE)))
  writeLines(sub(from, to, x, fixed = TRUE), path)
}

testthat::test_that("the built-site assertions pass on a clean pair and fail on each planted defect", {
  g <- .g9_env("check-built-site.R")
  s <- .g9_sites()
  on.exit(unlink(s$base, recursive = TRUE))
  testthat::expect_length(g$assert_release_site(s$release), 0L)
  testthat::expect_length(g$assert_dev_site(s$dev), 0L)

  rel <- file.path(s$release, "index.html")
  .g9_edit(rel, 'install_github("Data-Wise/probmed")', 'install_github("Data-Wise/probmed", ref = "dev")')
  out <- paste(g$assert_release_site(s$release), collapse = " ")
  testthat::expect_match(out, "lacks the plain install command")
  testthat::expect_match(out, 'contains ref = "dev"')
  .g9_edit(rel, 'ref = "dev"', "")

  .g9_page(file.path(s$release, "articles", "a.html"), "<p>Dev build</p>")
  testthat::expect_match(paste(g$assert_release_site(s$release), collapse = " "), "links to the Dev build")
  .g9_page(file.path(s$release, "articles", "a.html"), "<p>article</p>")

  .g9_edit(rel, paste0(.g9_root, "articles/a.html"), paste0(.g9_root, "dev/articles/a.html"))
  out <- paste(g$assert_release_site(s$release), collapse = " ")
  testthat::expect_match(out, "links into the Dev site")
})

testthat::test_that("the status anchors and build links are checked exactly, not by label or article links", {
  g <- .g9_env("check-built-site.R")
  s <- .g9_sites()
  on.exit(unlink(s$base, recursive = TRUE))
  rel <- file.path(s$release, "index.html")
  dev <- file.path(s$dev, "index.html")
  # Unrelated article links and correct labels stay; only the required anchor goes or moves.
  .g9_edit(rel, "#status-and-known-limitations", "#elsewhere")
  testthat::expect_match(paste(g$assert_release_site(s$release), collapse = " "), "no status link under the release root")
  .g9_edit(rel, "#elsewhere", "#status-and-known-limitations")
  .g9_edit(rel, "branch%3Amain", "branch%3Adev")
  testthat::expect_match(paste(g$assert_release_site(s$release), collapse = " "), "does not point at the main branch")
  .g9_edit(dev, "dev/#status-and-known-limitations", "dev/#elsewhere")
  testthat::expect_match(paste(g$assert_dev_site(s$dev), collapse = " "), "no status link under /dev/")
  .g9_edit(dev, "dev/#elsewhere", "dev/#status-and-known-limitations")
  .g9_edit(dev, "branch%3Adev", "branch%3Amain")
  testthat::expect_match(paste(g$assert_dev_site(s$dev), collapse = " "), "does not point at the dev branch")
})

testthat::test_that("the Dev site assertions catch release wording and release-root breadcrumbs", {
  g <- .g9_env("check-built-site.R")
  s <- .g9_sites()
  on.exit(unlink(s$base, recursive = TRUE))
  idx <- file.path(s$dev, "index.html")
  .g9_edit(idx, 'probmed", ref = "dev")', 'probmed")')
  testthat::expect_match(paste(g$assert_dev_site(s$dev), collapse = " "), "lacks the dev install command")
  .g9_edit(idx, 'probmed")', 'probmed", ref = "dev")')

  .g9_edit(idx, "Dev build", "Release build")
  out <- paste(g$assert_dev_site(s$dev), collapse = " ")
  testthat::expect_match(out, "no Dev build link")
  testthat::expect_match(out, "links to the Release build")
  .g9_edit(idx, "Release build", "Dev build")

  # A breadcrumb that still points at the release root.
  .g9_edit(idx, paste0(.g9_root, "dev/articles/a.html"), paste0(.g9_root, "articles/a.html"))
  out <- paste(g$assert_dev_site(s$dev), collapse = " ")
  testthat::expect_match(out, "links to the Release site")
})

# The build link as the sidebar of _pkgdown.yml really ships it, through the real Dev rewrite.
.g9_sidebar_flavors <- function() {
  flavor <- new.env()
  sys.source(.g9_script("apply-dev-flavor.R"), envir = flavor)
  root <- tempfile("g9-flavor")
  on.exit(unlink(root, recursive = TRUE), add = TRUE)
  for (f in names(flavor$.dev_flavor_rules())) {
    dir.create(dirname(file.path(root, f)), recursive = TRUE, showWarnings = FALSE)
    file.copy(testthat::test_path("..", "..", f), file.path(root, f))
  }
  text <- function() yaml::read_yaml(file.path(root, "_pkgdown.yml"))$home$sidebar$components$package$text
  release <- text()
  flavor$apply_dev_flavor(root)
  dev <- text()
  list(release = release, dev = dev)
}

testthat::test_that("G9 still checks the build link as the shipped sidebar markup carries it", {
  testthat::skip_if_not_installed("yaml")
  g <- .g9_env("check-built-site.R")
  html <- .g9_sidebar_flavors()
  testthat::expect_match(html$release, "branch%3Amain\">Release build</a>", fixed = TRUE)
  testthat::expect_match(html$dev, "branch%3Adev\">Dev build</a>", fixed = TRUE)
  testthat::expect_no_match(html$release, "Dev build", fixed = TRUE)
  testthat::expect_no_match(html$dev, "Release build", fixed = TRUE)
  with_sidebar <- function(s, release_html, dev_html) {
    .g9_edit(file.path(s$release, "index.html"), '<a href="https://github.com/x/actions?query=branch%3Amain">Release build</a>', release_html)
    .g9_edit(file.path(s$dev, "index.html"), '<a href="https://github.com/x/actions?query=branch%3Adev">Dev build</a>', dev_html)
    s
  }
  one_line <- function(x) gsub("\n", " ", x)
  s <- with_sidebar(.g9_sites(), one_line(html$release), one_line(html$dev))
  on.exit(unlink(s$base, recursive = TRUE))
  testthat::expect_length(g$assert_release_site(s$release), 0L)
  testthat::expect_length(g$assert_dev_site(s$dev), 0L)

  # Planted defect 1: the Dev flavor kept the Release markup (rewrite did not run).
  d <- with_sidebar(.g9_sites(), one_line(html$release), one_line(html$release))
  on.exit(unlink(d$base, recursive = TRUE), add = TRUE)
  out <- paste(g$assert_dev_site(d$dev), collapse = " ")
  testthat::expect_match(out, "no Dev build link")
  testthat::expect_match(out, "links to the Release build")
  # Planted defect 3: the words stay in the Dev flavor, the sidebar link is gone.
  p <- with_sidebar(.g9_sites(), one_line(html$release), one_line(html$dev))
  on.exit(unlink(p$base, recursive = TRUE), add = TRUE)
  .g9_edit(file.path(p$dev, "index.html"), "branch%3Adev\">Dev build</a>", "branch%3Adev\">Builds</a> Dev build")
  testthat::expect_match(paste(g$assert_dev_site(p$dev), collapse = " "), "no Dev build link", fixed = TRUE)
  # Planted defect 2: the Release flavor shipped the Dev markup.
  r <- with_sidebar(.g9_sites(), one_line(html$dev), one_line(html$dev))
  on.exit(unlink(r$base, recursive = TRUE), add = TRUE)
  testthat::expect_match(paste(g$assert_release_site(r$release), collapse = " "), "links to the Dev build")
  testthat::expect_match(paste(g$assert_release_site(r$release), collapse = " "), "no Release build link")
})

testthat::test_that("G9 needs a Dev build link, not the words, and checks its target", {
  g <- .g9_env("check-built-site.R")
  s <- .g9_sites()
  on.exit(unlink(s$base, recursive = TRUE))
  idx <- file.path(s$dev, "index.html")
  link <- '<a href="https://github.com/x/actions?query=branch%3Adev">Dev build</a>'
  testthat::expect_length(g$assert_dev_site(s$dev), 0L)
  # The words alone, in prose, are not a link.
  .g9_edit(idx, link, "<p>Dev build</p>")
  out <- g$assert_dev_site(s$dev)
  testthat::expect_match(paste(out, collapse = " "), "G9 dev: no Dev build link", fixed = TRUE)
  # A link with the right label but no target is not a link to the dev workflow either.
  .g9_edit(idx, "<p>Dev build</p>", '<a>Dev build</a>')
  testthat::expect_match(paste(g$assert_dev_site(s$dev), collapse = " "), "no Dev build link|does not point at the dev branch")
  # A link to the dev workflow under another label does not count.
  .g9_edit(idx, "<a>Dev build</a>", '<a href="https://github.com/x/actions?query=branch%3Adev">Builds</a><p>Dev build</p>')
  testthat::expect_match(paste(g$assert_dev_site(s$dev), collapse = " "), "no Dev build link", fixed = TRUE)
})

testthat::test_that("check_built_sites reports a broken internal link in either site", {
  g <- .g9_env("check-built-site.R")
  s <- .g9_sites()
  on.exit(unlink(s$base, recursive = TRUE))
  crawler <- testthat::test_path("..", "..", "scripts", "check-site-links.R")
  testthat::expect_length(g$check_built_sites(s$release, s$dev, crawler), 0L)
  .g9_edit(file.path(s$dev, "index.html"), 'Release</a>', 'Release</a><a href="articles/gone.html">x</a>')
  testthat::expect_match(g$check_built_sites(s$release, s$dev, crawler), "crawl dev:.*gone.html")
})

testthat::test_that("prepare-site-flavor leaves release alone and rewrites dev in a disposable copy", {
  g <- .g9_env("prepare-site-flavor.R")
  src <- testthat::test_path("..", "..")
  testthat::skip_if_not(file.exists(file.path(src, "_pkgdown.yml")), "no source tree")
  copy <- function() {
    root <- tempfile("flavor-")
    dir.create(root)
    for (p in c("_pkgdown.yml", "pkgdown", "vignettes", "scripts")) file.copy(file.path(src, p), root, recursive = TRUE)
    root
  }
  files <- function(root) list.files(root, recursive = TRUE, full.names = TRUE)
  digest <- function(root) tools::md5sum(files(root))

  rel <- copy()
  on.exit(unlink(rel, recursive = TRUE), add = TRUE)
  before <- unname(digest(rel))
  g$prepare_site_flavor("release", rel)
  testthat::expect_identical(unname(digest(rel)), before)

  dev <- copy()
  on.exit(unlink(dev, recursive = TRUE), add = TRUE)
  g$prepare_site_flavor("dev", dev)
  yml <- readLines(file.path(dev, "_pkgdown.yml"))
  testthat::expect_true("  mode: devel" %in% yml)
  testthat::expect_false("  mode: auto" %in% yml)
  testthat::expect_match(paste(readLines(file.path(dev, "pkgdown", "index.md")), collapse = "\n"), 'ref = "dev"', fixed = TRUE)
  qmd <- unlist(lapply(list.files(file.path(dev, "vignettes"), pattern = "[.]qmd$", full.names = TRUE), readLines))
  testthat::expect_false(any(grepl("probmed/(\\)|#status-)", qmd)))

  # A drifted mode line stops the script instead of building the wrong site.
  bad <- copy()
  on.exit(unlink(bad, recursive = TRUE), add = TRUE)
  .g9_edit(file.path(bad, "_pkgdown.yml"), "  mode: auto", "  mode: release")
  testthat::expect_error(g$prepare_site_flavor("dev", bad), "mode: auto")
})

testthat::test_that("both workflows call the shared flavor script", {
  testthat::skip_if_not_installed("yaml")
  .g9_script("prepare-site-flavor.R")
  wf <- function(name) yaml::read_yaml(testthat::test_path("..", "..", ".github", "workflows", name))
  pk <- wf("pkgdown.yaml")$jobs$pkgdown$steps
  or <- function(x, y) if (is.null(x)) y else x
  dev_step <- Filter(function(s) grepl("development site from dev", or(s$name, "")), pk)
  testthat::expect_length(dev_step, 1L)
  testthat::expect_match(dev_step[[1L]]$run, "prepare-site-flavor.R dev", fixed = TRUE)
  testthat::expect_no_match(dev_step[[1L]]$run, "sed -i")
  gate <- paste(vapply(wf("release-gate.yaml")$jobs[["release-gate"]]$steps, function(s) or(s$run, ""), character(1)), collapse = "\n")
  testthat::expect_match(gate, "build-flavor-sites.sh", fixed = TRUE)
  testthat::expect_match(gate, "check-built-site.R", fixed = TRUE)
})
