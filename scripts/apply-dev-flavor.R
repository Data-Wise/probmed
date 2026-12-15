# Rewrites the release wording of the site sources to the Dev site wording.
#
# The tracked sources on dev and main are identical and carry the release wording. The
# Dev site build runs this in its disposable CI checkout (like the mode and link edits in
# .github/workflows/pkgdown.yaml), so the Dev site installs from the dev branch and links
# to the dev build runs, while the tracked files, and so `dev` to `main` syncs, never differ.
#
# Every rule must match exactly the expected number of times; a source that drifted from
# a rule stops the build instead of publishing the wrong wording.
#
#   Rscript scripts/apply-dev-flavor.R [root]

.dev_flavor_rules <- function(root = ".") {
  install_old <- 'devtools::install_github("Data-Wise/probmed")'
  install_new <- 'devtools::install_github("Data-Wise/probmed", ref = "dev")'
  rules <- list(
    "_pkgdown.yml" = list(
      list('?query=branch%3Amain"><span>Release build</span>',
           '?query=branch%3Adev"><span>Dev build</span>', 1L)
    ),
    "pkgdown/extra.js" = list(
      list("runs?branch=main&per_page=1", "runs?branch=dev&per_page=1", 1L),
      list("run?.head_branch !== 'main'", "run?.head_branch !== 'dev'", 1L)
    ),
    "pkgdown/index.md" = list(
      list(paste0("Install it with\n`", install_old, "`."),
           paste0("Install the Dev version with\n`", install_new, "`."), 1L),
      list("## Install from GitHub {#installation}", "## Install the Dev version {#installation}", 1L),
      list(paste0(install_old, "\n```"), paste0(install_new, "\n```"), 1L),
      list("Version 0.5.0 contains `pmed()` only.", "The development version contains `pmed()`, the sensitivity tools, parallel mediation and the `multilevel_designs` data.", 1L)
    ),
    "vignettes/introduction.qmd" = list(
      list("Install the package from GitHub.",
           "For the functions documented here, install the development branch from GitHub.", 1L),
      list(install_old, install_new, 1L)
    )
  )
  # Every article starts with a Home breadcrumb; on the Dev site it must stay on the Dev site.
  home_old <- "[Home](https://data-wise.github.io/probmed/)"
  home_new <- "[Home](https://data-wise.github.io/probmed/dev/)"
  for (f in list.files(file.path(root, "vignettes"), pattern = "[.]qmd$")) {
    key <- file.path("vignettes", f)
    rules[[key]] <- c(rules[[key]], list(list(home_old, home_new, 1L)))
  }
  rules
}

apply_dev_flavor <- function(root = ".") {
  rules <- .dev_flavor_rules(root)
  out <- list()
  for (file in names(rules)) {
    path <- file.path(root, file)
    if (!file.exists(path)) stop("missing site file: ", file, call. = FALSE)
    text <- rawToChar(readBin(path, "raw", file.size(path)))
    Encoding(text) <- "UTF-8"
    for (rule in rules[[file]]) {
      hits <- gregexpr(rule[[1L]], text, fixed = TRUE)[[1L]]
      n <- if (hits[1L] == -1L) 0L else length(hits)
      if (n != rule[[3L]]) {
        stop(sprintf("%s: expected %d match(es) of `%s`, found %d",
                     file, rule[[3L]], substr(rule[[1L]], 1L, 60L), n), call. = FALSE)
      }
      text <- sub(rule[[1L]], rule[[2L]], text, fixed = TRUE)
    }
    out[[path]] <- text
  }
  # Write only after every rule matched, so a failure leaves the sources untouched.
  for (path in names(out)) writeBin(charToRaw(out[[path]]), path)
  invisible(names(rules))
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  files <- apply_dev_flavor(if (length(args)) args[[1L]] else ".")
  message("Dev flavor applied to: ", paste(files, collapse = ", "))
}
