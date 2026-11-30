# Run from the repository root with the compiled bound_radial_endpoints executable.
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L, file.access(args[1L], 1L) == 0L)
invisible(capture.output(source("docs/reports/phase8-gaussian-benchmark/check_radial_band_width.R")))
cutoff_floor <- 4.5497
stopifnot(cutoff_floor < min(result$cutoff[remaining]))
source("docs/reports/phase8-gaussian-benchmark/radial_width_inputs.R")
paired <- do.call(rbind, paired_cells)
widths <- certified_radial_widths(args[1L], paired, cutoff_floor)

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
