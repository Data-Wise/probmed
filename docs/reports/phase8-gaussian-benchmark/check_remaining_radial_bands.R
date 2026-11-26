# Run from the repository root with the compiled bound_radial_endpoints executable.
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L, file.access(args[1L], 1L) == 0L)
invisible(capture.output(source("docs/reports/phase8-gaussian-benchmark/check_radial_band_width.R")))
cutoff_floor <- 4.5497
stopifnot(cutoff_floor < min(result$cutoff[remaining]))

# The grid only proposes interior points. The C++ checker verifies all losses,
# the baseline upper enclosure, and conversion to probability widths.
witness_grid <- function(cutoff) {
  grid <- expand.grid(rm = seq(.84, 1.16, by = .02), ry = seq(.84, 1.16, by = .02),
                      angle = (0:119) * pi / 60)
  budget <- cutoff - n * (f(grid$rm) + f(grid$ry)) - 1e-7
  grid <- grid[budget >= 0, ]
  budget <- budget[budget >= 0]
  transform(grid, du = sqrt(rm * budget) * cos(angle),
            dv = sqrt(ry * budget) * sin(angle))[c("rm", "ry", "du", "dv")]
}
baseline_grid <- witness_grid(3.84145)
widened_grid <- witness_grid(cutoff_floor)
grid_targets <- function(grid, x, y) {
  v <- y + grid$dv
  (x + grid$du) * v / sqrt(2 * (n * grid$ry + v^2 * grid$rm))
}
paired <- do.call(rbind, paired_cells)
fields <- c("lr_a0", "lr_b0", "ci_lower", "ci_upper")
archive_text <- utils::read.csv(archive_path, colClasses = setNames(rep("character", 4L), fields))
saved_keys <- paste(archive_text$task, archive_text$rep)
matched <- match(paste(paired$task, paired$rep), saved_keys)
stopifnot(!anyDuplicated(saved_keys), !anyNA(matched))
archive_text <- archive_text[matched, fields]
stopifnot(all(vapply(fields, function(field) {
  identical(as.numeric(archive_text[[field]]), paired[[field]])
}, logical(1))))
probit_center <- pmax(1 - paired$ci_lower, paired$ci_upper)
witnesses <- lapply(seq_len(nrow(paired)), function(i) {
  x <- paired$x[i]
  y <- paired$y[i]
  base <- grid_targets(baseline_grid, x, y)
  wide <- grid_targets(widened_grid, x, y)
  c(stats::qnorm(probit_center[i] - epsilon) - 1e-9,
    stats::qnorm(probit_center[i] + epsilon) + 1e-9,
    unlist(baseline_grid[which.max(base), ]), unlist(widened_grid[which.min(wide), ]),
    unlist(widened_grid[which.max(wide), ]))
})
input <- tempfile()
output <- tempfile()
utils::write.table(cbind(row = seq_len(nrow(paired)), archive_text, do.call(rbind, witnesses)),
                   file = input, sep = " ", quote = FALSE, row.names = FALSE, col.names = FALSE)
status <- system2(normalizePath(args[1L]), stdin = input, stdout = output)
stopifnot(status == 0L)
widths <- utils::read.table(output, col.names = c("row", "widened_lower", "baseline_lower",
                                                "baseline_upper", "boxes"))
stopifnot(identical(widths$row, seq_len(nrow(paired))), all(is.finite(as.matrix(widths))),
          all(widths$baseline_upper >= widths$baseline_lower), all(widths$baseline_lower > 0))

cell_indices <- split(seq_len(nrow(paired)), paired[c("h_a", "h_b", "cov")], drop = TRUE)
width_bounds <- lapply(cell_indices, function(indices) {
  indices <- indices[order(paired$radius_sq[indices])]
  base <- widths$baseline_lower[indices]
  # Candidate intervals contain both the baseline and the wider witnesses.
  growth <- pmax(0, widths$widened_lower[indices] - base)
  list(radius_sq = paired$radius_sq[indices], base = sum(base),
       prefix = c(0, cumsum(growth)), upper = sum(widths$baseline_upper[indices]))
})

sharpened <- vapply(result$cutoff[remaining], function(cutoff) {
  band <- band_endpoints(cutoff)
  old <- lapply(width_cells, band_ratios, delta = sqrt(cutoff) - sqrt(critical_upper),
                left = band$left, right = band$right)
  keep <- Reduce(pmax, old) <= 1.01
  lower <- numeric(sum(keep))
  for (w in width_bounds) {
    first <- findInterval(band$left[keep], w$radius_sq, left.open = TRUE)
    last <- findInterval(band$right[keep], w$radius_sq)
    # Widen the computed bounds for text conversion and floating-point sums.
    ratio <- (w$base + w$prefix[last + 1L] - w$prefix[first + 1L] - 1e-10) / (w$upper + 1e-10)
    lower <- pmax(lower, ratio)
  }
  c(bands_checked = length(lower), bands_remaining = sum(lower <= 1.01), minimum_ratio = min(lower))
}, numeric(3))
stopifnot(sum(sharpened[1L, ]) == sum(result$bands_remaining))
cat("Endpoint pairs bounded:", nrow(widths), "\n")
cat("Largest number of boxes for one baseline enclosure:", max(widths$boxes), "\n")
cat("Cutoff breakpoints rechecked:", ncol(sharpened), "\n")
cat("Minimal bands rechecked:", sum(sharpened[1L, ]), "\n")
cat("Minimal bands still unresolved:", sum(sharpened[2L, ]), "\n")
cat("Smallest across-band lower bound on worst-cell width ratio:",
    format(min(sharpened[3L, ]), digits = 12), "\n")
