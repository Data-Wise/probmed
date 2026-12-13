# Execute the displayed examples from a single installed article, even when
# rendering disables evaluation. Run each article in a fresh R process.
args <- commandArgs(TRUE)
stopifnot(length(args) == 2L)
.libPaths(c(normalizePath(args[1], mustWork = TRUE), .libPaths()))
root <- normalizePath(file.path(args[1], "probmed"), mustWork = TRUE)
stopifnot(normalizePath(find.package("probmed")) == root)
article <- args[2]
expected <- c("confidence-intervals" = 1L, cookbook = 6L, introduction = 9L,
              "technical-note-estimand" = 0L)
lines <- readLines(file.path(root, "doc", paste0(article, ".Rmd")))
starts <- grep("^```[{]r", lines)
stopifnot(all(lines[starts] == "```{r}"))
options(warn = 2)
env <- new.env()
grDevices::pdf(NULL)
count <- 0L
for (start in starts) {
  end <- which(seq_along(lines) > start & lines == "```")[1L]
  stopifnot(!is.na(end), end > start + 1L)
  code <- lines[seq.int(start + 1L, end - 1L)]
  if ("#| include: false" %in% code) {
    stopifnot(identical(code[!startsWith(code, "#|")],
                        'knitr::opts_chunk$set(collapse = TRUE, comment = "#>", eval = FALSE)'))
    next
  }
  count <- count + 1L
  expressions <- parse(text = code)
  stopifnot(length(expressions) > 0L)
  for (expr in expressions) {
    out <- withVisible(eval(expr, env))
    if (out$visible) invisible(capture.output(print(out$value)))
  }
}
if (article == "confidence-intervals") {
  stopifnot(is.finite(env$result@ci_lower), is.finite(env$result@ci_upper),
            env$result@ci_lower < env$result@ci_upper)
}
invisible(grDevices::dev.off())
stopifnot(count == expected[[article]])
cat("PASS", article, count, "example chunks\n")
