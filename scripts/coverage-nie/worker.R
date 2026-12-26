# One task of the NIE coverage study: 200 datasets of one cell. Run from this folder:
#   Rscript worker.R <task 1 to 600> <output folder> [first replication] [last replication]
# The last two arguments make a short trial run. A finished task is not run again.
args <- commandArgs(trailingOnly = TRUE)
task <- as.integer(args[1])
outdir <- args[2]
source("design.R")
suppressMessages(library(probmed))

cells <- nie_cells()
cell <- cells[(task - 1L) %/% NIE_CHUNKS + 1L, ]
per <- NIE_REPS %/% NIE_CHUNKS
reps <- ((task - 1L) %% NIE_CHUNKS) * per + seq_len(per)
if (length(args) == 4L) reps <- as.integer(args[3]):as.integer(args[4])
file <- file.path(outdir, sprintf("task%04d.rds", task))
if (file.exists(file) && identical(readRDS(file)$replication, reps)) {
  cat("task", task, "is already complete\n")
  quit(status = 0)
}

cfg <- BOOT_CONFIGS[[cell$k]]
family_of <- function(f) if (f == "gaussian") stats::gaussian() else stats::binomial()
formula_y <- if (cfg$z) Y ~ X + M + C + Z else Y ~ X + M + C
population <- c(nie = truth_population(nie_row, cell), pmed = truth_population(pmed_row, cell))
# Stops that say the data cannot be analyzed; every other error is a fault of the study.
expected <- "detected complete or quasi-complete separation|produced no valid draws"

one <- function(rep, stream) {
  assign(".Random.seed", stream, envir = globalenv())
  d <- nie_generate(cell)
  assign(".Random.seed", method_state(cell$method, stream, get(".Random.seed", globalenv())), envir = globalenv())
  out <- list(
    cell_id = cell$cell_id, replication = rep, nie_rows = truth_rows(nie_row, cell, d), nie_population = population[["nie"]],
    pmed_rows = truth_rows(pmed_row, cell, d), pmed_population = population[["pmed"]],
    nie = NA_real_, nie_lower = NA_real_, nie_upper = NA_real_, nie_status = NA_character_, nie_reason = NA_character_,
    nie_missing_draws = NA_integer_, pmed = NA_real_, pmed_lower = NA_real_, pmed_upper = NA_real_, pmed_ok = FALSE,
    ie = NA_real_, ie_lower = NA_real_, ie_upper = NA_real_, ie_verified = NA, interval_status = NA_character_,
    n_valid = NA_integer_, near_double_null = NA, outcome = "ran", message = "", warnings = "", seconds = NA_real_
  )
  seen <- character(0)
  start <- proc.time()[["elapsed"]]
  r <- tryCatch(withCallingHandlers(
    pmed(formula_y, formula_m = M ~ X + C, data = d, treatment = "X", mediator = "M", x_ref = 0, x_value = 1,
         family_m = family_of(cfg$m), family_y = family_of(cfg$y), method = cell$method, ci_level = NIE_LEVEL,
         n_boot = NIE_N_BOOT, n_sim = NIE_N_SIM, seed = NULL),
    warning = function(w) {
      seen <<- union(seen, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  ), error = identity)
  out$seconds <- proc.time()[["elapsed"]] - start
  out$warnings <- paste(seen, collapse = " | ")
  if (inherits(r, "error")) {
    out$message <- conditionMessage(r)
    out$outcome <- if (grepl(expected, out$message)) "stopped" else "error"
    return(as.data.frame(out))
  }
  dg <- r@diagnostics
  out[c("nie", "nie_lower", "nie_upper")] <- list(r@nie_estimate, r@nie_ci_lower, r@nie_ci_upper)
  out[c("pmed", "pmed_lower", "pmed_upper")] <- unname(list(r@estimate, unname(r@ci_lower), unname(r@ci_upper)))
  out[c("ie", "ie_lower", "ie_upper")] <- unname(list(unname(r@ie_estimate), unname(r@ie_ci_lower), unname(r@ie_ci_upper)))
  out$nie_status <- dg$nie$status
  out$nie_reason <- dg$nie$reason
  if (cell$method == "mbco") {
    out$ie_verified <- isTRUE(dg$ie$verified)
    out$pmed_ok <- identical(dg$pmed$status, "ok") && isTRUE(dg$pmed$verified)
    out$near_double_null <- isTRUE(dg$pmed$near_double_null)
  } else {
    out$nie_missing_draws <- sum(is.na(r@nie_boot_estimates))
    # The parametric bootstrap has no status field: it runs or stops.
    if (cell$method != "parametric_bootstrap") {
      out$interval_status <- dg$interval_status
      out$n_valid <- dg$n_valid
    }
    out$pmed_ok <- cell$method == "parametric_bootstrap" || identical(dg$interval_status, "ok")
  }
  as.data.frame(out)
}

res <- do.call(rbind, Map(one, reps, nie_streams(cell$index, reps)))
attr(res, "session") <- list(
  R = R.version.string, host = Sys.info()[["nodename"]], job = Sys.getenv("SLURM_ARRAY_JOB_ID"),
  packages = vapply(c("probmed", "medfit", "S7", "nloptr", "lpSolve", "MASS"), function(p) as.character(utils::packageVersion(p)), ""),
  commit = Sys.getenv("NIE_COMMIT")
)
dir.create(outdir, recursive = TRUE, showWarnings = FALSE)
part <- paste0(file, ".part", Sys.getpid())
saveRDS(res, part)
stopifnot(file.rename(part, file))
cat(sprintf("task %d, %s, replications %d to %d: %.0f s, %s\n", task, cell$cell_id, min(reps), max(reps), sum(res$seconds),
            paste(names(table(res$outcome)), table(res$outcome), collapse = ", ")))
