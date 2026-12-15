# Run from the repository root with Rscript --vanilla. Execute only the
# reviewed checkout. Never source the browser output or downloaded HTML.
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L)
lines <- readLines("pkgdown/index.md")
start <- which(lines == "library(probmed)")
end <- which(lines == "print(result)")
stopifnot(length(start) == 1L, length(end) == 1L, end > start)
example <- lines[start:end]
stopifnot(identical(example, readLines(args[1], warn = FALSE)))

pkgload::load_all(".", helpers = FALSE)
eval(parse(text = example))
values <- round(c(result@estimate, result@ci_lower, result@ci_upper), 3)
stopifnot(isTRUE(all.equal(unname(values), c(0.550, 0.530, 0.572))))
score <- grep("^<p><strong>", lines, value = TRUE)
scale <- grep('class="pm-scale"', lines, value = TRUE)
stopifnot(length(score) == 1L, length(scale) == 1L)
for (line in c(score, scale)) {
  stopifnot(grepl(sprintf("%.3f", values[1]), line, fixed = TRUE))
  stopifnot(grepl(sprintf("%.3f to %.3f", values[2], values[3]), line, fixed = TRUE))
}
coords <- paste0(c("--point:", "--low:", "--high:"), values * 100, "%", collapse = ";")
stopifnot(grepl(coords, scale, fixed = TRUE))
