# Prepares a disposable checkout for one site flavor. The pkgdown workflow and the release
# gate (ADR-004 G9) both call this, so the gate builds the sites the way the deploy does.
#
#   Rscript scripts/prepare-site-flavor.R <release|dev> [root]
#
# release: the tracked sources already carry the release wording; nothing changes.
# dev:     switch pkgdown to development mode (writes docs/dev), apply the Dev wording
#          (scripts/apply-dev-flavor.R), and keep article breadcrumbs and the status link
#          inside the Dev site. Every edit must match, or the script stops.

.dev_breadcrumb_pattern <- "https://data-wise[.]github[.]io/probmed/([)]|#status-)"

prepare_site_flavor <- function(flavor = c("release", "dev"), root = ".",
                                flavor_script = file.path(root, "scripts", "apply-dev-flavor.R")) {
  flavor <- match.arg(flavor)
  if (flavor == "release") return(invisible("release"))

  yml <- file.path(root, "_pkgdown.yml")
  lines <- readLines(yml, warn = FALSE)
  mode <- which(lines == "  mode: auto")
  if (length(mode) != 1L) {
    stop("_pkgdown.yml: expected one '  mode: auto' line, found ", length(mode), call. = FALSE)
  }
  lines[mode] <- "  mode: devel"
  writeLines(lines, yml)

  env <- new.env()
  sys.source(flavor_script, envir = env)
  env$apply_dev_flavor(root)

  for (q in list.files(file.path(root, "vignettes"), pattern = "[.]qmd$", full.names = TRUE)) {
    text <- readLines(q, warn = FALSE)
    out <- gsub(.dev_breadcrumb_pattern, "https://data-wise.github.io/probmed/dev/\\1", text)
    if (!identical(text, out)) writeLines(out, q)
  }
  invisible("dev")
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  if (!length(args) || !args[1L] %in% c("release", "dev")) {
    stop("usage: Rscript scripts/prepare-site-flavor.R <release|dev> [root]", call. = FALSE)
  }
  done <- prepare_site_flavor(args[1L], if (length(args) > 1L) args[2L] else ".")
  message("Site flavor prepared: ", done)
}
