# Run from the repository root. Replay coverage from the frozen archive.
source("docs/reports/phase8-gaussian-benchmark/check_frozen_widening_design.R")
source("inst/sim/calibration/calib_mbco_null_score.R")
source("inst/sim/calibration/calib_mbco_null_t5_baseline.R")

frozen <- "inst/sim/results/calibration/mbco_null"
saved <- utils::read.csv(file.path(frozen, "replications.csv.gz"))
archived <- utils::read.csv(file.path(frozen, "scores.csv"))
audit_t5_baseline(saved, archived, score_rules) |> invisible()

x <- sqrt(saved$N * expm1(saved$lr_a0 / saved$N))
y <- sqrt(saved$N * expm1(saved$lr_b0 / saved$N))
norm <- sqrt(x^2 + y^2)
active <- ell < x & x <= window & ell < y & y <= window
row_cutoff <- cutoff(x, y)
baseline <- saved$lr_true <= critical
accepted <- !active & saved$lr_true <= row_cutoff
recovered <- accepted & !baseline
lost <- active & baseline & saved$truth == .5
possibly_lost <- active & baseline & saved$truth != .5
distance <- min(abs(c(x - ell, y - ell, x - window, y - window,
                      norm - band_start, norm - band_end, saved$lr_true - row_cutoff)))
stopifnot(distance > 1e-10, !any(active & row_cutoff != critical),
          !anyNA(saved$truth), all(row_cutoff >= critical))

counts <- data.frame(reps = 1L, baseline = as.integer(baseline),
                     included_low = as.integer(accepted),
                     included_high = as.integer(accepted | possibly_lost),
                     recovered = as.integer(recovered), lost_low = as.integer(lost),
                     lost_high = as.integer(lost | possibly_lost))
cells <- stats::aggregate(counts, saved[c("h_a", "h_b", "N", "cov")], sum)
stopifnot(nrow(cells) == 100L, all(cells$reps == 2000L),
          all(cells$included_low == cells$baseline + cells$recovered - cells$lost_high),
          all(cells$included_high == cells$baseline + cells$recovered - cells$lost_low))

# Exact binomial endpoints increase with the inclusion count. Use the
# lower count for a lower confidence bound and the upper count for an upper bound.
ci <- function(k, n, side) stats::binom.test(k, n)$conf.int[side]
cells$ci_lower <- mapply(ci, cells$included_low, cells$reps, MoreArgs = list(side = 1L))
cells$ci_upper <- mapply(ci, cells$included_high, cells$reps, MoreArgs = list(side = 2L))
cells$coverage <- cells$included_low / cells$reps
cells <- t5_cell_gates(cells)
cells$accepted <- NULL
cells$coverage <- NULL

cat("Minimum gate:", t5_disposition(cells$minimum_gate), "\n")
print(table(cells$minimum_gate))
cat("Origin ceiling:", t5_disposition(stats::na.omit(cells$origin_gate)), "\n")
cat("Closest activation, widening or cutoff comparison:", format(distance, digits = 8), "\n")
cat("All rows, recovered and lost totals:\n")
print(colSums(cells[c("recovered", "lost_low", "lost_high")]))
cat("Origin cells:\n")
print(cells[!is.na(cells$origin_gate), ], digits = 8, row.names = FALSE)
cat("Cells without a minimum-gate pass:\n")
print(cells[cells$minimum_gate != "PASS", ], digits = 8, row.names = FALSE)
