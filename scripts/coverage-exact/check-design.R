# Checks of design.R that need no probmed, run once before the pilot: Rscript check-design.R
source("design.R")
RNGkind("L'Ecuyer-CMRG", "Inversion", "Rejection")
sets <- exact_data_sets()
cells <- exact_cells()
tasks <- exact_tasks()
stopifnot(nrow(sets) == 14L, nrow(cells) == 42L, !anyDuplicated(cells$cell_id), !anyDuplicated(sets$index), nrow(tasks) == 442L,
          sum(sets$s1) == 8L, identical(sort(sets$index[!sets$s1]), 41:46), table(tasks$kind)[["main"]] == 420L)
for (id in cells$cell_id) {
  t <- tasks[tasks$kind == "main" & tasks$cell_id == id, ]
  stopifnot(identical(sort(unlist(Map(seq, t$first, t$last))), seq_len(NIE_REPS)))
}

# The sets of S1 are reproduced, bit for bit, and so are their true values.
s1 <- nie_data_sets()
for (i in which(sets$s1)) {
  old <- s1[s1$index == sets$index[i], ]
  stopifnot(old$data_id == sets$data_id[i], old$N == sets$N[i], old$a == sets$a[i])
  for (stream in nie_streams(old$index, c(1L, 777L, 2000L))) {
    assign(".Random.seed", stream, envir = globalenv())
    want <- nie_generate(old)
    state <- .Random.seed
    assign(".Random.seed", stream, envir = globalenv())
    stopifnot(identical(exact_generate(sets[i, ]), want), identical(.Random.seed, state))
  }
  truth <- exact_truth(sets[i, ])
  for (cc in 0:1) stopifnot(all.equal(truth$nie[cc + 1], nie_row(old, cc), tolerance = 1e-13), all.equal(truth$pmed[cc + 1], pmed_row(old, cc), tolerance = 1e-13))
}
cat("the 8 sets of S1 are reproduced exactly\n")

# New sets: variable types, fitted paths and true values in one dataset of 1e6 rows.
set.seed(20261227)
for (i in which(!sets$s1)) {
  set <- sets[i, ]
  set$N <- 1e6L
  d <- exact_generate(set)
  binary <- all(d$M %in% 0:1)
  stopifnot(binary == (set$k == 4L), length(unique(d$Y)) > 1e5)
  fm <- stats::glm(M ~ X + C, if (binary) stats::binomial() else stats::gaussian(), d)
  fy <- stats::lm(Y ~ X + M + C, d)
  z <- c(a = (stats::coef(fm)[["X"]] - set$a) / sqrt(stats::vcov(fm)["X", "X"]), b = (stats::coef(fy)[["M"]] - set$b) / sqrt(stats::vcov(fy)["M", "M"]))
  truth <- exact_truth(set)
  stopifnot(all(abs(z) < 4), all(abs(truth$nie) < 1e-15), all(abs(truth$pmed - 0.5) < 1e-15), abs(stats::sigma(fy) - 1) < 0.005)
  cat(sprintf("%-14s M %-8s a = %7.4f (set %.1f)  b = %7.4f (set %.1f)\n", set$data_id, if (binary) "binary" else "Gaussian",
              stats::coef(fm)[["X"]], set$a, stats::coef(fy)[["M"]], set$b))
}

# True P_med and NIE against simulated outcome pairs, from the generating equations.
for (k in c(1L, 4L)) {
  set <- sets[sets$k == k & sets$N == 1000L & sets$a != 0 & sets$b != 0, ]
  n <- 4e6
  truth <- exact_truth(set)
  for (cc in 0:1) {
    m <- function(x) if (k == 1L) set$a * x + 0.4 * cc + stats::rnorm(n) else stats::rbinom(n, 1, stats::plogis(-0.25 + set$a * x + 0.4 * cc))
    y <- function(m) 0.3 + set$b * m + 0.4 * cc + stats::rnorm(n)
    y1 <- y(m(1))
    y0 <- y(m(0))
    stopifnot(abs(mean(y1 > y0) - truth$pmed[cc + 1]) < 4 * 0.5 / sqrt(n), abs(mean(y1 - y0) - truth$nie[cc + 1]) < 4 * stats::sd(y1 - y0) / sqrt(n))
  }
}
cat("true values agree with simulated pairs\nall checks passed\n")
