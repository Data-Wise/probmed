# Pure guard functions for the pkgdown site sources. Each returns a character vector of
# problems (empty means the rule holds). Sourced by tests/testthat/test-docs-site.R.
# Rules: tasks/SPEC-site-redesign.md, success criteria 2 and 3.

.separator <- function(text) grepl("(*UTF8)^[\\x{2500}\\x{2014}-]+$", enc2utf8(text), perl = TRUE)

.has_emoji <- function(text) {
  grepl("(*UTF8)[\\x{1F300}-\\x{1FAFF}\\x{2600}-\\x{27BF}]", enc2utf8(text), perl = TRUE)
}

.nav_structure <- function(cfg) {
  unlist(c(cfg$navbar$structure$left, cfg$navbar$structure$right))
}

.menus <- function(cfg) {
  comps <- cfg$navbar$components
  Filter(Negate(is.null), lapply(comps, function(x) x$menu))
}

# Entries of one menu, split into groups at separator lines; only entries with an href count.
.menu_groups <- function(menu) {
  groups <- list()
  current <- list()
  for (entry in menu) {
    if (.separator(entry$text)) {
      groups[[length(groups) + 1L]] <- current
      current <- list()
    } else if (!is.null(entry$href)) {
      current[[length(current) + 1L]] <- entry
    }
  }
  c(groups, list(current))
}

.menu_problems <- function(cfg, max_items = 8L, max_links = 7L) {
  problems <- character()
  n_top <- length(.nav_structure(cfg))
  if (n_top > max_items) {
    problems <- c(problems, sprintf("%d top-level navbar items (limit %d)", n_top, max_items))
  }
  for (name in names(.menus(cfg))) {
    menu <- .menus(cfg)[[name]]
    for (group in .menu_groups(menu)) {
      if (length(group) > max_links) {
        problems <- c(problems, sprintf(
          "menu '%s' has a group of %d links (limit %d)", name, length(group), max_links
        ))
      }
    }
    for (entry in menu) {
      if (.has_emoji(entry$text)) {
        problems <- c(problems, sprintf("emoji in menu '%s' label: %s", name, entry$text))
      }
    }
  }
  problems
}

.menu_hrefs <- function(cfg) {
  unlist(lapply(.menus(cfg), function(menu) unlist(lapply(menu, function(e) e$href))))
}

.article_menu_problems <- function(cfg, articles) {
  hrefs <- .menu_hrefs(cfg)
  vapply(articles, function(a) {
    n <- sum(hrefs == paste0("articles/", a, ".html"))
    if (n == 1L) NA_character_ else sprintf("article '%s' appears in %d menu entries (need 1)", a, n)
  }, character(1)) |>
    (\(x) unname(x[!is.na(x)]))()
}

.start_menu_problems <- function(cfg) {
  start <- cfg$navbar$components$start$menu
  if (is.null(start)) {
    return("no Start menu in navbar components")
  }
  first <- start[[1]]$href
  if (!identical(first, "articles/start-here.html")) {
    return("the first Start menu entry is not articles/start-here.html")
  }
  character()
}

# pkgdown refuses to build when a vignette is missing from the `articles:` index.
.article_index_problems <- function(cfg, articles) {
  listed <- unlist(lapply(cfg$articles, function(group) group$contents))
  missing <- setdiff(articles, listed)
  if (length(missing) == 0L) character() else paste0("vignette missing from the articles index: ", missing)
}
