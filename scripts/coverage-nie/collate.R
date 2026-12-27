# Summary of the NIE coverage study. Run from this folder:
#   Rscript collate.R <folder with the task files> <output folder> [replications per cell]
# Stops when a task is missing, a replication is missing or repeated, an unexpected error occurred, or the tasks used
# different versions. There is no pass or fail: every cell is reported.
args <- commandArgs(trailingOnly = TRUE)
source("design.R")
n_rep <- if (length(args) >= 3L) as.integer(args[3]) else NIE_REPS

files <- list.files(args[1], "^task[0-9]+[.]rds$", full.names = TRUE)
parts <- lapply(files, readRDS)
d <- do.call(rbind, parts)
cells <- nie_cells()
for (id in cells$cell_id) {
  r <- d$replication[d$cell_id == id]
  if (length(r) != n_rep || !setequal(r, seq_len(n_rep))) stop(id, ": ", length(r), " replications, not 1 to ", n_rep, " once each")
}
if (any(d$outcome == "error")) stop("unexpected errors: ", paste(unique(d$message[d$outcome == "error"]), collapse = " | "))
versions <- unique(lapply(parts, function(p) attr(p, "session")[c("R", "packages", "commit")]))
if (length(versions) != 1L) stop("the tasks used different versions")

finite <- function(l, u) is.finite(l) & is.finite(u) & l <= u
d$nie_complete <- finite(d$nie_lower, d$nie_upper) & d$nie_status %in% "ok" & (is.na(d$ie_verified) | d$ie_verified) &
  (is.na(d$interval_status) | d$interval_status == "ok")
d$pmed_complete <- finite(d$pmed_lower, d$pmed_upper) & d$pmed_ok

one <- function(z, effect, target) {
  truth <- z[[paste0(effect, "_", target)]]
  ok <- z[[paste0(effect, "_complete")]]
  lower <- z[[paste0(effect, "_lower")]]
  upper <- z[[paste0(effect, "_upper")]]
  hit <- ok & lower <= truth & truth <= upper
  range <- function(x, n) if (n == 0L) c(NA_real_, NA_real_) else as.numeric(stats::binom.test(x, n)$conf.int)
  all <- range(sum(hit), nrow(z))
  given <- range(sum(hit), sum(ok))
  data.frame(
    effect = effect, target = target, truth = mean(truth), datasets = nrow(z), complete = sum(ok),
    coverage_complete = if (any(ok)) mean(hit[ok]) else NA_real_, complete_low = given[1], complete_high = given[2],
    coverage_all = mean(hit), all_low = all[1], all_high = all[2],
    miss_below = if (any(ok)) mean((upper < truth)[ok]) else NA_real_, miss_above = if (any(ok)) mean((lower > truth)[ok]) else NA_real_,
    mean_width = if (any(ok)) mean((upper - lower)[ok]) else NA_real_, mean_estimate = mean(z[[effect]], na.rm = TRUE)
  )
}
summary <- do.call(rbind, lapply(seq_len(nrow(cells)), function(i) {
  z <- d[d$cell_id == cells$cell_id[i], ]
  rows <- expand.grid(target = c("rows", "population"), effect = c("nie", "pmed"), stringsAsFactors = FALSE)
  cbind(cells[i, c("cell_id", "k", "a", "N", "method")],
        do.call(rbind, Map(function(e, t) one(z, e, t), rows$effect, rows$target)),
        stopped = sum(z$outcome == "stopped"), nonfinite = sum(z$nie_status %in% "nonfinite"), seconds = sum(z$seconds), row.names = NULL)
}))
dir.create(args[2], recursive = TRUE, showWarnings = FALSE)
utils::write.csv(summary, file.path(args[2], "coverage-nie-summary.csv"), row.names = FALSE)
saveRDS(d, file.path(args[2], "coverage-nie-replications.rds"), compress = "xz")
dput(versions[[1]], file.path(args[2], "versions.txt"))
print(summary[summary$effect == "nie" & summary$target == "rows",
              c("cell_id", "complete", "coverage_complete", "complete_low", "complete_high", "coverage_all")], digits = 3, row.names = FALSE)
cat("core-hours:", round(sum(d$seconds) / 3600, 1), "\n")
