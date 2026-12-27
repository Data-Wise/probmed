# Markdown tables of the coverage study of the exact P_med intervals: Rscript tables.R <results folder> [short]
# Prints every cell, in the order of the design; "short" prints the P_med table of the interval article.
args <- commandArgs(trailingOnly = TRUE)
read <- function(name) utils::read.csv(file.path(args[1], paste0("coverage-exact-", name, ".csv")))
methods <- c(parametric_bootstrap = "parametric", nonparametric_bootstrap = "nonparametric", model_bootstrap = "model")
arrange <- function(s) {
  s$design <- paste0(ifelse(s$k == 1L, "Gaussian M", "binary M"), ifelse(s$a == 0, ", a = 0", ifelse(s$b == 0, ", b = 0", "")))
  s$method <- factor(methods[s$method], methods)
  s[order(s$a == 0, s$b == 0, s$k, s$N, s$method), ]
}
s <- arrange(read("summary"))
row <- function(...) cat("|", paste(..., sep = " | "), "|\n")
head_row <- function(...) {
  row(...)
  cat("|", strrep(" --- |", ...length()), "\n", sep = "")
}
p <- function(x) sprintf("%.3f", x)
with_range <- function(x, l, u) sprintf("%.3f [%.3f, %.3f]", x, l, u)

if (length(args) > 1L) {
  d <- s[s$effect == "pmed" & s$target == "rows", ]
  d$text <- ifelse(d$complete == d$datasets, p(d$coverage_complete), sprintf("%.3f (%.0f%%)", d$coverage_complete, 100 * d$complete / d$datasets))
  head_row("Design", "N", "Parametric", "Nonparametric", "Model")
  for (z in split(d, factor(paste(d$design, d$N), unique(paste(d$design, d$N))))) do.call(row, as.list(c(z$design[1], z$N[1], z$text)))
  quit(status = 0)
}
for (e in c("pmed", "nie")) {
  d <- s[s$effect == e & s$target == "rows", ]
  q <- s[s$effect == e & s$target == "population", ]
  stopifnot(identical(d$cell_id, q$cell_id), nrow(d) == 42L)
  cat("\n### ", if (e == "nie") "Natural indirect effect" else "P_med", "\n\n", sep = "")
  head_row("Design", "N", "Method", "Complete", "Coverage, complete intervals", "Coverage, all datasets", "Same, population value", "Too low", "Too high",
           "Excludes no effect", "Mean width", "Median width")
  for (i in seq_len(nrow(d))) with(d[i, ], row(
    design, N, method, sprintf("%.2f%%", 100 * complete / datasets), with_range(coverage_complete, complete_low, complete_high),
    with_range(coverage_all, all_low, all_high), paste(p(q$coverage_complete[i]), "/", p(q$coverage_all[i])),
    p(miss_below), p(miss_above), p(excludes_no_effect), sprintf("%.4f", mean_width), sprintf("%.4f", median_width)
  ))
}
cat("\n### Simulated and exact P_med intervals of the same datasets\n\n")
head_row("Design", "N", "Method", "Datasets", "Only exact / only simulated", "Simulated", "Exact", "Difference (SE)", "Width, exact / simulated", "Excludes .5, simulated",
         "Excludes .5, exact")
d <- arrange(read("paired"))
for (i in seq_len(nrow(d))) with(d[i, ], row(
  design, N, method, both, paste(only_exact, "/", only_simulated), p(simulated), p(exact), sprintf("%+.4f (%.4f)", difference, difference_se), sprintf("%.2f", median_width_ratio),
  p(simulated_excludes_half), p(exact_excludes_half)
))
