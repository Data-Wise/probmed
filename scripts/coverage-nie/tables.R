# Markdown tables of the NIE coverage study: Rscript tables.R <summary.csv> [short]
# Prints every cell, in the order of the design; "short" prints the table of the interval article.
args <- commandArgs(trailingOnly = TRUE)
s <- utils::read.csv(args[1])
designs <- c("Gaussian M, Gaussian Y", "Gaussian M, binary Y (5%)", "Gaussian M, binary Y (50%)", "binary M, Gaussian Y", "binary M, binary Y (50%)")
methods <- c(parametric_bootstrap = "parametric", nonparametric_bootstrap = "nonparametric", model_bootstrap = "model", mbco = "MBCO")
s$design <- paste0(designs[s$k], ifelse(s$a == 0, ", a = 0", ""))
s$method <- factor(methods[s$method], methods)
s <- s[order(s$a == 0, s$k, s$N, s$method), ]
p <- function(x) ifelse(is.na(x), "none", sprintf("%.3f", x))
with_range <- function(x, l, u) ifelse(is.na(x), "none", sprintf("%.3f [%.3f, %.3f]", x, l, u))
row <- function(...) cat("|", paste(..., sep = " | "), "|\n")

if (length(args) > 1L) {
  d <- s[s$effect == "nie" & s$target == "rows", ]
  d$text <- ifelse(d$complete == 0, "none (0%)", ifelse(d$complete == d$datasets, p(d$coverage_complete),
                   sprintf("%.3f (%s)", d$coverage_complete, ifelse(d$complete / d$datasets > 0.99, ">99%", sprintf("%.0f%%", 100 * d$complete / d$datasets)))))
  row("Design", "N", "Parametric", "Nonparametric", "Model", "MBCO")
  row("---", "---", "---", "---", "---", "---")
  for (z in split(d, factor(paste(d$design, d$N), unique(paste(d$design, d$N))))) {
    cell <- z$text[match(methods, z$method)]
    do.call(row, as.list(c(z$design[1], z$N[1], ifelse(is.na(cell), "", cell))))
  }
  quit(status = 0)
}
for (e in c("nie", "pmed")) {
  d <- s[s$effect == e & s$target == "rows", ]
  q <- s[s$effect == e & s$target == "population", ]
  stopifnot(identical(d$cell_id, q$cell_id))
  cat("\n### ", if (e == "nie") "Natural indirect effect" else "P_med", "\n\n", sep = "")
  row("Design", "N", "Method", "Complete", "Coverage, complete intervals", "Coverage, all datasets", "Same, population value", "Too low", "Too high", "Mean width")
  row("---", "---", "---", "---", "---", "---", "---", "---", "---", "---")
  for (i in seq_len(nrow(d))) with(d[i, ], row(
    design, N, method, sprintf("%.2f%%", 100 * complete / datasets), with_range(coverage_complete, complete_low, complete_high),
    with_range(coverage_all, all_low, all_high), paste(p(q$coverage_complete[i]), "/", p(q$coverage_all[i])),
    p(miss_below), p(miss_above), ifelse(is.na(mean_width), "none", sprintf("%.4f", mean_width))
  ))
}
