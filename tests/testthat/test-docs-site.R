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

# --- Criteria 2 and 3: navbar and menu structure -------------------------------

.load_guards <- function() {
  testthat::skip_if_not_installed("yaml")
  env <- new.env()
  sys.source(.site_path("scripts", "site-guards.R"), envir = env)
  env
}

.cfg <- function(left = c("home", "start"), right = c("search", "github"), menus = list()) {
  list(navbar = list(
    structure = list(left = as.list(left), right = as.list(right)),
    components = menus
  ))
}

.menu <- function(...) list(menu = list(...))
.entry <- function(text, href = NULL) if (is.null(href)) list(text = text) else list(text = text, href = href)

testthat::test_that("the menu guard flags too many top-level navbar items", {
  g <- .load_guards()
  cfg <- .cfg(left = letters[1:7], right = c("search", "github"))
  testthat::expect_match(g$.menu_problems(cfg), "top-level", all = FALSE)
  testthat::expect_length(g$.menu_problems(.cfg()), 0L)
})

testthat::test_that("the menu guard flags a group over the link cap, split at separators", {
  g <- .load_guards()
  links <- lapply(1:8, function(i) .entry(paste("Page", i), paste0("articles/p", i, ".html")))
  big <- do.call(.menu, c(list(.entry("Group")), links))
  cfg <- .cfg(menus = list(a = big))
  testthat::expect_match(g$.menu_problems(cfg), "group", all = FALSE)
  split_menu <- do.call(.menu, c(links[1:4], list(.entry("-----")), links[5:8]))
  testthat::expect_length(g$.menu_problems(.cfg(menus = list(a = split_menu))), 0L)
})

testthat::test_that("the menu guard flags an emoji in a menu label", {
  g <- .load_guards()
  menu <- .menu(.entry("\U0001F4CA Dashboard", "https://example.org"))
  testthat::expect_match(g$.menu_problems(.cfg(menus = list(a = menu))), "emoji", all = FALSE)
  testthat::expect_length(g$.menu_problems(.cfg(menus = list(a = .menu(.entry("Dashboard", "x"))))), 0L)
})

testthat::test_that("the article guard flags an article in no menu or in two menus", {
  g <- .load_guards()
  menus <- list(
    a = .menu(.entry("One", "articles/one.html"), .entry("Two", "articles/two.html")),
    b = .menu(.entry("Two again", "articles/two.html"))
  )
  found <- g$.article_menu_problems(.cfg(menus = menus), c("one", "two", "three"))
  testthat::expect_match(found, "three", all = FALSE)
  testthat::expect_match(found, "two", all = FALSE)
  ok <- .cfg(menus = list(a = .menu(.entry("One", "articles/one.html"))))
  testthat::expect_length(g$.article_menu_problems(ok, "one"), 0L)
})

testthat::test_that("the Start menu opens with the start-here page", {
  g <- .load_guards()
  bad <- .cfg(menus = list(start = .menu(.entry("Intro", "articles/introduction.html"))))
  testthat::expect_match(g$.start_menu_problems(bad), "start-here", all = FALSE)
  good <- .cfg(menus = list(start = .menu(.entry("Where to start", "articles/start-here.html"))))
  testthat::expect_length(g$.start_menu_problems(good), 0L)
  testthat::expect_match(g$.start_menu_problems(.cfg()), "Start menu", all = FALSE)
})

testthat::test_that("the real _pkgdown.yml passes the menu rules", {
  g <- .load_guards()
  cfg <- yaml::read_yaml(.site_path("_pkgdown.yml"))
  articles <- sub("[.]qmd$", "", list.files(.site_path("vignettes"), pattern = "[.]qmd$"))
  testthat::expect_equal(g$.menu_problems(cfg), character())
  testthat::expect_equal(g$.article_menu_problems(cfg, articles), character())
  testthat::expect_equal(g$.start_menu_problems(cfg), character())
})

testthat::test_that("the articles-index guard flags a vignette pkgdown would reject", {
  g <- .load_guards()
  cfg <- list(articles = list(list(title = "A", contents = list("one", "two"))))
  testthat::expect_match(g$.article_index_problems(cfg, c("one", "two", "three")), "three")
  testthat::expect_length(g$.article_index_problems(cfg, c("one", "two")), 0L)
})

testthat::test_that("every vignette is in the real articles index", {
  g <- .load_guards()
  cfg <- yaml::read_yaml(.site_path("_pkgdown.yml"))
  articles <- sub("[.]qmd$", "", list.files(.site_path("vignettes"), pattern = "[.]qmd$"))
  testthat::expect_equal(g$.article_index_problems(cfg, articles), character())
})

# --- Criteria 1 and 3: the home page ------------------------------------------

.readme_fixture <- function(n_h2 = 4, which_at = 5, status_at = 6, link = TRUE) {
  lines <- rep("text", 130)
  lines[1] <- if (link) "[start](articles/start-here.html)" else "no link"
  lines[which_at] <- "## Which function do I need?"
  lines[status_at] <- "## Status and known limitations"
  extra <- setdiff(seq(10, 10 + n_h2 - 1), c(which_at, status_at))
  lines[extra] <- "## Another section"
  lines
}

testthat::test_that("the home guard accepts a compliant page", {
  g <- .load_guards()
  testthat::expect_length(g$.readme_problems(.readme_fixture()), 0L)
})

testthat::test_that("the home guard flags each rule when it is broken", {
  g <- .load_guards()
  testthat::expect_match(g$.readme_problems(.readme_fixture(n_h2 = 12)), "H2 sections", all = FALSE)
  testthat::expect_match(g$.readme_problems(.readme_fixture(which_at = 90)), "Which function", all = FALSE)
  testthat::expect_match(g$.readme_problems(.readme_fixture(status_at = 125)), "Status and known", all = FALSE)
  testthat::expect_match(g$.readme_problems(.readme_fixture(link = FALSE)), "start-here", all = FALSE)
})

testthat::test_that("a heading-like comment inside a code fence is not counted as an H2", {
  g <- .load_guards()
  lines <- c("```r", "## not a heading", "```", .readme_fixture())
  testthat::expect_length(g$.h2_lines(lines), length(g$.h2_lines(.readme_fixture())))
})

testthat::test_that("the real README.qmd meets the home-page rules", {
  g <- .load_guards()
  testthat::expect_equal(g$.readme_problems(readLines(.site_path("README.qmd"), warn = FALSE)), character())
})

# --- Criterion 4: article pages -------------------------------------------------

.article_fixture <- function(description = TRUE, lead = TRUE, crumb = TRUE, n_next = 1L) {
  c("---", "title: \"T\"", if (description) "description: \"Short summary.\"", "---", "",
    if (crumb) "[Home](https://data-wise.github.io/probmed/) › T", "",
    if (lead) "**Use this when:** you need it.", "",
    rep(c("::: {.next-action}", "**Next:** go.", ":::"), n_next))
}

testthat::test_that("the article guard accepts a complete article", {
  g <- .load_guards()
  testthat::expect_length(g$.article_problems(.article_fixture()), 0L)
})

testthat::test_that("the article guard flags each missing element", {
  g <- .load_guards()
  testthat::expect_match(g$.article_problems(.article_fixture(description = FALSE)), "description", all = FALSE)
  testthat::expect_match(g$.article_problems(.article_fixture(lead = FALSE)), "Use this when", all = FALSE)
  testthat::expect_match(g$.article_problems(.article_fixture(crumb = FALSE)), "breadcrumb", all = FALSE)
  testthat::expect_match(g$.article_problems(.article_fixture(n_next = 0L)), "next-action", all = FALSE)
  testthat::expect_match(g$.article_problems(.article_fixture(n_next = 2L)), "next-action", all = FALSE)
})

testthat::test_that("the article guard ignores elements that sit inside a code fence", {
  g <- .load_guards()
  lines <- c("---", "title: \"T\"", "---", "```", "**Use this when:** x", "```")
  testthat::expect_match(g$.article_problems(lines), "Use this when", all = FALSE)
})

testthat::test_that("every real article has the four page elements", {
  g <- .load_guards()
  files <- list.files(.site_path("vignettes"), pattern = "[.]qmd$", full.names = TRUE)
  problems <- unlist(lapply(files, function(f) {
    p <- g$.article_problems(readLines(f, warn = FALSE))
    if (length(p)) paste0(basename(f), ": ", p) else character()
  }))
  testthat::expect_equal(problems, character())
})

# --- Article meta descriptions (post-build step) ---------------------------------

.load_meta <- function() {
  testthat::skip_if_not_installed("yaml")
  env <- new.env()
  sys.source(.site_path("scripts", "add-article-meta.R"), envir = env)
  env
}

.meta_fixture <- function(desc = "Short <b>\"x\"</b> & more.", title = TRUE) {
  dir <- tempfile("meta-fixture-"); dir.create(dir)
  qmd <- file.path(dir, "a.qmd")
  writeLines(c("---", "title: \"A\"", if (!is.null(desc)) paste0("description: ", encodeString(desc, quote = "'")), "---", "", "body"), qmd)
  html <- file.path(dir, "a.html")
  writeLines(c("<html><head>", if (title) "<title>A</title>", "</head><body></body></html>"), html)
  list(dir = dir, qmd = qmd, html = html)
}

testthat::test_that("the description is read from the front matter and escaped into the page", {
  m <- .load_meta(); fx <- .meta_fixture()
  testthat::expect_true(m$add_article_meta(fx$html, m$article_description(fx$qmd)))
  page <- paste(readLines(fx$html, warn = FALSE), collapse = "\n")
  testthat::expect_match(page, "name=\"description\" content=\"Short &lt;b&gt;&quot;x&quot;&lt;/b&gt; &amp; more.\"", fixed = TRUE)
  testthat::expect_match(page, "og:description", fixed = TRUE)
  unlink(fx$dir, recursive = TRUE)
})

testthat::test_that("adding the description twice leaves one copy", {
  m <- .load_meta(); fx <- .meta_fixture()
  m$add_article_meta(fx$html, m$article_description(fx$qmd))
  testthat::expect_false(m$add_article_meta(fx$html, m$article_description(fx$qmd)))
  testthat::expect_equal(sum(grepl("name=\"description\"", readLines(fx$html, warn = FALSE))), 1L)
  unlink(fx$dir, recursive = TRUE)
})

testthat::test_that("a page without a title is an error, and a missing description is skipped", {
  m <- .load_meta()
  fx <- .meta_fixture(title = FALSE)
  testthat::expect_error(m$add_article_meta(fx$html, "d"), "no <title>")
  fx2 <- .meta_fixture(desc = NULL)
  testthat::expect_true(is.na(m$article_description(fx2$qmd)))
  testthat::expect_false(m$add_article_meta(fx2$html, NA_character_))
  unlink(c(fx$dir, fx2$dir), recursive = TRUE)
})

testthat::test_that("the site step adds a tag to every built article page", {
  m <- .load_meta()
  site <- tempfile("site-"); dir.create(file.path(site, "articles"), recursive = TRUE)
  qmds <- list.files(.site_path("vignettes"), pattern = "[.]qmd$", full.names = TRUE)
  for (q in qmds) {
    writeLines("<html><head><title>x</title></head></html>", file.path(site, "articles", sub("[.]qmd$", ".html", basename(q))))
  }
  testthat::expect_equal(m$add_site_article_meta(site, .site_path("vignettes")), length(qmds))
  unlink(site, recursive = TRUE)
})

# --- Criterion 5: theme --------------------------------------------------------

testthat::test_that("the theme guard flags a Bootswatch theme, a small base font and a leftover file", {
  g <- .load_guards()
  ok <- list(template = list(bslib = list(`font-size-base` = "1rem")))
  testthat::expect_length(g$.theme_problems(ok), 0L)
  bad <- list(template = list(bootswatch = "litera", bslib = list(`font-size-base` = "0.925rem")))
  found <- g$.theme_problems(bad, bak_exists = TRUE)
  testthat::expect_length(found, 3L)
  testthat::expect_match(found, "Bootswatch", all = FALSE)
  testthat::expect_match(found, "font-size-base", all = FALSE)
  testthat::expect_match(found, "extra.css.bak", all = FALSE)
  testthat::expect_match(g$.theme_problems(list(template = list())), "font-size-base", all = FALSE)
})

testthat::test_that("the real _pkgdown.yml meets the theme rules", {
  g <- .load_guards()
  cfg <- yaml::read_yaml(.site_path("_pkgdown.yml"))
  bak <- file.exists(testthat::test_path("..", "..", "pkgdown", "extra.css.bak"))
  testthat::expect_equal(g$.theme_problems(cfg, bak_exists = bak), character())
})

# --- Criterion 11: contrast ---------------------------------------------------------

testthat::test_that("the contrast function reproduces known ratios", {
  g <- .load_guards()
  testthat::expect_equal(g$.contrast("#000000", "#ffffff"), 21, tolerance = 1e-6)
  testthat::expect_equal(round(g$.contrast("#909294", "#e9e9ea"), 2), 2.57)
  testthat::expect_gte(g$.contrast("#495057", "#e9e9ea"), 4.5)
})

testthat::test_that("the version-label colour is read from the stylesheet", {
  g <- .load_guards()
  testthat::expect_equal(g$.version_label_color(c(".navbar small.nav-text {", "  color: #495057;", "}")), "#495057")
  testthat::expect_true(is.na(g$.version_label_color(".a { color: #111111; }")))
})

testthat::test_that("the navbar version label meets 4.5:1 against the measured navbar background", {
  g <- .load_guards()
  scss <- .site_path("pkgdown", "extra.scss")
  colour <- g$.version_label_color(readLines(scss, warn = FALSE))
  testthat::expect_false(is.na(colour))
  # Both themes use the same indigo navigation bar.
  testthat::expect_gte(g$.contrast(colour, "#1D1946"), 4.5)
})

testthat::test_that("theme selection is enabled and reachable from the navbar", {
  testthat::skip_if_not_installed("yaml")
  cfg <- yaml::read_yaml(.site_path("_pkgdown.yml"))
  testthat::expect_true(cfg$template[["light-switch"]])
  testthat::expect_equal(sum(cfg$navbar$structure$right == "lightswitch"), 1L)
})

# --- Layout shift: metric-matched fallback fonts --------------------------------------

testthat::test_that("the fallback-font guard flags a missing face and an unused face", {
  g <- .load_guards()
  face <- function(f) sprintf("@font-face { font-family: \"%s Fallback\"; src: local(\"Arial\"); size-adjust: 100%%; }", f)
  stack <- ":root { --a: Inter, \"Inter Fallback\"; --b: \"Fira Code\", \"Fira Code Fallback\"; } h1 { font-family: Montserrat, \"Montserrat Fallback\"; }"
  ok <- c(face("Inter"), face("Montserrat"), face("Fira Code"), stack)
  testthat::expect_length(g$.font_fallback_problems(ok), 0L)
  testthat::expect_match(g$.font_fallback_problems(ok[-2]), "Montserrat", all = FALSE)
  testthat::expect_match(g$.font_fallback_problems(c(face("Inter"), face("Montserrat"), face("Fira Code"), ":root { --a: Inter; }")), "not used", all = FALSE)
})

testthat::test_that("the real stylesheet declares and uses the fallback faces", {
  g <- .load_guards()
  testthat::expect_equal(g$.font_fallback_problems(readLines(.site_path("pkgdown", "extra.scss"), warn = FALSE)), character())
})

# --- Workflow wiring -------------------------------------------------------------------

testthat::test_that("the workflow guard flags a missing or misplaced meta step", {
  g <- .load_guards()
  deploy <- "JamesIves/github-pages-deploy-action@v4"
  good <- list(
    list(run = "pkgdown::build_site_github_pages()"),
    list(run = "Rscript scripts/add-article-meta.R docs vignettes"),
    list(name = "Publish release", uses = deploy),
    list(name = "Publish development", uses = deploy)
  )
  testthat::expect_length(g$.workflow_meta_problems(good), 0L)
  testthat::expect_match(g$.workflow_meta_problems(good[-2]), "never runs")
  for (order in list(c(1, 3, 2, 4), c(1, 4, 2, 3), c(2, 1, 3, 4), c(1, 2), c(2, 3, 4))) {
    testthat::expect_match(g$.workflow_meta_problems(good[order]), "after the build")
  }
  good[[2]]$run <- "# Rscript scripts/add-article-meta.R"
  testthat::expect_match(g$.workflow_meta_problems(good), "never runs")
})

testthat::test_that("the real workflow adds metadata before both Pages deployments", {
  g <- .load_guards()
  wf <- yaml::read_yaml(.site_path(".github", "workflows", "pkgdown.yaml"))
  steps <- wf$jobs$pkgdown$steps
  testthat::expect_equal(g$.workflow_meta_problems(steps), character())
  testthat::expect_length(g$.pages_deploy_steps(steps), 2L)
})

testthat::test_that("a relative breadcrumb link is flagged (CRAN flags relative paths in vignette HTML)", {
  g <- .load_guards()
  lines <- .article_fixture()
  lines[grepl("Home", lines)] <- "[Home](../index.html) \u203a T"
  testthat::expect_match(g$.article_problems(lines), "breadcrumb", all = FALSE)
})

# --- Claims: lifecycle badges -----------------------------------------------------------

testthat::test_that("the lifecycle guard flags an unqualified stable badge", {
  g <- .load_guards()
  stable <- "[![Lifecycle: stable](https://img.shields.io/badge/lifecycle-stable-brightgreen.svg)](x)"
  core <- "[![r-universe and GitHub, not on CRAN](https://img.shields.io/badge/r--universe%20and%20GitHub-not%20on%20CRAN-lightgrey.svg)](x)"
  testthat::expect_match(g$.lifecycle_problems(stable), "stable", all = FALSE)
  testthat::expect_length(g$.lifecycle_problems(core), 0L)
  testthat::expect_length(g$.lifecycle_problems(character()), 0L)
})

testthat::test_that("the real README has no unqualified lifecycle stable badge", {
  g <- .load_guards()
  testthat::expect_equal(g$.lifecycle_problems(readLines(.site_path("README.qmd"), warn = FALSE)), character())
})

# --- Crawler: absolute links to the site's own URL are checked, not skipped -------------

testthat::test_that("the crawler checks absolute links to the site's own base URL", {
  crawler <- .load_crawler()
  dir <- .new_fixture_dir()
  .write_fixture_site(dir, c(
    "<a href=\"https://data-wise.github.io/probmed/articles/a.html#sec\">own, ok</a>",
    "<a href=\"https://data-wise.github.io/probmed/articles/missing.html\">own, broken page</a>",
    "<a href=\"https://data-wise.github.io/probmed/articles/a.html#nope\">own, broken fragment</a>",
    "<a href=\"https://data-wise.github.io/probmed/\">own root</a>",
    "<a href=\"https://example.org/x\">external, skipped</a>"
  ))
  found <- crawler$.crawl_site(dir, base_url = "https://data-wise.github.io/probmed/")
  testthat::expect_setequal(
    found$href,
    c("https://data-wise.github.io/probmed/articles/missing.html",
      "https://data-wise.github.io/probmed/articles/a.html#nope")
  )
  unlink(dir, recursive = TRUE)
})

testthat::test_that("both documentation sites are reachable outside the collapsed menu", {
  testthat::skip_if_not_installed("yaml")
  testthat::skip_if_not_installed("xml2")
  cfg <- yaml::read_yaml(.site_path("_pkgdown.yml"))
  nav <- xml2::read_html(cfg$template$includes$before_navbar)
  links <- xml2::xml_find_all(nav, "//div[@class='pm-switch']/a")
  testthat::expect_equal(xml2::xml_text(links), c("Release", "Dev"))
  testthat::expect_equal(xml2::xml_attr(links, "href"),
                         paste0("https://data-wise.github.io/probmed/", c("", "dev/")))
  testthat::expect_false("versions" %in% cfg$navbar$structure$right)
  # pkgdown assigns an invalid absolute src to inline scripts in 404.html.
  testthat::expect_length(xml2::xml_find_all(nav, "//script[not(@src)]"), 0L)
  testthat::expect_true(file.exists(.site_path("pkgdown", "extra.js")))
})

testthat::test_that("release uploads exclude the tracked development site", {
  testthat::skip_if_not_installed("yaml")
  steps <- yaml::read_yaml(.site_path(".github", "workflows", "pkgdown.yaml"))$jobs$pkgdown$steps
  release <- which(vapply(steps, function(x) identical(x$with$folder, "docs"), logical(1)))
  testthat::expect_length(release, 1L)
  guard <- steps[[release - 1L]]
  testthat::expect_identical(guard[["if"]], "github.ref_name != 'dev'")
  testthat::expect_match(guard$run, "test ! -e docs/dev", fixed = TRUE)
})

# ADR-004 work item 2: the release deploy removes pages the new build no longer produces
# (clean: true), keeps the separately deployed dev/ tree, and checks gh-pages afterwards.
testthat::test_that("the release deploy cleans stale pages, keeps dev/ and checks gh-pages", {
  g <- .load_guards()
  steps <- yaml::read_yaml(.site_path(".github", "workflows", "pkgdown.yaml"))$jobs$pkgdown$steps
  testthat::expect_equal(g$.release_deploy_problems(steps), character())
  release <- which(vapply(steps, function(x) identical(x$with$folder, "docs"), logical(1)))
  planted <- function(edit) {
    s <- steps
    s <- edit(s)
    paste(g$.release_deploy_problems(s), collapse = " | ")
  }
  testthat::expect_match(planted(function(s) { s[[release]]$with$clean <- FALSE; s }), "clean: true")
  testthat::expect_match(planted(function(s) { s[[release]]$with[["clean-exclude"]] <- NULL; s }), "exclude /dev/")
  testthat::expect_match(planted(function(s) { s[[release]]$with[["clean-exclude"]] <- "dev"; s }), "exclude /dev/")
  testthat::expect_match(planted(function(s) { s[[release]]$with[["target-folder"]] <- "x"; s }), "target-folder")
  testthat::expect_match(planted(function(s) s[-(release + 1L)]), "after the deploy")
  testthat::expect_match(planted(function(s) s[-(release + 2L)]), "after the deploy")
  testthat::expect_match(planted(function(s) s[-release]), "exactly one release deploy")
  pre <- which(vapply(steps, function(x) grepl("docs/index.html", if (is.null(x$run)) "" else x$run, fixed = TRUE), logical(1)))
  testthat::expect_length(pre, 1L)
  testthat::expect_true(pre < release)
  testthat::expect_match(planted(function(s) s[-pre]), "before the release deploy")
  # The dev deploy still cleans only its own folder.
  dev <- which(vapply(steps, function(x) identical(x$with$folder, "docs/dev"), logical(1)))
  testthat::expect_identical(steps[[dev]]$with[["target-folder"]], "dev")
})

testthat::test_that("only the separately deployed dev homepage can be absent", {
  crawler <- .load_crawler()
  dir <- .new_fixture_dir()
  on.exit(unlink(dir, recursive = TRUE))
  home <- "https://data-wise.github.io/probmed/dev/"
  missing <- paste0(home, "missing.html")
  .write_fixture_site(dir, sprintf('<a href="%s">test</a>', c(home, missing)))
  testthat::expect_equal(crawler$.crawl_site(dir)$href, missing)
  dir.create(file.path(dir, "dev"))
  testthat::expect_setequal(crawler$.crawl_site(dir)$href, c(home, missing))
  dev <- file.path(dir, "dev")
  page <- file.path(dev, "page.html")
  writeLines(sprintf('<a href="%s">Dev</a>', home), page)
  testthat::expect_equal(crawler$.crawl_site(dev)$href, home)
  unlink(page)
  writeLines(sprintf('<a href="%s">Dev</a>', c(home, missing)), file.path(dev, "index.html"))
  testthat::expect_equal(crawler$.crawl_site(dev)$href, missing)
  writeLines("<html><body>Dev</body></html>", file.path(dev, "index.html"))
  testthat::expect_equal(crawler$.crawl_site(dir)$href, missing)
})

testthat::test_that("home and installation guidance match the documented version", {
  for (file in c("README.qmd", "README.md", "vignettes/introduction.qmd")) {
    lines <- readLines(.site_path(file), warn = FALSE)
    install <- grep("pak::pak", lines, value = TRUE)
    testthat::expect_length(install, 1L)
    testthat::expect_match(install, 'pak::pak("Data-Wise/probmed")', fixed = TRUE)
    testthat::expect_false(grepl("@", install, fixed = TRUE))
    testthat::expect_false(any(grepl("medfit 0[.]3[.]2|0[.]5 meaning no mediation effect", lines)))
    testthat::expect_false(any(grepl("github[.]io/probmed/dev/", lines)))
  }
})

testthat::test_that("Release homepage guards reject individual regressions", {
  check <- .load_guards()$.home_problems
  page <- readLines(.site_path("pkgdown", "index.md"), warn = FALSE)
  testthat::expect_equal(check(page), character())
  testthat::expect_length(.cran_claim_problems(page), 0L)
  defects <- c(
    "set.seed(123)", 'pak::pak("Data-Wise/probmed")', "#status-and-known-limitations",
    "0.550", "0.534", "0.568", "--high:56.8%", "a tie ½",
    "0.5 neutral", "id=\"features\"", "r-universe and GitHub · not on CRAN"
  )
  for (defect in defects) {
    broken <- sub(defect, "changed", page, fixed = TRUE)
    testthat::expect_true(length(check(broken)) > 0L, info = defect)
  }
  testthat::expect_match(check(c(page, "All estimands are stable.")), "stability")
})

.sidebar_package <- function() {
  sidebar <- yaml::read_yaml(.site_path("_pkgdown.yml"))$home$sidebar
  list(sidebar = sidebar, doc = xml2::read_html(sidebar$components$package$text))
}

testthat::test_that("the homepage sidebar follows medfit: plain package links, one badge row", {
  testthat::skip_if_not_installed("yaml")
  testthat::skip_if_not_installed("xml2")
  p <- .sidebar_package()
  testthat::expect_identical(
    unlist(p$sidebar$structure),
    c("package", "links", "license", "citation", "authors", "dev")
  )
  # pkgdown's built-in license component needs no declaration here. The community section is
  # left out: .github/CONTRIBUTING.md is not written for site readers, and the navbar
  # already links the ecosystem contributing guide.
  testthat::expect_null(p$sidebar$components$license)
  testthat::expect_false("community" %in% p$sidebar$structure)
  testthat::expect_null(p$sidebar$components$community)
  testthat::expect_false(grepl("pm-package", p$sidebar$components$package$text, fixed = TRUE))
  testthat::expect_length(xml2::xml_find_all(p$doc, "//span"), 0L)

  plain <- xml2::xml_find_all(p$doc, "//div[@class='package-links']/a")
  testthat::expect_identical(
    stats::setNames(xml2::xml_attr(plain, "href"), xml2::xml_text(plain)),
    c(
      "Release notes" = "news/index.html",
      "Installation" = "#installation",
      "Function reference" = "reference/index.html",
      "Release build" = "https://github.com/Data-Wise/probmed/actions/workflows/pkgdown.yaml?query=branch%3Amain"
    )
  )
  badges <- xml2::xml_find_all(p$doc, "//div[@class='package-badges']/a")
  testthat::expect_identical(
    xml2::xml_attr(xml2::xml_find_all(badges, "img"), "alt"),
    c("Latest GitHub release", "r-universe version", "Requires R 4.1 or later")
  )
  testthat::expect_identical(
    xml2::xml_attr(badges, "href"),
    c("https://github.com/Data-Wise/probmed/releases/latest",
      "https://data-wise.r-universe.dev/probmed", "#installation")
  )
  imgs <- xml2::xml_find_all(badges, "img")
  # xml_attr() gives NA for a missing attribute, and nzchar(NA) is TRUE, so match the digits.
  testthat::expect_true(all(grepl("^[1-9][0-9]*$", xml2::xml_attr(imgs, "width"))))
  testthat::expect_true(all(grepl("^[1-9][0-9]*$", xml2::xml_attr(imgs, "height"))))
  srcs <- xml2::xml_attr(imgs, "src")
  testthat::expect_true(all(startsWith(srcs, "https://img.shields.io/")))
  testthat::expect_true(all(grepl("color=0b5d5e", srcs, fixed = TRUE) | grepl("-0b5d5e", srcs, fixed = TRUE)))
  testthat::expect_true(all(grepl("labelColor=49465f", srcs, fixed = TRUE)))
  # shields.io no longer serves /r-universe/v/ (it returns "404: badge not found",
  # also for ropensci/magick); the badge reads the r-universe API instead.
  testthat::expect_false(any(grepl("shields.io/r-universe/", srcs, fixed = TRUE)))
  testthat::expect_true(any(grepl("data-wise.r-universe.dev%2Fapi%2Fpackages%2Fprobmed", srcs, fixed = TRUE)))
  # The dynamic-JSON route needs the JSONPath of the version field (case-sensitive: the
  # r-universe key is `Version`) and the label; without them shields renders "not found".
  ru <- srcs[grepl("r-universe.dev", srcs, fixed = TRUE)]
  testthat::expect_length(ru, 1L)
  testthat::expect_match(ru, "^https://img.shields.io/badge/dynamic/json\\?")
  testthat::expect_match(ru, "query=%24.Version(&|$)")
  testthat::expect_match(ru, "label=r-universe(&|$)")
  # probmed is not on CRAN, so no CRAN badge is tracked.
  testthat::expect_false(any(grepl("cran", srcs, ignore.case = TRUE)))
})

testthat::test_that("the R badge states the R requirement of DESCRIPTION", {
  testthat::skip_if_not_installed("yaml")
  testthat::skip_if_not_installed("xml2")
  depends <- read.dcf(.site_path("DESCRIPTION"), fields = "Depends")[1L, 1L]
  version <- sub("^.*R \\(>= ([0-9.]+)\\).*$", "\\1", gsub("\\s+", " ", depends))
  testthat::expect_match(version, "^[0-9]+(\\.[0-9]+)+$")
  p <- .sidebar_package()
  img <- xml2::xml_find_first(p$doc, "//img[contains(@alt, 'Requires R')]")
  testthat::expect_identical(xml2::xml_attr(img, "alt"), paste0("Requires R ", version, " or later"))
  src <- utils::URLdecode(xml2::xml_attr(img, "src"))
  testthat::expect_match(src, paste0("/badge/R-\u2265 ", gsub(".", "\\.", version, fixed = TRUE), "-0b5d5e"))
})

testthat::test_that("the Links block adds r-universe and the feature request link", {
  testthat::skip_if_not_installed("yaml")
  links <- yaml::read_yaml(.site_path("_pkgdown.yml"))$home$links
  hrefs <- stats::setNames(vapply(links, `[[`, "", "href"), vapply(links, `[[`, "", "text"))
  testthat::expect_identical(hrefs[["View on r-universe"]], "https://data-wise.r-universe.dev/probmed")
  testthat::expect_identical(hrefs[["Request Feature"]], "https://github.com/data-wise/probmed/issues/new")
})

testthat::test_that("the sidebar carries no dead status-updater code", {
  js <- paste(readLines(.site_path("pkgdown", "extra.js"), warn = FALSE), collapse = "\n")
  scss <- paste(readLines(.site_path("pkgdown", "extra.scss"), warn = FALSE), collapse = "\n")
  for (dead in c("pm-package", "pm-version", "pm-build")) {
    testthat::expect_false(grepl(dead, js, fixed = TRUE), info = dead)
    testthat::expect_false(grepl(dead, scss, fixed = TRUE), info = dead)
  }
  testthat::expect_true(grepl("pm-switch", js, fixed = TRUE))
  testthat::expect_true(grepl(".package-badges", scss, fixed = TRUE))
  testthat::expect_true(grepl(".package-links", scss, fixed = TRUE))
})

testthat::test_that("only a verified CRAN listing adds a version badge", {
  testthat::skip_if_not_installed("yaml")
  testthat::skip_if_not_installed("xml2")
  g <- new.env()
  sys.source(.site_path("scripts", "add-cran-badge.R"), envir = g)
  path <- tempfile()
  on.exit(unlink(path))
  file.copy(.site_path("_pkgdown.yml"), path)
  original <- readLines(path)
  entry <- function(name, version) data.frame(Package = name, Version = version)
  valid <- entry("probmed", "1.2-3")
  for (index in list(NULL, entry("probmed2", "1.2"), entry("probmed", "<bad>"),
                     entry("probmed", NA), rbind(valid, valid))) {
    g$add_cran_badge(path, index)
    testthat::expect_identical(readLines(path), original)
  }
  g$add_cran_badge(path, valid)
  g$add_cran_badge(path, valid)
  html <- yaml::read_yaml(path)$home$sidebar$components$package$text
  doc <- xml2::read_html(html)
  badges <- xml2::xml_find_all(doc, "//div[@class='package-badges']/a")
  testthat::expect_length(badges, 4L)
  hrefs <- xml2::xml_attr(badges, "href")
  testthat::expect_identical(sum(hrefs == "https://cran.r-project.org/package=probmed"), 1L)
  cran <- badges[hrefs == "https://cran.r-project.org/package=probmed"]
  testthat::expect_identical(xml2::xml_attr(xml2::xml_find_first(cran, "img"), "alt"), "Current CRAN version")
  testthat::expect_match(xml2::xml_attr(xml2::xml_find_first(cran, "img"), "src"),
                         "^https://img.shields.io/cran/v/probmed\\?label=CRAN&color=0b5d5e&labelColor=49465f$")
  # Like the tracked badges, it reserves its box (no layout shift once it loads).
  cran_img <- xml2::xml_find_first(cran, "img")
  testthat::expect_match(xml2::xml_attr(cran_img, "width"), "^[1-9][0-9]*$")
  testthat::expect_match(xml2::xml_attr(cran_img, "height"), "^[1-9][0-9]*$")
  # The badge follows the GitHub badge, as in medfit's row, and the plain links are untouched.
  testthat::expect_identical(hrefs[1:2], c("https://github.com/Data-Wise/probmed/releases/latest",
                                           "https://cran.r-project.org/package=probmed"))
  testthat::expect_length(xml2::xml_find_all(doc, "//div[@class='package-links']/a"), 4L)
  # A sidebar without the GitHub badge stops the build rather than silently skipping the badge.
  writeLines(sub("releases/latest", "releases", original, fixed = TRUE), path)
  testthat::expect_error(g$add_cran_badge(path, valid))
})

# --- Dev flavor: the tracked sources carry the release wording ---------------------------

# The files the Dev flavor rewrites, read from its rules so the list cannot drift from them.
.dev_flavor_files <- function() {
  flavor <- new.env()
  sys.source(.site_path("scripts", "apply-dev-flavor.R"), envir = flavor)
  names(flavor$.dev_flavor_rules())
}

.copy_flavor_sources <- function() {
  root <- tempfile("flavor")
  for (f in .dev_flavor_files()) {
    dir.create(dirname(file.path(root, f)), recursive = TRUE, showWarnings = FALSE)
    file.copy(.site_path(f), file.path(root, f))
  }
  root
}

testthat::test_that("the Dev flavor rewrites the release wording for the Dev site", {
  flavor <- new.env()
  sys.source(.site_path("scripts", "apply-dev-flavor.R"), envir = flavor)
  root <- .copy_flavor_sources()
  on.exit(unlink(root, recursive = TRUE))
  flavor$apply_dev_flavor(root)
  index <- paste(readLines(file.path(root, "pkgdown", "index.md"), warn = FALSE), collapse = "\n")
  testthat::expect_match(index, 'pak::pak("Data-Wise/probmed@dev")', fixed = TRUE)
  testthat::expect_match(index, "This site documents the development version. Install it from GitHub:", fixed = TRUE)
  testthat::expect_match(index, "The development version contains the latest release and any changes since.", fixed = TRUE)
  testthat::expect_no_match(index, "This release contains", fixed = TRUE)
  cfg <- paste(readLines(file.path(root, "_pkgdown.yml"), warn = FALSE), collapse = "\n")
  testthat::expect_match(cfg, "branch%3Adev\">Dev build</a>", fixed = TRUE)
  testthat::expect_no_match(cfg, "branch%3Amain", fixed = TRUE)
  testthat::expect_no_match(cfg, "Release build", fixed = TRUE)
  intro <- paste(readLines(file.path(root, "vignettes", "introduction.qmd"), warn = FALSE), collapse = "\n")
  testthat::expect_match(intro, 'pak::pak("Data-Wise/probmed@dev")', fixed = TRUE)
})

testthat::test_that("the Dev flavor stops when a source drifted from its rules", {
  flavor <- new.env()
  sys.source(.site_path("scripts", "apply-dev-flavor.R"), envir = flavor)
  root <- .copy_flavor_sources()
  on.exit(unlink(root, recursive = TRUE))
  index <- file.path(root, "pkgdown", "index.md")
  lines <- readLines(index, warn = FALSE)
  writeLines(sub("install the release from GitHub", "use GitHub", lines, fixed = TRUE), index)
  testthat::expect_error(flavor$apply_dev_flavor(root), "install the release from GitHub")
  # A missing file also stops it.
  unlink(file.path(root, "vignettes", "introduction.qmd"))
  writeLines(lines, index)
  testthat::expect_error(flavor$apply_dev_flavor(root), "missing site file")
})

testthat::test_that("the tracked sources carry no Dev-only wording", {
  for (f in .dev_flavor_files()) {
    text <- paste(readLines(.site_path(f), warn = FALSE), collapse = "\n")
    testthat::expect_false(grepl("probmed@dev", text, fixed = TRUE), info = f)
    testthat::expect_false(grepl("Dev build", text, fixed = TRUE), info = f)
  }

})

testthat::test_that("the reference index lists every documented topic", {
  testthat::skip_if_not_installed("pkgdown")
  testthat::skip_if_not(nzchar(Sys.which("quarto")), "quarto is not on PATH")
  root <- .site_path()
  testthat::expect_no_error(suppressWarnings(pkgdown::check_pkgdown(pkg = root)))
})

testthat::test_that("the entry pages route to the sensitivity and parallel-mediation articles", {
  start <- paste(readLines(.site_path("vignettes", "start-here.qmd"), warn = FALSE), collapse = "\n")
  cook <- paste(readLines(.site_path("vignettes", "cookbook.qmd"), warn = FALSE), collapse = "\n")
  # Skips an article that is not in this checkout (a core-only main has neither).
  for (article in c("sensitivity-analysis", "parallel-mediation")) {
    if (!file.exists(file.path(dirname(.site_path("vignettes", "start-here.qmd")), paste0(article, ".qmd")))) next
    testthat::expect_match(start, paste0(article, ".html"), fixed = TRUE, info = paste("start-here:", article))
    testthat::expect_match(cook, paste0(article, ".html"), fixed = TRUE, info = paste("cookbook:", article))
  }
})

testthat::test_that("the sensitivity article ties the class A range to the Makarov bound (#194)", {
  path <- .site_path("vignettes", "sensitivity-analysis.qmd")
  text <- gsub("\\s+", " ", paste(readLines(path, warn = FALSE), collapse = " "))
  for (phrase in c("Makarov (1982)", "For a positive mediated effect", "not attained within class A",
                   "Makarov, G. D. (1982)", "26(4), 803")) {
    testthat::expect_match(text, phrase, fixed = TRUE, info = phrase)
  }
})
