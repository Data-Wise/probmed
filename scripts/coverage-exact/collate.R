# Summary of the coverage study of the exact P_med intervals. Run from this folder:
#   Rscript collate.R <folder with the task files> <folder with S1's task files> <output folder> [replications per cell]
# Stops when a replication is missing or repeated, an unexpected error occurred, or the tasks used different versions.
# There is no pass or fail: every cell is reported.
args <- commandArgs(trailingOnly = TRUE)
source("design.R")
n_rep <- if (length(args) >= 4L) as.integer(args[4]) else NIE_REPS
read <- function(dir) lapply(list.files(dir, "^task[0-9]+[.]rds$", full.names = TRUE), readRDS)

parts <- read(args[1])
kind <- vapply(parts, function(p) attr(p, "task")$kind, "")
versions <- unique(lapply(parts, function(p) attr(p, "session")[c("R", "packages", "commit")]))
if (length(versions) != 1L) stop("the tasks used different versions")
d <- do.call(rbind, parts[kind == "main"])
implied <- do.call(rbind, parts[kind == "implied"])
cause <- do.call(rbind, parts[kind == "cause"])
cells <- exact_cells()
stopifnot(nrow(d) == nrow(cells) * n_rep, nrow(implied) == 18L * min(FEW, n_rep), nrow(cause) == 4L * min(FEW, n_rep))
for (id in cells$cell_id) if (!setequal(d$replication[d$cell_id == id], seq_len(n_rep))) stop(id, ": not every replication once")
for (x in list(d, implied)) if (any(x$outcome == "error")) stop("unexpected errors: ", paste(unique(x$message[x$outcome == "error"]), collapse = " | "))
stopifnot("evaluator" %in% names(d), all(d$evaluator[d$outcome == "ran"] %in% "exact"), all(implied$evaluator[implied$outcome == "ran"] %in% "exact"))
# One row for each task: where and when it ran, and its streams (S1's numbering: block, then replication).
task_table <- do.call(rbind, lapply(parts, function(p) {
  task <- attr(p, "task")
  session <- attr(p, "session")
  data.frame(task[c("task", "kind", "cell_id")], first = min(p$replication), last = max(p$replication), stream_block = task$index,
             simulation_block = if (task$kind == "cause") 47L else NA_integer_, job = session$job, host = session$host,
             R = session$R, t(session$packages), commit = session$commit, row.names = NULL)
}))
if (n_rep == NIE_REPS && !identical(sort(task_table$task), exact_tasks()$task)) stop("not every task is there once")

# An interval counts when both limits are finite and ordered, and the method did not withhold it.
finite <- function(l, u) is.finite(l) & is.finite(u) & l <= u
d$pmed_complete <- finite(d$pmed_lower, d$pmed_upper) & (is.na(d$interval_status) | d$interval_status == "ok")
d$nie_complete <- finite(d$nie_lower, d$nie_upper) & d$nie_status %in% "ok" & (is.na(d$interval_status) | d$interval_status == "ok")
hits <- function(z, effect, target = "rows") {
  t <- z[[paste0(effect, "_", target)]]
  z[[paste0(effect, "_complete")]] & z[[paste0(effect, "_lower")]] <= t & t <= z[[paste0(effect, "_upper")]]
}
range95 <- function(x, n) if (n == 0L) c(NA_real_, NA_real_) else as.numeric(stats::binom.test(x, n)$conf.int)
if_any <- function(ok, value) if (any(ok)) value else NA_real_
one <- function(z, effect, target) {
  ok <- z[[paste0(effect, "_complete")]]
  t <- z[[paste0(effect, "_", target)]]
  lower <- z[[paste0(effect, "_lower")]]
  upper <- z[[paste0(effect, "_upper")]]
  hit <- hits(z, effect, target)
  none <- if (effect == "pmed") 0.5 else 0
  given <- range95(sum(hit), sum(ok))
  all <- range95(sum(hit), nrow(z))
  data.frame(
    effect = effect, target = target, truth = mean(t), datasets = nrow(z), complete = sum(ok),
    coverage_complete = if_any(ok, mean(hit[ok])), complete_low = given[1], complete_high = given[2],
    coverage_all = mean(hit), all_low = all[1], all_high = all[2],
    miss_below = if_any(ok, mean((upper < t)[ok])), miss_above = if_any(ok, mean((lower > t)[ok])),
    excludes_no_effect = if_any(ok, mean((lower > none | upper < none)[ok])),
    mean_width = if_any(ok, mean((upper - lower)[ok])), median_width = if_any(ok, stats::median((upper - lower)[ok])),
    mean_estimate = mean(z[[effect]], na.rm = TRUE)
  )
}
summary <- do.call(rbind, lapply(seq_len(nrow(cells)), function(i) {
  z <- d[d$cell_id == cells$cell_id[i], ]
  rows <- expand.grid(target = c("rows", "population"), effect = c("pmed", "nie"), stringsAsFactors = FALSE)
  cbind(cells[i, c("cell_id", "k", "a", "b", "N", "method", "s1")], do.call(rbind, Map(function(e, t) one(z, e, t), rows$effect, rows$target)),
        stopped = sum(z$outcome == "stopped"), seconds = sum(z$seconds), row.names = NULL)
}))

# The 24 cells of S1: the same datasets with the simulated intervals of S1 (probmed 0.7.6.9000 at fdeb1c0e, whose P_med and
# bootstraps are those of 0.8.0) and with exact intervals.
old <- do.call(rbind, read(args[2]))
old <- old[old$replication <= n_rep, ]
old$pmed_complete <- finite(old$pmed_lower, old$pmed_upper) & old$pmed_ok
paired <- do.call(rbind, lapply(which(cells$s1), function(i) {
  new <- d[d$cell_id == cells$cell_id[i], ]
  s <- old[old$cell_id == cells$cell_id[i], ]
  s <- s[match(new$replication, s$replication), ]
  # The same data: the true values of the rows must agree.
  stopifnot(!anyNA(s$replication), max(abs(s$pmed_rows - new$pmed_rows)) < 1e-12)
  # The model bootstrap reports the product of the fitted paths, which no random number touches: the same in both studies.
  if (cells$method[i] == "model_bootstrap") {
    ran <- s$outcome == "ran" & new$outcome == "ran"
    stopifnot(identical(s$outcome, new$outcome), max(abs(s$ie - new$ie)[ran]) < 1e-9 * max(1, abs(s$ie[ran])))
  }
  both <- new$pmed_complete & s$pmed_complete
  hn <- hits(new, "pmed")
  hs <- hits(s, "pmed")
  diff <- (hn - hs)[both]
  width <- ((new$pmed_upper - new$pmed_lower) / (s$pmed_upper - s$pmed_lower))[both]
  excludes <- function(z) (z$pmed_lower > 0.5 | z$pmed_upper < 0.5)[both]
  data.frame(cells[i, c("cell_id", "k", "a", "b", "N", "method")], both = sum(both), only_exact = sum(new$pmed_complete & !s$pmed_complete),
             only_simulated = sum(!new$pmed_complete & s$pmed_complete), exact = mean(hn[both]), simulated = mean(hs[both]),
             difference = mean(diff), difference_se = stats::sd(diff) / sqrt(sum(both)), median_width_ratio = stats::median(width),
             exact_excludes_half = mean(excludes(new)), simulated_excludes_half = mean(excludes(s)), row.names = NULL)
}))

# Binary outcomes: is the P_med interval the NIE interval on another scale, and do both go missing together?
agree <- function(l, u, l2, u2) max(0, abs(l - (l2 + 1) / 2), abs(u - (u2 + 1) / 2), na.rm = TRUE)
implied_summary <- do.call(rbind, lapply(unique(implied$cell_id), function(id) {
  z <- implied[implied$cell_id == id, ]
  s <- old[old$cell_id == id, ]
  s <- s[match(z$replication, s$replication), ]
  data.frame(cell_id = id, datasets = nrow(z), stopped = sum(z$outcome == "stopped"), intervals = sum(!is.na(z$pmed_lower)),
             missing_together = identical(is.na(z$pmed_lower), is.na(z$nie_lower)),
             largest_difference = agree(z$pmed_lower, z$pmed_upper, z$nie_lower, z$nie_upper),
             # Only the parametric bootstrap has the coefficient draws of S1.
             largest_difference_s1 = if (grepl("-parametric_", id)) agree(z$pmed_lower, z$pmed_upper, s$nie_lower, s$nie_upper) else NA_real_)
}))
cause_summary <- do.call(rbind, lapply(unique(cause$cell_id), function(id) {
  z <- cause[cause$cell_id == id, ]
  data.frame(cell_id = id, datasets = nrow(z), median_width_exact = stats::median(z$exact_upper - z$exact_lower),
             median_width_simulated = stats::median(z$simulated_upper - z$simulated_lower),
             median_width_ratio = stats::median((z$simulated_upper - z$simulated_lower) / (z$exact_upper - z$exact_lower)),
             median_noise_sd = stats::median(z$noise_sd), median_exact_sd = stats::median(z$exact_sd))
}))

out <- args[3]
dir.create(out, recursive = TRUE, showWarnings = FALSE)
save_csv <- function(x, name) utils::write.csv(x, file.path(out, paste0("coverage-exact-", name, ".csv")), row.names = FALSE)
save_csv(summary, "summary")
save_csv(paired, "paired")
save_csv(implied_summary, "implied")
save_csv(cause_summary, "cause")
save_csv(task_table[order(task_table$task), ], "tasks")
saveRDS(list(main = d, implied = implied, cause = cause), file.path(out, "coverage-exact-replications.rds"), compress = "xz")
dput(versions[[1]], file.path(out, "versions.txt"))
print(summary[summary$effect == "pmed" & summary$target == "rows",
              c("cell_id", "complete", "coverage_complete", "complete_low", "complete_high", "coverage_all", "median_width")], digits = 3, row.names = FALSE)
print(paired[c("cell_id", "both", "exact", "simulated", "difference", "difference_se", "median_width_ratio")], digits = 3, row.names = FALSE)
print(implied_summary, digits = 3, row.names = FALSE)
print(cause_summary, digits = 3, row.names = FALSE)
cat("core-hours:", round(sum(d$seconds) / 3600, 1), "\n")
