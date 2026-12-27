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

# Home page (README.qmd) structure: criteria 1 and 3.
.h2_lines <- function(lines) {
  in_fence <- cumsum(grepl("^```", lines)) %% 2L == 1L
  which(grepl("^## ", lines) & !in_fence)
}

.readme_problems <- function(lines, max_h2 = 8L, which_by = 60L, limits_by = 120L) {
  problems <- character()
  h2 <- .h2_lines(lines)
  if (length(h2) > max_h2) {
    problems <- c(problems, sprintf("%d H2 sections (limit %d)", length(h2), max_h2))
  }
  line_of <- function(pattern) {
    hit <- h2[grepl(pattern, lines[h2])]
    if (length(hit)) hit[1] else NA_integer_
  }
  w <- line_of("Which function")
  if (is.na(w) || w > which_by) {
    problems <- c(problems, sprintf("'Which function do I need?' is not within the first %d lines", which_by))
  }
  s <- line_of("Status and known limitations")
  if (is.na(s) || s > limits_by) {
    problems <- c(problems, sprintf("'Status and known limitations' is not within the first %d lines", limits_by))
  }
  if (!any(grepl("articles/start-here", head(lines, 60L)))) {
    problems <- c(problems, "the home page does not link start-here within its first 60 lines")
  }
  problems
}

# Article pages: criterion 4. `lines` are the lines of one vignette .qmd.
.article_problems <- function(lines) {
  end <- which(lines == "---")[2]
  front <- if (is.na(end)) character() else lines[2:(end - 1)]
  body <- if (is.na(end)) lines else lines[(end + 1):length(lines)]
  in_fence <- cumsum(grepl("^```", body)) %% 2L == 1L
  prose <- body[!in_fence]
  problems <- character()
  if (!any(grepl("^description: *\"?[^ \"]", front))) problems <- c(problems, "no description: in the front matter")
  if (!any(grepl("^\\*\\*Use this when:\\*\\*", prose))) problems <- c(problems, "no 'Use this when' lead")
  if (!any(grepl("^\\[Home\\]\\(https://data-wise\\.github\\.io/probmed/\\) › ", prose))) problems <- c(problems, "no breadcrumb line")
  n_next <- sum(grepl("^::: *\\{\\.next-action\\}", prose))
  if (n_next != 1L) problems <- c(problems, sprintf("%d next-action blocks (need 1)", n_next))
  problems
}

# Theme: criterion 5.
.theme_problems <- function(cfg, bak_exists = FALSE, min_font_rem = 1) {
  problems <- character()
  if (!is.null(cfg$template$bootswatch)) {
    problems <- c(problems, sprintf("Bootswatch theme '%s' is set", cfg$template$bootswatch))
  }
  size <- cfg$template$bslib$`font-size-base`
  rem <- suppressWarnings(as.numeric(sub("rem$", "", size)))
  if (is.null(size) || is.na(rem) || rem < min_font_rem) {
    problems <- c(problems, sprintf("font-size-base is below %srem", min_font_rem))
  }
  if (bak_exists) problems <- c(problems, "pkgdown/extra.css.bak is still present")
  problems
}

# Contrast (WCAG 2.x relative luminance) for criterion 11.
.luminance <- function(hex) {
  rgb <- grDevices::col2rgb(hex)[, 1] / 255
  lin <- ifelse(rgb <= 0.03928, rgb / 12.92, ((rgb + 0.055) / 1.055)^2.4)
  sum(c(0.2126, 0.7152, 0.0722) * lin)
}

.contrast <- function(fg, bg) {
  l <- sort(c(.luminance(fg), .luminance(bg)), decreasing = TRUE)
  (l[1] + 0.05) / (l[2] + 0.05)
}

# The navbar version label colour declared in pkgdown/extra.scss, as a hex string (NA if absent).
.version_label_color <- function(scss_lines) {
  text <- paste(scss_lines, collapse = " ")
  m <- regmatches(text, regexpr("nav-text[^{]*\\{[^}]*(^|[^-])color: *#[0-9A-Fa-f]{6}", text))
  if (length(m) == 0L) return(NA_character_)
  regmatches(m, regexpr("#[0-9A-Fa-f]{6}$", m))
}

# Fallback faces: the web fonts must have metric-matched fallbacks in the font stacks (layout shift).
.font_fallback_problems <- function(scss_lines) {
  text <- paste(scss_lines, collapse = " ")
  problems <- character()
  for (f in c("Inter", "Montserrat", "Fira Code")) {
    face <- sprintf("@font-face\\s*\\{[^}]*font-family: *\"%s Fallback\"[^}]*size-adjust", f)
    if (!grepl(face, text)) problems <- c(problems, sprintf("no size-adjusted fallback face for %s", f))
    if (!grepl(sprintf("\"%s Fallback\"", f), sub(".*:root", "", text)) &&
        !grepl(sprintf("%s, *\"%s Fallback\"", f, f), text)) {
      problems <- c(problems, sprintf("%s Fallback is not used in a font stack", f))
    }
  }
  problems
}

# Match the commands and actions so renaming a workflow step is harmless.
.pages_deploy_steps <- function(steps) {
  which(vapply(steps, function(step) {
    isTRUE(grepl("^JamesIves/github-pages-deploy-action@", step$uses, ignore.case = TRUE))
  }, logical(1)))
}

.workflow_meta_problems <- function(steps) {
  runs <- vapply(steps, function(step) if (is.null(step$run)) "" else step$run, character(1))
  build <- grep("^[[:space:]]*pkgdown::build_site_github_pages[(]", runs)
  meta <- grep("^[[:space:]]*Rscript[[:space:]]+scripts/add-article-meta[.]R([[:space:]]|$)", runs)
  deploy <- .pages_deploy_steps(steps)
  if (!length(meta)) return("the workflow never runs scripts/add-article-meta.R")
  if (length(build) != 1L || length(meta) != 1L || !length(deploy) ||
        build >= meta || any(deploy <= meta)) {
    return("add-article-meta.R must run after the build and before every Pages deployment")
  }
  character()
}

# ADR-004 work item 2: the release deploy writes the site root. It must delete pages the new
# build no longer produces (clean: true) without deleting the separately deployed dev/ tree
# (clean-exclude: /dev/, which the action turns into an rsync exclude), and a later step
# must confirm that gh-pages still holds both the root page and dev/.
.release_deploy_problems <- function(steps) {
  deploy <- .pages_deploy_steps(steps)
  release <- deploy[vapply(deploy, function(i) identical(steps[[i]]$with$folder, "docs"), logical(1))]
  if (length(release) != 1L) return("expected exactly one release deploy step (folder: docs)")
  with <- steps[[release]]$with
  out <- character()
  if (!isTRUE(as.logical(with$clean))) {
    out <- c(out, "the release deploy must set clean: true so stale pages are removed")
  }
  exclude <- trimws(strsplit(if (is.null(with[["clean-exclude"]])) "" else with[["clean-exclude"]], "\n")[[1L]])
  if (!"/dev/" %in% exclude) {
    out <- c(out, "the release deploy must exclude /dev/ from the clean (clean-exclude: /dev/)")
  }
  if (!is.null(with[["target-folder"]])) {
    out <- c(out, "the release deploy must write the site root, not a target-folder")
  }
  earlier <- steps[seq_along(steps) < release]
  complete <- vapply(earlier, function(step) {
    run <- if (is.null(step$run)) "" else step$run
    grepl("docs/index.html", run, fixed = TRUE) && grepl("docs/reference", run, fixed = TRUE) &&
      grepl("docs/articles", run, fixed = TRUE)
  }, logical(1))
  if (!any(complete)) {
    out <- c(out, "no step before the release deploy checks docs/index.html, docs/reference and docs/articles")
  }
  later <- steps[seq_along(steps) > release]
  checks <- vapply(later, function(step) {
    run <- if (is.null(step$run)) "" else step$run
    grepl("dev/index.html", run, fixed = TRUE) && grepl("index.html", run, fixed = TRUE)
  }, logical(1))
  fetched <- vapply(later, function(step) {
    isTRUE(grepl("^actions/checkout@", step$uses)) && identical(step$with$ref, "gh-pages")
  }, logical(1))
  if (!any(checks) || !any(fetched)) {
    out <- c(out, "no step after the deploy checks out gh-pages and asserts that dev/index.html is still there")
  }
  out
}

# Claims: an unqualified package-wide "stable" lifecycle badge overstates what is verified.
# The core-only package has no experimental estimators, so no experimental badge is required.
.lifecycle_problems <- function(lines) {
  stable <- grepl("lifecycle-stable|Lifecycle: stable", lines)
  problems <- character()
  if (any(stable)) problems <- c(problems, "an unqualified lifecycle 'stable' badge is present")
  problems
}

# The website and repository README have different entry points.
.home_problems <- function(lines) {
  problems <- character()
  require_text <- function(section, tokens) {
    text <- paste(section, collapse = "\n")
    for (token in tokens) {
      if (!grepl(token, text, fixed = TRUE)) {
        problems <<- c(problems, paste("Missing homepage text", token))
      }
    }
  }
  require_text(lines, c(
    "#status-and-known-limitations", "a tie ½", "0.5 neutral",
    "GitHub-only · not on CRAN",
    "articles/technical-note-estimand.html", "articles/start-here.html",
    "articles/cookbook.html", "articles/confidence-intervals.html",
    sprintf('id="%s"', c("features", "learn-more", "what-is-p_med"))
  ))
  require_text(grep("install_github", lines, value = TRUE), 'install_github("Data-Wise/probmed")')
  fences <- which(startsWith(lines, "```"))
  if (length(fences) != 4L) {
    problems <- c(problems, "Expected separate install and example blocks")
  } else {
    require_text(lines[fences[1]:fences[2]], c("library(probmed)", "set.seed(123)", "pmed(", "print(result)"))
  }
  values <- c("0.550", "0.534 to 0.568")
  require_text(lines[startsWith(lines, "<p><strong>")], values)
  require_text(grep('class="pm-scale"', lines, value = TRUE), c(values, "--point:55%;--low:53.4%;--high:56.8%"))
  blanket <- paste0(
    "lifecycle-stable|probmed is stable|(always|guaranteed|fully) (stable|validated)|",
    "all (methods|estimands) (are )?stable"
  )
  if (any(grepl(blanket, lines, ignore.case = TRUE))) {
    problems <- c(problems, "blanket stability claim")
  }
  problems
}
