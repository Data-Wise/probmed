# One task of the coverage study of the exact P_med intervals. Run from this folder:
#   Rscript worker.R <task 1 to 442> <output folder> [first replication] [last replication]
# The last two arguments make a short trial run, which never replaces a finished task. A finished task is not run again.
args <- commandArgs(trailingOnly = TRUE)
outdir <- args[2]
source("design.R")
suppressMessages(library(probmed))

tasks <- exact_tasks()
task <- tasks[tasks$task == as.integer(args[1]), ]
stopifnot(nrow(task) == 1L)
reps <- if (length(args) == 4L) as.integer(args[3]):as.integer(args[4]) else task$first:task$last
file <- file.path(outdir, sprintf("task%04d.rds", task$task))
if (file.exists(file)) {
  have <- unique(readRDS(file)$replication)
  if (all(reps %in% have)) {
    cat("task", task$task, "is already complete\n")
    quit(status = 0)
  }
}

cfg <- BOOT_CONFIGS[[task$k]]
family_of <- function(f) if (f == "gaussian") stats::gaussian() else stats::binomial()
formula_y <- if (cfg$z) Y ~ X + M + C + Z else Y ~ X + M + C
truth <- if (task$kind != "implied") exact_truth(task)
# Stops that say the data cannot be analyzed; every other error is a fault of the study.
expected <- "detected complete or quasi-complete separation|produced no valid draws"
set_state <- function(state) assign(".Random.seed", state, envir = globalenv())

# The data of one replication, with the random numbers left where the method starts.
make_data <- function(stream) {
  set_state(stream)
  d <- if (task$kind == "implied") nie_generate(task) else exact_generate(task)
  set_state(method_state(task$method, stream, get(".Random.seed", globalenv())))
  d
}
run <- function(d) {
  pmed(formula_y, formula_m = M ~ X + C, data = d, treatment = "X", mediator = "M", x_ref = 0, x_value = 1,
       family_m = family_of(cfg$m), family_y = family_of(cfg$y), method = task$method, ci_level = NIE_LEVEL,
       n_boot = NIE_N_BOOT, seed = NULL, evaluator = "exact")
}

one <- function(rep, stream) {
  d <- make_data(stream)
  rows <- if (task$kind == "implied") {
    c(truth_rows(nie_row, task, d), truth_rows(pmed_row, task, d), truth_population(nie_row, task), truth_population(pmed_row, task))
  } else {
    c(mean(truth$nie[d$C + 1]), mean(truth$pmed[d$C + 1]), mean(truth$nie), mean(truth$pmed))
  }
  out <- list(
    cell_id = task$cell_id, replication = rep, nie_rows = rows[1], pmed_rows = rows[2], nie_population = rows[3], pmed_population = rows[4],
    pmed = NA_real_, pmed_lower = NA_real_, pmed_upper = NA_real_, nie = NA_real_, nie_lower = NA_real_, nie_upper = NA_real_,
    ie = NA_real_, ie_lower = NA_real_, ie_upper = NA_real_, nie_status = NA_character_, interval_status = NA_character_,
    n_valid = NA_integer_, evaluator = NA_character_, outcome = "ran", message = "", warnings = "", seconds = NA_real_
  )
  seen <- character(0)
  start <- proc.time()[["elapsed"]]
  r <- tryCatch(withCallingHandlers(run(d), warning = function(w) {
    seen <<- union(seen, conditionMessage(w))
    invokeRestart("muffleWarning")
  }), error = identity)
  out$seconds <- proc.time()[["elapsed"]] - start
  out$warnings <- paste(seen, collapse = " | ")
  if (inherits(r, "error")) {
    out$message <- conditionMessage(r)
    out$outcome <- if (grepl(expected, out$message)) "stopped" else "error"
    return(as.data.frame(out))
  }
  dg <- r@diagnostics
  for (p in c("nie", "ie")) {
    out[paste0(p, c("", "_lower", "_upper"))] <- lapply(paste0(p, c("_estimate", "_ci_lower", "_ci_upper")), function(s) unname(S7::prop(r, s)))
  }
  out[c("pmed", "pmed_lower", "pmed_upper")] <- list(unname(r@estimate), unname(r@ci_lower), unname(r@ci_upper))
  out$nie_status <- dg$nie$status
  out$evaluator <- dg$evaluator
  # The parametric bootstrap has no status field: it runs or stops.
  if (task$method != "parametric_bootstrap") {
    out$interval_status <- dg$interval_status
    out$n_valid <- dg$n_valid
  }
  as.data.frame(out)
}

# The cause check: the coefficients and residual SDs of every draw are recorded while pmed() runs, and P_med is then
# also simulated from the same ones, with n_sim pairs as in 0.8.0.
both_ways <- function(rep, stream) {
  d <- make_data(stream)
  ns <- asNamespace("probmed")
  real <- get(".pmed_exact", ns)
  seen <- list()
  unlockBinding(".pmed_exact", ns)
  on.exit(assign(".pmed_exact", real, envir = ns))
  assign(".pmed_exact", function(...) {
    seen[[length(seen) + 1L]] <<- list(...)
    real(...)
  }, envir = ns)
  r <- run(d)
  # With all draws valid nothing else is evaluated.
  stopifnot(length(seen) == NIE_N_BOOT, !anyNA(r@boot_estimates))
  core <- get(".pmed_core_simple", ns)
  from <- cause_streams(task$k, rep)[[1L]]
  set_state(if (task$method == "parametric_bootstrap") from else parallel::nextRNGSubStream(from))
  simulated <- vapply(seen, function(x) do.call(core, c(x, n_sim = NIE_N_SIM)), 0)
  ci <- function(v) stats::quantile(v, c(0.025, 0.975), names = FALSE)
  e <- ci(r@boot_estimates)
  s <- ci(simulated)
  stopifnot(isTRUE(all.equal(e, unname(c(r@ci_lower, r@ci_upper)), tolerance = 1e-14)))
  data.frame(cell_id = task$cell_id, replication = rep, exact_lower = e[1], exact_upper = e[2], simulated_lower = s[1], simulated_upper = s[2],
             exact_sd = stats::sd(r@boot_estimates), simulated_sd = stats::sd(simulated),
             noise_sd = sqrt(mean((simulated - r@boot_estimates)^2)), outcome = "ran", seconds = NA_real_)
}

start <- proc.time()[["elapsed"]]
res <- do.call(rbind, Map(if (task$kind == "cause") both_ways else one, reps, nie_streams(task$index, reps)))
attr(res, "task") <- task
attr(res, "session") <- list(
  R = R.version.string, host = Sys.info()[["nodename"]], job = Sys.getenv("SLURM_ARRAY_JOB_ID"),
  packages = vapply(c("probmed", "medfit", "S7", "lpSolve", "MASS"), function(p) as.character(utils::packageVersion(p)), ""),
  commit = Sys.getenv("EXACT_COMMIT")
)
dir.create(outdir, recursive = TRUE, showWarnings = FALSE)
part <- paste0(file, ".part", Sys.getpid())
saveRDS(res, part)
stopifnot(file.rename(part, file))
cat(sprintf("task %d, %s, %s, replications %d to %d: %.0f s, %s\n", task$task, task$kind, task$cell_id, min(reps), max(reps),
            proc.time()[["elapsed"]] - start, paste(names(table(res$outcome)), table(res$outcome), collapse = ", ")))
