x <- readLines("vignettes/cookbook.qmd")
# Identify dropped sections by their contents, independent of heading text.
h2 <- grep("^## ", x)
ends <- c(h2[-1L], length(x) + 1L)
keep <- rep(TRUE, length(x))
for (i in seq_along(h2)) {
  section <- h2[i]:(ends[i] - 1L)
  if (any(grepl("parallel-mediation[.]html|ward_residual[(]|pmed_(probability_)?sensitivity[(]|sensitivity_catalog[(]", x[section]))) {
    keep[section] <- FALSE
  }
}
stopifnot(all(c("## Missing values", "## Reproducibility") %in% x[keep]))

# Replace complete spans, retaining the next heading or code chunk.
replace_span <- function(x, start, end, lines = character()) {
  a <- grep(start, x)
  if (!length(a)) {
    if (file.exists(".cran-core")) return(x)
    stop("Missing documentation anchor: ", start)
  }
  stopifnot(length(a) == 1L)
  b <- grep(end, x)
  b <- b[b > a][1L]
  stopifnot(!is.na(b))
  c(x[seq_len(a - 1L)], lines, x[b:length(x)])
}
x <- replace_span(x[keep], "^Short recipes", "^```[{]r", c(
  "The examples use treatment `X`, mediator `M`, outcome `Y` and covariate `C`.", ""
))
x <- replace_span(x, "^A rare outcome", "^## From", c(
  "Check `bootstrap_incomplete` if the interval is missing.", ""
))
x <- replace_span(x, "^Columns that neither", "^## Reproducibility", c(
  "Unused columns may contain missing values.", ""
))
x <- replace_span(x, "^Pass .seed. to every", "^:::", c(
  "Set `seed` for simulation and bootstrap calls. MBCO is deterministic.", ""
))
if (!any(startsWith(x, "d_bin <-"))) {
  i <- grep("^pmed[(]Y_bin", x)
  stopifnot(length(i) == 1L)
  x <- append(x, c("set.seed(2)", "d_bin <- transform(d, Y_bin = rbinom(n, 1, plogis(0.4 * M + 0.2 * X + 0.2 * C)))"), i - 1L)
}
x <- replace_span(x, "^See .*confidence-intervals", "^## Read")
writeLines(x, "vignettes/cookbook.qmd")

f <- "vignettes/introduction.qmd"
x <- readLines(f)
x <- replace_span(x, "^## Overview", "^## Basic Example", c(
  "Hold treatment fixed and compare outcomes under the treated and control mediator",
  "values. The [estimand](technical-note-estimand.html) gives half credit for ties.",
  "A score of 0.5 is neutral.", ""
))
chunk <- "^```[{]r"
x <- x[!grepl("^(We can print|And visualize|We simply specify)", x)]
x <- replace_span(x, "^To estimate", chunk, c("Fit both models with the same covariate `C`.", ""))
x <- replace_span(x, "^The output shows", chunk, c(
  "Compare the interval for $P_{med}$ with 0.5 and the interval for the product",
  "of coefficients $a b$ with zero.", ""
))
x <- replace_span(x, "^`method = .model_bootstrap", chunk, c(
  "The model bootstrap simulates and refits both equations. Nominal coverage is not guaranteed.",
  "With rare outcomes, check the diagnostics for failed fits and missing bounds.", ""
))
x <- replace_span(x, "^At the exact null", chunk, c(
  "For Gaussian models, MBCO gives deterministic likelihood-ratio intervals",
  "for the score and the indirect effect. Check `result_mbco@diagnostics` for",
  "truncated bounds or numerical failures. The scan can miss narrow disconnected sets.", ""
))
x <- replace_span(x, "^MBCO returns", "^## Advanced")
x <- replace_span(x, "^`probmed` is particularly", "^### 1")
stopifnot(any(startsWith(x, "For binary outcomes, a tie means")))
writeLines(x, f)

f <- "vignettes/technical-note-estimand.qmd"
x <- readLines(f)
x <- replace_span(x, "^Treatment is held", "^## Consequences", c(
  "Treatment stays fixed at $x$. The implementation assumes independent mediator",
  "draws and independent outcome errors across the two scenarios.", ""
))
x <- replace_span(x, "^- [*][*]Mediation only", "^## Gaussian", c(
  "- The direct effect cancels because treatment stays fixed.",
  "- A score of 0.5 is neutral. Higher scores favor the treated mediator distribution.",
  "- The score lies between 0 and 1 for continuous and binary outcomes.", ""
))
x <- replace_span(x, "^which is about", "^## Identification", c(
  "which gives about 0.563 for $a = b = 0.5$ and both residual standard deviations equal to 1.", ""
))
x <- replace_span(x, "^Identification of the", "^::: ", c(
  "A causal interpretation requires sequential ignorability, including no unmeasured",
  "mediator-outcome confounding. Observed data alone cannot verify these assumptions.", ""
))
x <- sub("^.*technical-note-validation[.]html.*$", "[Choose a confidence interval](confidence-intervals.html).", x)
writeLines(x, f)

for (f in c("R/methods-pmed.R", "R/compute-mbco.R")) {
  x <- readLines(f)
  if (f == "R/methods-pmed.R") {
    y <- replace_span(x, "^#' Calibration is limited", "^#'$", c(
      "#' For the model bootstrap, nominal coverage is not guaranteed.",
      "#' Rare outcomes and small samples can lead to failed fits and missing bounds."
    ))
    y <- replace_span(y, "^#' \\*\\*Composite null", "^#' @examples", c(
      "#' At the double null (`a = b = 0`), the likelihood-ratio interval can be",
      "#' conservative. `@diagnostics$pmed$branch_lr` reports the statistics for",
      "#' `a = 0` and `b = 0`. `near_double_null` flags cases where both fall",
      "#' below the cutoff. A weak path can also yield a conservative interval",
      "#' when the flag is false.", "#'"
    ))
  } else {
    y <- sub("the interval is conservative when", "the interval can be conservative when",
             x, fixed = TRUE)
    y <- replace_span(y, "^#' conservative [(]coverage about", "^#'$", "#' conservative.")
    y <- replace_span(y, "^#' `NA` when the constrained profile fails[.] Used", "^#' @keywords",
                    "#' `NA` when the constrained profile fails.")
  }
  stopifnot(identical(parse(text = x, keep.source = FALSE), parse(text = y, keep.source = FALSE)))
  writeLines(y, f)
}

f <- "R/methods-print.R"
x <- readLines(f)
x <- sub("the MBCO interval is conservative here (coverage near 1 - alpha^2).",
         "the MBCO interval can be conservative here.", x, fixed = TRUE)
stopifnot(any(grepl("the MBCO interval can be conservative here.", x, fixed = TRUE)))
writeLines(x, f)

# Keep one package help topic. Retain the imports and the registration hook.
f <- "R/aaa-imports.R"
x <- readLines(f)
x <- replace_span(x, "^#' @keywords internal", "^[.]onLoad", c("NULL", ""))
writeLines(x, f)

f <- "R/probmed-package.R"
x <- readLines(f)
x <- replace_span(x, "^#' @description", "^#' @section Key Features")
x <- replace_span(x, 'vignette[(]"lavaan-integration"', "^#' [}]", c(
  "#'   \\item \\href{https://data-wise.github.io/probmed/articles/lavaan-integration.html}{Using lavaan}",
  "#'   \\item \\href{https://data-wise.github.io/probmed/articles/mediation-integration.html}{Using mediation}"
))
writeLines(x, f)

# Only the four installed articles must build without the Quarto executable.
for (stem in c("confidence-intervals", "cookbook", "introduction", "technical-note-estimand")) {
  src <- file.path("vignettes", paste0(stem, ".qmd"))
  x <- readLines(src)
  end <- which(x == "---")[2L]
  stopifnot(x[1L] == "---", !is.na(end))
  header <- x[seq_len(end)]
  header <- sub("^format: html$", "output: rmarkdown::html_vignette", header)
  header <- sub("quarto::html", "knitr::rmarkdown", header, fixed = TRUE)
  stopifnot(sum(header == "output: rmarkdown::html_vignette") == 1L,
            sum(grepl("VignetteEngine{knitr::rmarkdown}", header, fixed = TRUE)) == 1L)
  # Keep the installed index and rendered title identical.
  title <- grep('^title: "[^"]+"$', header, value = TRUE)
  entry <- grep("VignetteIndexEntry{", header, fixed = TRUE)
  stopifnot(length(title) == 1L, length(entry) == 1L)
  header[entry] <- paste0("  %\\VignetteIndexEntry{", substr(title, 9L, nchar(title) - 1L), "}")
  opts <- grep("^#[|]", x, value = TRUE)
  stopifnot(all(grepl("^#[|] (label|include|eval):", opts)))
  writeLines(c(header, x[-seq_len(end)]), file.path("vignettes", paste0(stem, ".Rmd")))
  stopifnot(file.remove(src))
}

# The spelling checker reads DOI tags and LaTeX commands as words.
words <- readLines("inst/WORDLIST")
docs <- c("DESCRIPTION", "NEWS.md", "README.md", list.files(c("R", "vignettes"), full.names = TRUE))
tokens <- unlist(strsplit(unlist(lapply(docs, readLines)), "[^[:alnum:]']+"))
# A compact fraction such as \tfrac12 is one alphanumeric token.
writeLines(union(words[words %in% tokens], c("doi", "tfrac")), "inst/WORDLIST")
