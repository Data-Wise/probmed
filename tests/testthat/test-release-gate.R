# Planted-defect controls for scripts/release-gate.R (ADR-004). Each gate must fail on a
# planted defect and pass on a clean input. scripts/ is .Rbuildignore'd, so these skip in a
# built package; PROBMED_REQUIRE_SITE_TESTS=true turns that skip into an error.

.gate_env <- function() {
  path <- testthat::test_path("..", "..", "scripts", "release-gate.R")
  if (!file.exists(path)) {
    if (identical(Sys.getenv("PROBMED_REQUIRE_SITE_TESTS"), "true")) {
      stop("missing scripts/release-gate.R", call. = FALSE)
    }
    testthat::skip("scripts/ is not part of this build")
  }
  env <- new.env()
  sys.source(path, envir = env)
  env
}

.exports <- c("pmed", "PmedResult", "extract_mediation", "pmed_sensitivity",
              "pmed_probability_sensitivity", "sensitivity_catalog", "sensitivity_info")

testthat::test_that("G0 needs a dated record naming the items and every channel", {
  g <- .gate_env()
  good <- c("## G0 record", "Recorded 2026-12-20: exception for pmed_sensitivity,",
            "pmed_probability_sensitivity, sensitivity_catalog, sensitivity_info, the",
            "parallel method and multilevel_designs on main, the Release site,",
            "GitHub releases and r-universe.", "## Next")
  testthat::expect_length(g$gate_g0(good, "0.6.0", "v0.5.0"), 0L)
  testthat::expect_match(g$gate_g0(c("## Decision"), "0.6.0", "v0.5.0"), "no 'G0 record'")
  no_channel <- sub("r-universe", "elsewhere", good, fixed = TRUE)
  testthat::expect_match(paste(g$gate_g0(no_channel, "0.6.0", "v0.5.0"), collapse = " "), "r-universe")
  no_date <- sub("2026-12-20", "today", good, fixed = TRUE)
  testthat::expect_match(paste(g$gate_g0(no_date, "0.6.0", "v0.5.0"), collapse = " "), "no date")
  # Once the version is tagged the record is no longer demanded.
  testthat::expect_length(g$gate_g0(c("## Decision"), "0.6.0", c("v0.5.0", "v0.6.0")), 0L)
})

testthat::test_that("G1 rejects a reused, older or development version", {
  g <- .gate_env()
  testthat::expect_length(g$gate_g1("0.6.0", c("v0.4.2", "v0.5.0"), "0.5.0.9000"), 0L)
  testthat::expect_match(g$gate_g1("0.5.0", c("v0.4.2", "v0.5.0"), "0.5.0.9000"), "already exists", all = FALSE)
  testthat::expect_match(g$gate_g1("0.4.3", c("v0.5.0"), "0.5.0.9000"), "not newer", all = FALSE)
  testthat::expect_match(g$gate_g1("0.6.0.9000", "v0.5.0", "0.5.0.9000"), "fourth component")
})

testthat::test_that("G1 skips the tag comparison when the pull request leaves Version alone", {
  g <- .gate_env()
  # After v0.6.0 is tagged, a docs-only pull request at 0.6.0 must stay green.
  testthat::expect_length(g$gate_g1("0.6.0", c("v0.5.0", "v0.6.0"), "0.6.0"), 0L)
  # The same version with no base (a manual run) is checked and fails.
  testthat::expect_gt(length(g$gate_g1("0.6.0", c("v0.5.0", "v0.6.0"), NULL)), 0L)
  # A development version is rejected even when Version is unchanged.
  testthat::expect_gt(length(g$gate_g1("0.6.0.9000", "v0.6.0", "0.6.0.9000")), 0L)
})

testthat::test_that("restoring public surface on a tagged, unchanged version cannot pass G0 or G1", {
  g <- .gate_env()
  base <- c("pmed", "PmedResult", "extract_mediation")
  surface <- g$new_surface(.exports, "multilevel_designs.rda", base, character())
  testthat::expect_match(surface, "export pmed_sensitivity", all = FALSE)
  testthat::expect_match(surface, "data multilevel_designs.rda", all = FALSE)
  # Base and candidate both at tagged 0.5.0: no record, same version.
  testthat::expect_match(g$gate_g0(c("## Decision"), "0.5.0", "v0.5.0", surface), "no 'G0 record'")
  testthat::expect_match(g$gate_g1("0.5.0", "v0.5.0", "0.5.0", surface), "adds public surface", all = FALSE)
  # No new surface: a tagged version and an unchanged version stay green.
  none <- g$new_surface(base, character(), base, character())
  testthat::expect_length(none, 0L)
  testthat::expect_length(g$gate_g0(c("## Decision"), "0.5.0", "v0.5.0", none), 0L)
  testthat::expect_length(g$gate_g1("0.5.0", "v0.5.0", "0.5.0", none), 0L)
  # Without a base NAMESPACE the surface check is skipped, as in a manual run.
  testthat::expect_length(g$new_surface(.exports, "x.rda", NULL, NULL), 0L)
  # A new version with a record passes.
  rec <- c("## G0 record", "2026-12-20 pmed_sensitivity pmed_probability_sensitivity sensitivity_catalog",
           "sensitivity_info parallel multilevel_designs main Release site GitHub releases r-universe")
  testthat::expect_length(g$gate_g0(rec, "0.6.0", "v0.5.0", surface), 0L)
  testthat::expect_length(g$gate_g1("0.6.0", "v0.5.0", "0.5.0", surface), 0L)
})

testthat::test_that("tags are read from a git checkout that has a file starting with v", {
  g <- .gate_env()
  testthat::skip_if_not(nzchar(Sys.which("git")), "git is not on PATH")
  repo <- tempfile("tags")
  dir.create(file.path(repo, "vignettes"), recursive = TRUE)
  on.exit(unlink(repo, recursive = TRUE))
  git <- function(...) system2("git", c("-C", shQuote(repo), "-c", "user.email=a@b", "-c", "user.name=x", ...),
                               stdout = FALSE, stderr = FALSE)
  git("init", "-q")
  git("commit", "-q", "--allow-empty", "-m", "x")
  git("tag", "v0.5.0")
  git("tag", "not-a-release")
  testthat::expect_identical(g$.git_tags(repo), "v0.5.0")
  # The checkout's own directory name must not hide the tag either.
  old <- setwd(repo)
  on.exit(setwd(old), add = TRUE)
  testthat::expect_identical(g$.git_tags("."), "v0.5.0")
})

testthat::test_that("G2 flags stale wording, hard-coded older versions and a core-only claim", {
  g <- .gate_env()
  clean <- list("README.md" = "probmed 0.6.0 adds the sensitivity tools.")
  testthat::expect_length(g$gate_g2(clean, "0.6.0", .exports), 0L)
  planted <- list(
    "vignettes/cookbook.qmd" = c("ok", "the code was run against version 0.5.0.", "recipes need the development version"),
    "README.md" = "**probmed** 0.5.0 contains `pmed()` only."
  )
  out <- paste(g$gate_g2(planted, "0.6.0", .exports), collapse = "\n")
  testthat::expect_match(out, "hard-coded older version 0.5.0")
  testthat::expect_match(out, "development version")
  testthat::expect_match(out, "README.md:1 stale wording")
  testthat::expect_match(out, "calls the release core-only")
  # Core-only wording is allowed when the restored functions are not exported.
  testthat::expect_no_match(
    paste(g$gate_g2(list("a.md" = "This release is core-only."), "0.6.0", c("pmed", "PmedResult")), collapse = ""),
    "core-only"
  )
})

testthat::test_that("G2 accepts neutral and historical version wording on a patch release", {
  g <- .gate_env()
  # The five 0.6.0 strings of the dev tree, as reworded: none names the current release.
  neutral <- list(
    "README.qmd" = "**probmed** contains `pmed()`, the sensitivity tools and the `multilevel_designs` data.",
    "pkgdown/index.md" = "This release contains `pmed()`, the sensitivity tools and the `multilevel_designs` data.",
    "vignettes/cookbook.qmd" = "site is built; the code was run against the released package.",
    "vignettes/sensitivity-analysis.qmd" = "These sensitivity tools are experimental and their interfaces may change."
  )
  testthat::expect_length(g$gate_g2(neutral, "0.6.1", .exports), 0L)
  # Historical wording is allowed at any later version, with either prefix form.
  hist <- list("a.md" = c("Added in version 0.6.0.", "Introduced in version 0.6.0 and unchanged since version 0.6.0.",
                          "New in **probmed** 0.6.0."))
  testthat::expect_length(g$gate_g2(hist, "0.7.2", .exports), 0L)
  # A stale claim about the current release still fails: the old strings, as they were.
  stale <- list(
    "README.md" = "**probmed** 0.6.0 contains `pmed()`, the sensitivity tools.",
    "pkgdown/index.md" = "Version 0.6.0 contains `pmed()`.",
    "vignettes/cookbook.qmd" = "the code was run against version 0.6.0.",
    "vignettes/sensitivity-analysis.qmd" = "These tools ship in version 0.6.0."
  )
  out <- g$gate_g2(stale, "0.6.1", .exports)
  testthat::expect_length(out, 4L)
  testthat::expect_match(out, "hard-coded older version 0.6.0", all = TRUE)
  # "available in version X" describes what is current, so it is not historical wording.
  testthat::expect_match(
    paste(g$gate_g2(list("a.md" = "Available in version 0.5.0 only."), "0.6.1", .exports), collapse = " "),
    "hard-coded older version 0.5.0")
  # A genuinely stale version is still flagged next to historical wording on the same line.
  mixed <- list("a.md" = "Added in version 0.6.0; the code was run against version 0.5.0.")
  testthat::expect_match(paste(g$gate_g2(mixed, "0.6.1", .exports), collapse = " "),
                         "hard-coded older version 0.5.0")
  testthat::expect_no_match(paste(g$gate_g2(mixed, "0.6.1", .exports), collapse = " "),
                            "older version 0.6.0")
  # The version before the release is never exempt just because it sits after 'since' on
  # an unrelated clause.
  testthat::expect_match(
    paste(g$gate_g2(list("a.md" = "Since then version 0.5.0 is current."), "0.6.1", .exports), collapse = " "),
    "older version 0.5.0")
})

testthat::test_that("the tracked README, site and article sources name no release version as current", {
  g <- .gate_env()
  root <- testthat::test_path("..", "..")
  testthat::skip_if_not(file.exists(file.path(root, "NEWS.md")), "no source tree")
  files <- c("README.qmd", "README.md", "pkgdown/index.md",
             file.path("vignettes", list.files(file.path(root, "vignettes"), pattern = "[.]qmd$")))
  files <- files[file.exists(file.path(root, files))]
  lines <- stats::setNames(lapply(files, function(f) readLines(file.path(root, f), warn = FALSE)), files)
  ns <- readLines(file.path(root, "NAMESPACE"), warn = FALSE)
  exports <- sub("^export\\((.*)\\)$", "\\1", grep("^export\\(", ns, value = TRUE))
  # Any later release must pass without editing these files, so test against a far version.
  version_problems <- grep("hard-coded older version", g$gate_g2(lines, "99.0.0", exports), value = TRUE)
  testthat::expect_identical(version_problems, character())
})

testthat::test_that("G4 needs a release-versioned first NEWS section naming the restored scope", {
  g <- .gate_env()
  news <- c("# probmed 0.6.0", "", "* Adds pmed_sensitivity, pmed_probability_sensitivity,",
            "  sensitivity_catalog, sensitivity_info, the parallel method and multilevel_designs.",
            "", "# probmed 0.5.0", "* core only")
  testthat::expect_length(g$gate_g4(news, "0.6.0"), 0L)
  dev <- sub("# probmed 0.6.0", "# probmed (development version)", news, fixed = TRUE)
  testthat::expect_match(paste(g$gate_g4(dev, "0.6.0"), collapse = " "), "development version")
  testthat::expect_match(paste(g$gate_g4(news, "0.7.0"), collapse = " "), "not version 0.7.0")
  thin <- news[-(3:4)]
  testthat::expect_match(paste(g$gate_g4(thin, "0.6.0"), collapse = " "), "does not mention pmed_sensitivity")
  # Only the first section counts: scope named in an older section does not satisfy it.
  old_scope <- c("# probmed 0.6.0", "* fixes", "# probmed 0.5.0", news[3:4])
  testthat::expect_gt(length(g$gate_g4(old_scope, "0.6.0")), 0L)
  # The 0.6.0 rule is unchanged when it is the version that restored the items, whether or not
  # a base NAMESPACE was supplied: each missing item is named.
  one_gap <- sub("multilevel_designs", "the data", news, fixed = TRUE)
  testthat::expect_match(paste(g$gate_g4(one_gap, "0.6.0"), collapse = " "), "does not mention multilevel_designs")
  testthat::expect_match(paste(g$gate_g4(one_gap, "0.6.0", character()), collapse = " "),
                         "does not mention multilevel_designs")
  # New surface does not widen the 0.6.0 rule (its S7 classes were never required).
  testthat::expect_length(g$gate_g4(news, "0.6.0", c("export PmedSensitivity", "data multilevel_designs.rda")), 0L)
})

testthat::test_that("G4 asks a patch release to name only the surface it adds", {
  g <- .gate_env()
  patch <- c("# probmed 0.6.1", "", "* Fix: `method = \"mbco\"` with a factor covariate.",
             "", "# probmed 0.6.0", "* restored scope")
  # No new surface: the restored 0.6.0 items are not required again.
  testthat::expect_length(g$gate_g4(patch, "0.6.1"), 0L)
  testthat::expect_length(g$gate_g4(patch, "0.6.1", character()), 0L)
  # The header and development-version checks stay.
  testthat::expect_match(paste(g$gate_g4(patch, "0.6.2"), collapse = " "), "not version 0.6.2")
  dev <- sub("# probmed 0.6.1", "# probmed (development version)", patch, fixed = TRUE)
  testthat::expect_match(paste(g$gate_g4(dev, "0.6.1"), collapse = " "), "development version")
  # A new export or data set missing from the first section is named in the problem.
  surface <- c("export pmed_new_tool", "data new_designs.rda")
  out <- paste(g$gate_g4(patch, "0.6.1", surface), collapse = " ")
  testthat::expect_match(out, "does not mention pmed_new_tool")
  testthat::expect_match(out, "does not mention new_designs")
  # Naming them (in the first section) satisfies the rule; naming them only in an older one does not.
  named <- c(patch[1:3], "* Adds pmed_new_tool() and the new_designs data.", patch[4:6])
  testthat::expect_length(g$gate_g4(named, "0.6.1", surface), 0L)
  older <- c(patch[1:5], "* Adds pmed_new_tool() and the new_designs data.")
  testthat::expect_length(g$gate_g4(older, "0.6.1", surface), 2L)
  # A new_surface string is never matched as a substring of a longer name.
  testthat::expect_match(
    paste(g$gate_g4(c("# probmed 0.6.1", "* pmed_new_tool_two"), "0.6.1", "export pmed_new_tool"), collapse = " "),
    "does not mention pmed_new_tool")
})

testthat::test_that("run_release_gate passes a patch-version tree with no new surface and names a new export missing from NEWS", {
  g <- .gate_env()
  src <- testthat::test_path("..", "..")
  testthat::skip_if_not(file.exists(file.path(src, "NEWS.md")), "no source tree")
  tree <- tempfile("gate-tree")
  dir.create(tree)
  on.exit(unlink(tree, recursive = TRUE))
  keep <- c("DESCRIPTION", "NAMESPACE", "NEWS.md", "README.qmd", "README.md", "_pkgdown.yml",
            "pkgdown", "vignettes", "man", "data")
  for (f in keep[file.exists(file.path(src, keep))]) {
    file.copy(file.path(src, f), tree, recursive = TRUE)
  }
  dir.create(file.path(tree, "docs", "decisions"), recursive = TRUE)
  file.copy(file.path(src, "docs", "decisions", "ADR-004-release-scope-after-restore.md"),
            file.path(tree, "docs", "decisions"))
  desc <- readLines(file.path(tree, "DESCRIPTION"))
  writeLines(sub("^Version: .*", "Version: 0.6.1", desc), file.path(tree, "DESCRIPTION"))
  news <- readLines(file.path(tree, "NEWS.md"))
  # Replace the first section with fixed text, so the planted defect below does not
  # depend on what the real first NEWS section happens to name.
  heads <- grep("^# probmed", news)
  writeLines(c("# probmed 0.6.1", "", "* Patch release with no new surface.", "", news[heads[2]:length(news)]),
             file.path(tree, "NEWS.md"))
  ns <- readLines(file.path(tree, "NAMESPACE"))
  base_exports <- sub("^export\\((.*)\\)$", "\\1", grep("^export\\(", ns, value = TRUE))
  data_files <- list.files(file.path(tree, "data"))
  # Base equals candidate: nothing is new, so a patch release passes every gate it runs here.
  testthat::expect_identical(
    g$run_release_gate(tree, base_version = "0.6.0", base_exports = base_exports, base_data = data_files),
    character())
  # Dropping an export from the base makes it new surface: G1 and G4 both object.
  problems <- paste(g$run_release_gate(tree, base_version = "0.6.0",
                                       base_exports = setdiff(base_exports, "sensitivity_info"),
                                       base_data = data_files), collapse = "\n")
  testthat::expect_match(problems, "G4: first NEWS section does not mention sensitivity_info")
})

testthat::test_that("G5 flags a missing article, a Dev link and a missing restored article", {
  g <- .gate_env()
  src <- list("vignettes/start-here.qmd" = c("[a](sensitivity-analysis.html)", "[b](parallel-mediation.html#x)"),
              "_pkgdown.yml" = "        href: articles/cookbook.html")
  articles <- c("sensitivity-analysis", "parallel-mediation", "cookbook")
  testthat::expect_length(g$gate_g5(src, articles, .exports), 0L)
  testthat::expect_match(g$gate_g5(src, c("cookbook"), .exports)[1L], "missing article sensitivity-analysis")
  testthat::expect_match(
    paste(g$gate_g5(list("a.qmd" = "[x](https://data-wise.github.io/probmed/dev/articles/cookbook.html)"),
                    articles, .exports), collapse = " "), "links to the Dev site")
  # Other sites' articles and the bare Release/Dev switcher are not violations.
  ok <- list("_pkgdown.yml" = c(
    "href: https://data-wise.github.io/mediationverse/articles/roadmap.html",
    "<a href=\"https://data-wise.github.io/probmed/dev/\">Dev</a>"))
  testthat::expect_length(g$gate_g5(ok, articles, .exports), 0L)
  # A foreign host does not hide a local missing link on the same line.
  testthat::expect_match(
    paste(g$gate_g5(list("a.qmd" = "[x](gone.html) https://example.org/y.html"), articles, .exports), collapse = " "),
    "missing article gone")
  # No links at all, but the exports are present and an article file is absent.
  testthat::expect_match(
    paste(g$gate_g5(list("a.qmd" = "text"), c("cookbook"), .exports), collapse = " "),
    "restored article sensitivity-analysis is missing")
  # A core-only tree does not require the restored articles.
  testthat::expect_length(g$gate_g5(list("a.qmd" = "text"), c("cookbook"), c("pmed", "PmedResult")), 0L)
})

testthat::test_that("G10 needs the planning-metadata sentence", {
  g <- .gate_env()
  testthat::expect_length(
    g$gate_g10("Planning metadata ignored. planning metadata that no function in this release uses"), 0L)
  testthat::expect_match(g$gate_g10("Design metadata for candidate multilevel studies"), "G10")
})

testthat::test_that("the dev tree fails the release gate, as it must before the release work is done", {
  g <- .gate_env()
  root <- testthat::test_path("..", "..")
  testthat::skip_if_not(file.exists(file.path(root, "NEWS.md")), "no source tree")
  problems <- g$run_release_gate(root, base_version = NULL)
  text <- paste(problems, collapse = "\n")
  # Only meaningful while the tree is a development tree; a release tree must pass.
  version <- as.character(read.dcf(file.path(root, "DESCRIPTION"), "Version")[1L, 1L])
  if (g$.has_fourth_component(version)) {
    testthat::expect_match(text, "G1: version .* fourth component")
    testthat::expect_match(text, "G4: first NEWS section is still")
  } else {
    testthat::expect_length(problems, 0L)
  }
})
