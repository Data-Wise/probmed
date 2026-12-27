# Compares finished tasks with S1. Run from this folder, before the full array and again before the summary:
#   Rscript check-pilot.R <folder with the task files> <folder with S1's task files> <pilot | all | trial>
# Stops when a task of the pilot (or of the whole study) is missing or incomplete ("trial" skips this), when a parametric indirect-effect or NIE limit differs from S1's for the same dataset, when a parametric P_med
# limit of a binary outcome is not (NIE limit of S1 + 1) / 2, or when a task ended with an unexpected error.
# The coefficient draws depend on the linear algebra library. If only some tasks differ from S1, run them again on the
# host of S1's task, which is printed, before the study is stopped.
args <- commandArgs(trailingOnly = TRUE)
source("design.R")
files <- list.files(args[1], "^task[0-9]+[.]rds$", full.names = TRUE)
parts <- lapply(files, readRDS)
number <- vapply(parts, function(p) attr(p, "task")$task, 0L)
scope <- match.arg(args[3], c("pilot", "all", "trial"))
expected <- switch(scope, pilot = PILOT, all = exact_tasks()$task, trial = number)
s1_cells <- nie_cells()
s1 <- function(task) {
  i <- match(task$cell_id, s1_cells$cell_id)
  chunk <- (task$first - 1L) %/% (NIE_REPS %/% NIE_CHUNKS)
  readRDS(file.path(args[2], sprintf("task%04d.rds", (i - 1L) * NIE_CHUNKS + chunk + 1L)))
}
gap <- function(x, y) if (identical(is.na(x), is.na(y))) max(0, abs(x - y), na.rm = TRUE) else Inf
bad <- character(0)
if (length(gone <- setdiff(expected, number))) bad <- c(bad, paste("missing tasks:", paste(gone, collapse = ", ")))
if (scope != "trial") {
  whole <- vapply(parts, function(p) identical(as.integer(p$replication), attr(p, "task")$first:attr(p, "task")$last), NA)
  if (any(!whole)) bad <- c(bad, paste("incomplete tasks:", paste(number[!whole], collapse = ", ")))
}
compared <- 0L
for (p in parts) {
  task <- attr(p, "task")
  line <- sprintf("task %3d %-7s %-40s %3d datasets, %d stopped", task$task, task$kind, task$cell_id, nrow(p), sum(p$outcome == "stopped"))
  if (any(p$outcome == "error")) bad <- c(bad, paste("task", task$task, "error:", unique(p$message[p$outcome == "error"])))
  if (task$kind != "cause" && (!"evaluator" %in% names(p) || !all(p$evaluator[p$outcome == "ran"] %in% "exact"))) bad <- c(bad, paste("task", task$task, "is not exact"))
  if (task$kind != "cause" && task$s1) {
    old <- s1(task)
    host <- attr(old, "session")$host
    old <- old[match(p$replication, old$replication), ]
    stopifnot(identical(old$cell_id, p$cell_id), identical(old$replication, p$replication))
    if (task$method == "parametric_bootstrap") {
      g <- vapply(c("ie_lower", "ie_upper", "nie_lower", "nie_upper"), function(v) gap(p[[v]], old[[v]]), 0)
      line <- sprintf("%s | IE and NIE limits against S1: largest difference %.1e", line, max(g))
      if (max(g) > 1e-12) bad <- c(bad, paste0("task ", task$task, " differs from S1 (which ran on ", host, ", this on ", attr(p, "session")$host, ")"))
      if (task$kind == "implied") {
        h <- max(gap(p$pmed_lower, (old$nie_lower + 1) / 2), gap(p$pmed_upper, (old$nie_upper + 1) / 2))
        line <- sprintf("%s | P_med limits against (S1's NIE limits + 1) / 2: %.1e", line, h)
        if (h > 1e-12) bad <- c(bad, paste("task", task$task, "P_med is not implied by the NIE of S1"))
      }
      compared <- compared + nrow(p)
    } else {
      line <- sprintf("%s | S1 stopped %d, no interval %d; now %d", line, sum(old$outcome == "stopped"), sum(is.na(old$pmed_lower)), sum(is.na(p$pmed_lower)))
    }
  }
  if (task$kind == "implied" && task$method != "parametric_bootstrap") {
    h <- max(gap(p$pmed_lower, (p$nie_lower + 1) / 2), gap(p$pmed_upper, (p$nie_upper + 1) / 2))
    line <- sprintf("%s | P_med against its own NIE: %.1e", line, h)
    if (h > 1e-12) bad <- c(bad, paste("task", task$task, "P_med and NIE limits do not agree"))
  }
  if (task$kind == "cause") {
    line <- sprintf("%s | width simulated / exact, median %.3f", line, stats::median((p$simulated_upper - p$simulated_lower) / (p$exact_upper - p$exact_lower)))
  } else {
    line <- sprintf("%s | %.2f s per dataset", line, mean(p$seconds))
  }
  cat(line, "\n")
}
versions <- unique(lapply(parts, function(p) attr(p, "session")[c("R", "packages", "commit")]))
if (length(versions) != 1L) bad <- c(bad, "the tasks used different versions")
if (compared == 0L) bad <- c(bad, "no parametric task was compared with S1")
dput(versions[[1]])
if (length(bad)) stop(paste(c("STOP the study:", bad), collapse = "\n"))
cat(length(parts), "tasks,", compared, "datasets compared with S1: all agree\n")
