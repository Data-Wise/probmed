# Run from the repository root. Bound constant-cutoff radial bands on saved rows.
saved <- utils::read.csv("inst/sim/results/calibration/mbco_null/replications.csv.gz")
saved <- saved[saved$N == 100L, ]
n <- 100L
critical <- stats::qchisq(.95, 1)
critical_upper <- 3.84146
window <- .27
ell <- stats::qnorm(stats::pnorm(window) - sqrt(17 / 400) / 2)
saved$x <- sqrt(n * expm1(saved$lr_a0 / n))
saved$y <- sqrt(n * expm1(saved$lr_b0 / n))
saved$radius_sq <- saved$x^2 + saved$y^2
saved$active <- with(saved, ell < x & x <= window & ell < y & y <= window)
cells <- split(saved, saved[c("h_a", "h_b", "cov")], drop = TRUE)
stopifnot(length(cells) == 50L, all(vapply(cells, nrow, integer(1)) == 2000L),
          stats::binom.test(1900, 2000)$conf.int[1L] < .94,
          stats::binom.test(1901, 2000)$conf.int[1L] >= .94)

# Give every ambiguous active inclusion to the candidate.
deficit <- vapply(cells, function(cell) {
  1901L - sum(cell$lr_true <= critical & (!cell$active | cell$truth != .5))
}, integer(1))
misses <- lapply(cells[deficit > 0L], function(cell) {
  cell[!cell$active & cell$lr_true > critical, c("radius_sq", "lr_true")]
})
deficit <- deficit[deficit > 0L]
cutoffs <- sort(unique(unlist(lapply(misses, function(cell) cell$lr_true))))

# Reuse the outward endpoint shift bound from blanket-widening-width.md.
rows <- subset(saved, h_a == 4 & h_b == 4 & cov & rep <= 50)
a <- .75
b <- 1.35
f <- function(r) log(r) + 1 / r - 1
stopifnot(identical(sort(rows$rep), 1:50), !any(rows$active),
          critical < critical_upper, all(n * f(c(a, b)) > critical_upper))
d <- sqrt(n * expm1(critical_upper / n))
v_lower <- pmax(0, rows$y - d)
v_upper <- rows$y + d
target_bound <- (rows$x + d) * v_upper / sqrt(2 * a * (n + v_upper^2))
epsilon <- 1e-7
lo <- stats::qnorm(rows$ci_lower + epsilon)
hi <- stats::qnorm(rows$ci_upper - epsilon)
baseline_lower <- stats::pnorm(hi) - stats::pnorm(lo)
baseline_upper <- sum(rows$ci_upper - rows$ci_lower + 2 * epsilon)
stopifnot(all(is.finite(lo)), all(is.finite(hi)), all(hi > lo))
shift_factor <- sqrt(a) * v_lower / sqrt(2 * b * (n + v_lower^2)) *
  pmax(0, -lo, hi) / target_bound

at_cutoff <- function(cutoff) {
  eligible <- lapply(misses, function(cell) sort(cell$radius_sq[cell$lr_true <= cutoff]))
  if (any(lengths(eligible) < deficit)) return(NULL)
  left_max <- min(mapply(function(radii, k) radii[length(radii) - k + 1L], eligible, deficit))
  left <- sort(unique(unlist(eligible)))
  left <- left[left <= left_max]
  cell_right <- Map(function(radii, k) {
    radii[findInterval(left, radii, left.open = TRUE) + k]
  }, eligible, deficit)
  right <- Reduce(pmax, cell_right)

  shift <- shift_factor * (sqrt(cutoff) - sqrt(critical_upper))
  growth <- stats::pnorm(hi + shift) - stats::pnorm(lo - shift) - baseline_lower
  within <- outer(rows$radius_sq, left, ">=") & outer(rows$radius_sq, right, "<=")
  width_ratios <- (sum(baseline_lower) + colSums(within * growth)) / baseline_upper
  data.frame(cutoff, bands = length(left), lower_ratio = min(width_ratios))
}

result <- do.call(rbind, lapply(cutoffs, at_cutoff))
first_unresolved <- which(result$lower_ratio <= 1.01)[1L]
limiting <- subset(saved, h_a == 4 & h_b == 4 & cov)
required <- subset(limiting, !active & lr_true > critical & lr_true <= result$cutoff[1L])
hull <- range(required$radius_sq)
affected_pairs <- sum(hull[1L] <= rows$radius_sq & rows$radius_sq <= hull[2L])
stopifnot(length(deficit) == 9L, nrow(result) == 782L, sum(result$bands) == 310486L,
          abs(result$cutoff[1L] - 4.22165511626974) < 1e-13,
          sum(limiting$lr_true <= critical) == 1883L, nrow(required) == 18L,
          affected_pairs == 46L,
          result$lower_ratio[1L] > 1.0102,
          result$cutoff[first_unresolved] > 4.4963)
print(result[c(1L, first_unresolved), ], digits = 11, row.names = FALSE)
cat("Feasible cutoff breakpoints:", nrow(result), "\n")
cat("Minimal bands checked:", sum(result$bands), "\n")
cat("Breakpoints excluded by the width bound:", sum(result$lower_ratio > 1.01), "\n")
cat("Required radial span at the minimum cutoff:", format(sqrt(hull), digits = 8), "\n")
cat("Endpoint pairs within that span:", affected_pairs, "\n")
