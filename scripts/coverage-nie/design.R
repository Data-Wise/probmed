# Coverage study of the natural indirect effect (NIE) intervals: designs, true values and streams (plan task S1).
#
# Run once on Hopper for release 0.8.0; never part of the tests or of CI. The data come from the October 2026
# calibration study (T22), whose two files are in october/, unchanged from commit 2bb82f48. Nothing here calls probmed.

Sys.setenv(CALIB_BASE_SEED = "20261015") # October's rerun (T22) used this seed, not the file's default
source("october/calib_design.R")
stopifnot(identical(CALIB_BASE_SEED, 20261015L))
FIXTURES <- load_calib_fixtures("october/calib_fixtures.dcf")

NIE_REPS <- 2000L
NIE_N_BOOT <- 1000L
NIE_N_SIM <- 10000L
NIE_LEVEL <- 0.95
NIE_CHUNKS <- 10L # tasks per cell, 200 datasets each
BOOT_METHODS <- c("parametric_bootstrap", "nonparametric_bootstrap", "model_bootstrap")

# --- Cells: 19 sets of data, 60 cells -------------------------------------------------------------
# `index` numbers the stream block. October's cells keep their numbers (22 to 36); the new sets with a = 0 get 37 to 40.
nie_data_sets <- function() {
  old <- calib_cells()
  old$index <- seq_len(nrow(old))
  old <- old[old$family == "boot", c("cell_id", "k", "N", "index")]
  names(old)[1] <- "data_id"
  old$a <- 0.5
  null <- expand.grid(k = 3:4, N = c(250L, 1000L))
  null <- data.frame(data_id = sprintf("null-%d-N%d", null$k, null$N), k = null$k, N = null$N, index = 36L + seq_len(4), a = 0)
  rbind(old, null)
}
nie_cells <- function() {
  sets <- nie_data_sets()
  out <- do.call(rbind, lapply(seq_len(nrow(sets)), function(i) {
    methods <- c(BOOT_METHODS, if (sets$k[i] == 1L) "mbco")
    data.frame(sets[rep(i, length(methods)), ], method = methods, row.names = NULL)
  }))
  data.frame(cell_id = paste0(out$data_id, "-", out$method), out)
}

# --- Data -----------------------------------------------------------------------------------------
# With a = 0 design 3 needs another intercept to keep a prevalence of 0.50: -0.43. Design 4 keeps its mediator intercept.
nie_intercept_y <- function(k, a) {
  if (a == 0 && k == 3L) return(-0.43)
  boot_intercept_y(k, FIXTURES)
}
nie_generate <- function(set) {
  if (set$a != 0) return(gen_boot(set$k, set$N, FIXTURES))
  N <- set$N
  X <- stats::rbinom(N, 1, 0.5)
  C <- stats::rbinom(N, 1, 0.5)
  Z <- stats::rnorm(N)
  M <- if (set$k == 3L) 0.4 * C + stats::rnorm(N) else stats::rbinom(N, 1, stats::plogis(-0.25 + 0.4 * C))
  eta <- nie_intercept_y(set$k, 0) + 0.3 * X + 0.4 * M + 0.4 * C
  Y <- if (set$k == 4L) eta + stats::rnorm(N) else stats::rbinom(N, 1, stats::plogis(eta))
  data.frame(X = X, C = C, Z = Z, M = M, Y = Y)
}

# --- True values ----------------------------------------------------------------------------------
# E[Y(1, M(1))] - E[Y(1, M(0))] and P_med for one covariate row, from the generating parameters.
nie_row <- function(set, cc, z = 0) {
  cfg <- BOOT_CONFIGS[[set$k]]
  a <- set$a
  if (a == 0) return(0)
  if (cfg$m == "gaussian" && cfg$y == "gaussian") return(a * 0.4)
  if (cfg$m == "binomial") {
    p <- stats::plogis(-0.25 + a * c(1, 0) + 0.4 * cc)
    lin <- nie_intercept_y(set$k, a) + 0.3 + 0.4 * cc + (if (cfg$z) 0.3 * z else 0)
    step <- if (cfg$y == "gaussian") 0.4 else stats::plogis(lin + 0.4) - stats::plogis(lin)
    return((p[1] - p[2]) * step)
  }
  lin <- nie_intercept_y(set$k, a) + 0.3 + 0.4 * cc
  .gm_expit(lin, a + 0.4 * cc) - .gm_expit(lin, 0.4 * cc)
}
pmed_row <- function(set, cc, z = 0) {
  cfg <- BOOT_CONFIGS[[set$k]]
  if (set$a == 0) return(0.5)
  if (cfg$y == "binomial") return((1 + nie_row(set, cc, z)) / 2)
  if (cfg$m == "gaussian") return(stats::pnorm(set$a * 0.4 / sqrt(2 * (0.4^2 + 1))))
  p <- stats::plogis(-0.25 + set$a * c(1, 0) + 0.4 * cc)
  up <- p[1] * (1 - p[2])
  down <- p[2] * (1 - p[1])
  up * stats::pnorm(0.4 / sqrt(2)) + down * stats::pnorm(-0.4 / sqrt(2)) + (1 - up - down) / 2
}
# Averaged over the observed rows, which is what pmed() estimates, and over the population of rows.
truth_rows <- function(f, set, d) {
  if (!BOOT_CONFIGS[[set$k]]$z) {
    per_c <- c(f(set, 0), f(set, 1))
    return(mean(per_c[d$C + 1]))
  }
  mean(mapply(function(cc, z) f(set, cc, z), d$C, d$Z))
}
truth_population <- function(f, set) {
  mean(vapply(0:1, function(cc) {
    if (!BOOT_CONFIGS[[set$k]]$z) return(f(set, cc))
    stats::integrate(function(z) vapply(z, function(v) f(set, cc, v), 0) * stats::dnorm(z), -Inf, Inf, rel.tol = 1e-10)$value
  }, 0))
}

# --- Random numbers -------------------------------------------------------------------------------
# Dataset r of set i starts stream (i - 1) * 2000 + r, as in October. The model bootstrap continues that stream, also
# as in October; the parametric and the nonparametric bootstrap start its first and second substream. So no result
# depends on the order of the runs, on the other methods, or on a restart.
nie_streams <- function(index, reps) {
  g <- (index - 1L) * NIE_REPS + reps
  calib_streams(min(g), max(g))[g - min(g) + 1L]
}
method_state <- function(method, stream, after_data) {
  switch(method,
    model_bootstrap = after_data,
    parametric_bootstrap = parallel::nextRNGSubStream(stream),
    nonparametric_bootstrap = parallel::nextRNGSubStream(parallel::nextRNGSubStream(stream)),
    mbco = after_data
  )
}
