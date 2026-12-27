# Coverage study of the exact P_med intervals (S2 of tasks/SPEC-190-exact-pmed-2026-12-26.md, section 9): designs, data,
# true values, tasks and random numbers.
#
# Run once on Hopper for release 0.9.0; never part of the tests or of CI. The streams, and the data of 24 of the 42 cells,
# are those of the first study (S1, scripts/coverage-nie/, not changed here). Nothing here calls probmed.

source("../coverage-nie/design.R", chdir = TRUE)

EXACT_METHODS <- BOOT_METHODS
EXACT_CHUNKS <- 10L # tasks per cell, 200 datasets each
FEW <- 20L # datasets of each check

# --- Cells: 14 sets of data, 42 cells -------------------------------------------------------------
# `index` numbers the stream block. The sets of S1 keep their numbers; the new ones get 41 to 46.
exact_data_sets <- function() {
  s1 <- nie_data_sets()
  s1 <- s1[s1$k == 4L | (s1$k == 1L & s1$a != 0), ]
  s1$b <- 0.4
  s1$s1 <- TRUE
  no_a <- data.frame(data_id = paste0("null-1-N", c(250L, 1000L)), k = 1L, N = c(250L, 1000L), index = 41:42, a = 0, b = 0.4)
  no_b <- expand.grid(k = c(1L, 4L), N = c(250L, 1000L))
  no_b <- data.frame(data_id = sprintf("nob-%d-N%d", no_b$k, no_b$N), k = no_b$k, N = no_b$N, index = 43:46, a = 0.5, b = 0)
  new <- rbind(no_a, no_b)
  new$s1 <- FALSE
  out <- rbind(s1, new)
  row.names(out) <- NULL
  out
}
exact_cells <- function() {
  sets <- exact_data_sets()
  out <- sets[rep(seq_len(nrow(sets)), each = length(EXACT_METHODS)), ]
  out$method <- rep(EXACT_METHODS, nrow(sets))
  out$cell_id <- paste0(out$data_id, "-", out$method)
  row.names(out) <- NULL
  out
}

# --- Data -----------------------------------------------------------------------------------------
# Designs 1 (both Gaussian) and 4 (binary mediator, Gaussian outcome), with a and b as settings. Draws in S1's order, so
# that the sets of S1 come out the same, bit for bit (check-design.R).
exact_generate <- function(set) {
  stopifnot(set$k %in% c(1L, 4L))
  N <- set$N
  X <- stats::rbinom(N, 1, 0.5)
  C <- stats::rbinom(N, 1, 0.5)
  Z <- stats::rnorm(N)
  M <- if (set$k == 1L) {
    set$a * X + 0.4 * C + stats::rnorm(N)
  } else {
    stats::rbinom(N, 1, stats::plogis(-0.25 + set$a * X + 0.4 * C))
  }
  Y <- 0.3 * X + set$b * M + 0.4 * C + stats::rnorm(N)
  data.frame(X = X, C = C, Z = Z, M = M, Y = Y)
}

# --- True values ----------------------------------------------------------------------------------
# From the generating parameters, for C = 0 and C = 1. Residual SDs are 1.
exact_truth <- function(set) {
  if (set$k == 1L) {
    nie <- rep(set$a * set$b, 2)
    pmed <- rep(stats::pnorm(set$a * set$b / sqrt(2 * (set$b^2 + 1))), 2)
  } else {
    q1 <- stats::plogis(-0.25 + set$a + 0.4 * 0:1)
    q0 <- stats::plogis(-0.25 + 0.4 * 0:1)
    up <- q1 * (1 - q0)
    down <- q0 * (1 - q1)
    nie <- (q1 - q0) * set$b
    pmed <- up * stats::pnorm(set$b / sqrt(2)) + down * stats::pnorm(-set$b / sqrt(2)) + (1 - up - down) / 2
  }
  list(nie = nie, pmed = pmed)
}

# --- Tasks ----------------------------------------------------------------------------------------
# 1 to 420: the 42 cells, 200 datasets each. 421 to 438: "implied", 20 datasets of S1 with a binary outcome (designs 2, 3
# and 5). 439 to 442: "cause", 20 datasets of designs 1 and 4 whose refits are evaluated both ways.
exact_tasks <- function() {
  cells <- exact_cells()
  main <- cells[rep(seq_len(nrow(cells)), each = EXACT_CHUNKS), ]
  main$kind <- "main"
  per <- NIE_REPS %/% EXACT_CHUNKS
  main$first <- rep((seq_len(EXACT_CHUNKS) - 1L) * per + 1L, nrow(cells))
  main$last <- main$first + per - 1L

  s1 <- nie_data_sets()
  s1 <- s1[s1$k %in% c(2L, 3L, 5L) & s1$a != 0 & s1$N != 50L, ]
  implied <- s1[rep(seq_len(nrow(s1)), each = length(EXACT_METHODS)), ]
  implied$method <- rep(EXACT_METHODS, nrow(s1))
  implied$kind <- "implied"

  cause <- cells[cells$data_id %in% c("boot-1-N1000", "boot-4-N1000") & cells$method != "model_bootstrap", ]
  cause$kind <- "cause"
  few <- function(x) {
    x$b <- 0.4
    x$s1 <- TRUE
    x$cell_id <- paste0(x$data_id, "-", x$method)
    x$first <- 1L
    x$last <- FEW
    x[names(main)]
  }
  out <- rbind(main, few(implied), few(cause))
  row.names(out) <- NULL
  out$task <- seq_len(nrow(out))
  out
}

PILOT <- c(31L, 121L, 161L, 171L, 211L, 271L, 371L, 411L, 421L, 422L, 424L, 427L, 430L, 433L, 436L, 441L)

# Stream block 47: the simulated pairs of the cause check.
cause_streams <- function(k, reps) {
  g <- 46L * NIE_REPS + (match(k, c(1L, 4L)) - 1L) * FEW + reps
  calib_streams(min(g), max(g))[g - min(g) + 1L]
}
