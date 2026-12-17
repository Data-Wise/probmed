# Release gate for a pull request into main (ADR-004, gates G0, G1, G2, G4, G5, G10).
#
# Each gate_* function takes plain values and returns a character vector of problems
# (empty means the rule holds), so tests/testthat/test-release-gate.R can plant a defect
# and watch the gate fail. run_release_gate() reads the checkout and runs every gate.
#
#   Rscript scripts/release-gate.R [root] [--base-version X.Y.Z]
#       [--base-namespace FILE] [--base-data FILE]   # base branch NAMESPACE and data/ listing
#
# Tags come from `git tag` in root; the workflow checks out the full tag history. Exit
# status 1 lists every problem. The version-form rule (no fourth component) is G1 in
# tests/testthat/test-release-version.R and is repeated here so the job fails on its own.
#
# Version-specific rules, so a patch release is not held to the 0.6.0 scope:
#   G4 asks the first NEWS section to name the items the release adds. Version 0.6.0, the
#   release that restored them, must name every `.restored_items` entry. Any other version
#   must name each export and data set that the candidate has and the base branch lacks
#   (new_surface(), from --base-namespace and --base-data, which the workflow always passes).
#   Without a base NAMESPACE, a version other than 0.6.0 skips the item check; the header,
#   development-version and 0.6.0 rules do not depend on it.
#   G2 flags a hard-coded version older than the release, except in historical wording
#   ("added in version X", "introduced in", "new in", "available in", "since version X").
#   Write a statement about the current release without a version number.

.restored_items <- c("pmed_sensitivity", "pmed_probability_sensitivity",
                     "sensitivity_catalog", "sensitivity_info",
                     "parallel", "multilevel_designs")
.restored_exports <- c("pmed_sensitivity", "pmed_probability_sensitivity",
                       "sensitivity_catalog", "sensitivity_info")
.restored_articles <- c("sensitivity-analysis", "parallel-mediation")
.g0_channels <- c("main", "Release site", "GitHub releases", "r-universe")

.has_fourth_component <- function(version) {
  length(unclass(numeric_version(as.character(version)))[[1L]]) > 3L
}

# G0: a dated "G0 record" section in the ADR names the six items and every channel.
# The check proves the record exists, not that the author wrote it.
gate_g0 <- function(adr_lines, version, tags, new_surface = character()) {
  # A tag alone does not waive the record when the candidate adds public surface that the
  # base branch lacks (a PR that keeps a tagged version and still restores the API).
  if (paste0("v", version) %in% tags && !length(new_surface)) return(character())
  head <- grep("^#{1,4}\\s+G0 record", adr_lines)
  if (!length(head)) {
    return("G0: no 'G0 record' section in ADR-004 (publication evidence or an exception)")
  }
  stop_at <- grep("^#{1,4}\\s", adr_lines)
  stop_at <- stop_at[stop_at > head[1L]]
  section <- adr_lines[head[1L]:(if (length(stop_at)) stop_at[1L] - 1L else length(adr_lines))]
  text <- paste(section, collapse = "\n")
  out <- character()
  if (!grepl("20[0-9]{2}-[0-9]{2}-[0-9]{2}", text)) out <- c(out, "G0: record has no date")
  for (item in .restored_items) {
    if (!grepl(item, text, fixed = TRUE)) out <- c(out, paste0("G0: record does not name ", item))
  }
  for (ch in .g0_channels) {
    if (!grepl(ch, text, fixed = TRUE)) out <- c(out, paste0("G0: record does not name the channel ", ch))
  }
  out
}

# Public surface the candidate adds over the base branch: exports (NAMESPACE) and datasets.
# The parallel method of pmed() is not an export and is not detected here.
new_surface <- function(exports, data, base_exports, base_data) {
  if (is.null(base_exports)) return(character())
  new_exports <- setdiff(exports, base_exports)
  new_data <- setdiff(data, if (is.null(base_data)) character() else base_data)
  # paste0("x ", character(0)) is "x ", so build each part only when it is non-empty.
  c(if (length(new_exports)) paste0("export ", new_exports),
    if (length(new_data)) paste0("data ", new_data))
}

# G1: a release version (no fourth component) that differs from the highest published tag.
# The tag comparison runs only when the pull request changes Version (a release pull
# request), so pushes to main and later pull requests do not go red once the tag exists.
gate_g1 <- function(version, tags, base_version = NULL, new_surface = character()) {
  out <- character()
  if (length(new_surface) && !is.null(base_version) &&
      identical(as.character(version), as.character(base_version))) {
    out <- c(out, sprintf("G1: version %s is unchanged but the candidate adds public surface (%s)",
                          version, paste(utils::head(new_surface, 3L), collapse = ", ")))
  }
  if (.has_fourth_component(version)) {
    out <- c(out, paste0("G1: version ", version, " has a fourth component"))
  }
  if (!is.null(base_version) && identical(as.character(version), as.character(base_version))) {
    return(out)
  }
  versions <- sub("^v", "", grep("^v[0-9]+\\.[0-9]+\\.[0-9]+$", tags, value = TRUE))
  if (paste0("v", version) %in% tags) {
    out <- c(out, paste0("G1: tag v", version, " already exists"))
  }
  if (length(versions) &&
      numeric_version(as.character(version)) <= max(numeric_version(versions))) {
    out <- c(out, paste0("G1: version ", version, " is not newer than the highest tag v",
                         as.character(max(numeric_version(versions)))))
  }
  out
}

# Text before a version number that makes the statement historical (true for every later release).
.historical_prefix <- "((added|introduced|new|available|first released|first shipped) in|since) $"

.stale_patterns <- c(
  "`pmed\\(\\)` only", "development version", "does not include them",
  "need the development version", "ref = \"dev\""
)

# G2: no source makes a stale scope or availability claim, and none hard-codes a version
# older than the release version. `files` is a named list of character vectors (lines).
gate_g2 <- function(files, version, exports) {
  out <- character()
  restored <- all(.restored_exports %in% exports)
  for (f in names(files)) {
    lines <- files[[f]]
    for (p in .stale_patterns) {
      hit <- grep(p, lines, ignore.case = TRUE)
      if (length(hit)) {
        out <- c(out, sprintf("G2: %s:%d stale wording `%s`", f, hit[1L], p))
      }
    }
    m <- gregexpr("([Vv]ersion |[*][*]probmed[*][*] )[0-9]+\\.[0-9]+\\.[0-9]+", lines)
    for (i in seq_along(lines)) {
      starts <- m[[i]]
      if (starts[1L] == -1L) next
      for (k in seq_along(starts)) {
        s <- substr(lines[i], starts[k], starts[k] + attr(starts, "match.length")[k] - 1L)
        # "Added in version 0.6.0" stays true in every later release.
        if (grepl(.historical_prefix, substr(lines[i], 1L, starts[k] - 1L), ignore.case = TRUE)) next
        v <- sub(".* ", "", s)
        if (numeric_version(v) < numeric_version(as.character(version))) {
          out <- c(out, sprintf("G2: %s:%d hard-coded older version %s", f, i, v))
        }
      }
    }
    if (restored) {
      hit <- grep("(core-only|`pmed\\(\\)` only)", lines, ignore.case = TRUE)
      if (length(hit)) out <- c(out, sprintf("G2: %s:%d calls the release core-only", f, hit[1L]))
    }
  }
  unique(out)
}

# G4: NEWS.md opens with a section headed by the release version, no "(development version)"
# header above it, and that section names what the release adds: every restored item for
# 0.6.0 (exactly as before, whatever the base), and for any other version each new export
# and data set in `new_surface` (the "export x" and "data x.rda" strings from
# new_surface()). A patch release with no new surface needs no item.
gate_g4 <- function(news_lines, version, new_surface = character()) {
  heads <- grep("^# probmed", news_lines)
  if (!length(heads)) return("G4: NEWS.md has no '# probmed' section")
  first <- news_lines[heads[1L]]
  out <- character()
  if (grepl("development version", first, ignore.case = TRUE)) {
    out <- c(out, "G4: first NEWS section is still '(development version)'")
  }
  if (!grepl(paste0("^# probmed ", gsub(".", "\\.", version, fixed = TRUE), "( |$|\\()"), first)) {
    out <- c(out, sprintf("G4: first NEWS section is '%s', not version %s", first, version))
  }
  end <- if (length(heads) > 1L) heads[2L] - 1L else length(news_lines)
  text <- paste(news_lines[heads[1L]:end], collapse = "\n")
  added <- sub("[.](rda|RData|rdata)$", "", sub("^(export|data) ", "", new_surface))
  required <- if (identical(as.character(version), "0.6.0")) .restored_items else unique(added)
  for (item in required) {
    # A whole name: "pmed_new_tool" is not found inside "pmed_new_tool_two".
    if (!grepl(paste0("(?<![A-Za-z0-9_.])\\Q", item, "\\E(?![A-Za-z0-9_])"), text, perl = TRUE)) {
      out <- c(out, paste0("G4: first NEWS section does not mention ", item))
    }
  }
  out
}

# G5: every article link resolves to an existing vignette, no article link points at /dev/,
# and both restored articles exist when NAMESPACE exports the restored functions.
# `sources` maps a label to its lines; `articles` lists the article names that exist.
gate_g5 <- function(sources, articles, exports) {
  out <- character()
  for (f in names(sources)) {
    lines <- sources[[f]]
    for (i in seq_along(lines)) {
      l <- lines[i]
      # Links to other sites (the mediationverse articles) are not this package's articles.
      urls <- regmatches(l, gregexpr("https?://[^ \"')>]+", l))[[1L]]
      foreign <- urls[!grepl("^https://data-wise[.]github[.]io/probmed/", urls)]
      for (u in foreign) l <- sub(u, "", l, fixed = TRUE)
      hits <- c(regmatches(l, gregexpr("\\(([A-Za-z0-9_-]+)\\.html[)#]", l))[[1L]],
                regmatches(l, gregexpr("articles/([A-Za-z0-9_-]+)\\.html", l))[[1L]])
      for (h in hits) {
        name <- sub("^\\(", "", sub("\\.html.*$", "", sub("^.*articles/", "", h)))
        if (!name %in% articles) {
          out <- c(out, sprintf("G5: %s:%d links to missing article %s", f, i, name))
        }
      }
      # The Release/Dev switcher links to the bare Dev root and is allowed.
      if (grepl("probmed/dev/[^\"') ]", l)) {
        out <- c(out, sprintf("G5: %s:%d links to the Dev site", f, i))
      }
    }
  }
  if (all(.restored_exports %in% exports)) {
    for (a in setdiff(.restored_articles, articles)) {
      out <- c(out, paste0("G5: restored article ", a, " is missing"))
    }
  }
  unique(out)
}

# G10: the multilevel_designs help page carries the planning-metadata status sentence.
gate_g10 <- function(rd_lines) {
  text <- paste(rd_lines, collapse = " ")
  if (!grepl("planning metadata", text, ignore.case = TRUE) ||
      !grepl("no function", text, fixed = TRUE)) {
    return("G10: man/multilevel_designs.Rd lacks the 'planning metadata ... no function' status sentence")
  }
  character()
}

.git_tags <- function(root) {
  # List every tag and filter in R: an unquoted `v*` is expanded by the shell against the
  # working directory (a `vignettes` directory matches it) and finds no tags.
  # A root that is not a git checkout (a copied tree) has no tags; git's status 128 is not a warning here.
  out <- tryCatch(suppressWarnings(system2("git", c("-C", shQuote(root), "tag", "--list"),
                                           stdout = TRUE, stderr = FALSE)),
                  error = function(e) character())
  grep("^v[0-9]", out, value = TRUE)
}

run_release_gate <- function(root = ".", base_version = NULL, base_exports = NULL, base_data = NULL) {
  rd <- function(...) readLines(file.path(root, ...), warn = FALSE)
  version <- as.character(read.dcf(file.path(root, "DESCRIPTION"), "Version")[1L, 1L])
  tags <- .git_tags(root)
  ns <- rd("NAMESPACE")
  exports <- sub("^export\\((.*)\\)$", "\\1", grep("^export\\(", ns, value = TRUE))
  vignettes <- list.files(file.path(root, "vignettes"), pattern = "[.]qmd$", full.names = TRUE)
  names(vignettes) <- file.path("vignettes", basename(vignettes))
  vlines <- lapply(vignettes, readLines, warn = FALSE)
  top <- c("README.qmd", "README.md", "pkgdown/index.md", "_pkgdown.yml")
  top <- top[file.exists(file.path(root, top))]
  tlines <- stats::setNames(lapply(top, function(f) rd(f)), top)
  articles <- sub("[.]qmd$", "", basename(vignettes))
  data_files <- list.files(file.path(root, "data"))
  surface <- new_surface(exports, data_files, base_exports, base_data)
  c(
    gate_g0(rd("docs", "decisions", "ADR-004-release-scope-after-restore.md"), version, tags, surface),
    gate_g1(version, tags, base_version, surface),
    gate_g2(c(tlines[names(tlines) != "_pkgdown.yml"], vlines), version, exports),
    gate_g4(rd("NEWS.md"), version, surface),
    gate_g5(c(vlines, tlines["_pkgdown.yml"]), articles, exports),
    gate_g10(rd("man", "multilevel_designs.Rd"))
  )
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  take <- function(flag) {
    i <- match(flag, args)
    if (is.na(i)) return(NULL)
    value <- args[i + 1L]
    args <<- args[-c(i, i + 1L)]
    value
  }
  base <- take("--base-version")
  base_ns <- take("--base-namespace")
  base_data <- take("--base-data")
  base_exports <- if (!is.null(base_ns)) {
    sub("^export\\((.*)\\)$", "\\1", grep("^export\\(", readLines(base_ns, warn = FALSE), value = TRUE))
  }
  base_data_names <- if (!is.null(base_data)) readLines(base_data, warn = FALSE)
  problems <- run_release_gate(if (length(args)) args[[1L]] else ".", base, base_exports, base_data_names)
  if (length(problems)) {
    message(paste(c("Release gate failed:", paste0("  ", problems)), collapse = "\n"))
    quit(status = 1L)
  }
  message("Release gate passed.")
}
