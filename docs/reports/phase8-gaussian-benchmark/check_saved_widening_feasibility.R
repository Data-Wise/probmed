# Run from the repository root. Audit the saved inputs at the baseline cutoff.
source("R/compute-mbco.R")
source("R/compute-mbco-verified.R")
source("inst/sim/calibration/calib_mbco_null_score.R")
source("inst/sim/calibration/calib_mbco_null_t5_baseline.R")

frozen <- "inst/sim/results/calibration/mbco_null"
saved <- utils::read.csv(file.path(frozen, "replications.csv.gz"))
archived <- utils::read.csv(file.path(frozen, "scores.csv"))
audit_t5_baseline(saved, archived, score_rules) |> invisible()

critical <- stats::qchisq(.95, 1)
window <- .27
ell <- stats::qnorm(stats::pnorm(window) - sqrt(17 / 400) / 2)
saved$x <- sqrt(saved$N * expm1(saved$lr_a0 / saved$N))
saved$y <- sqrt(saved$N * expm1(saved$lr_b0 / saved$N))
active <- with(saved, ell < x & x <= window & ell < y & y <= window)
baseline <- saved$lr_true <= critical
cells <- stats::aggregate(cbind(
  guaranteed = as.integer(!active & baseline),
  uncertain = as.integer(active & baseline & saved$truth != .5),
  inactive = as.integer(!active)
), saved[c("h_a", "h_b", "N", "cov")], sum)
lower <- function(k) stats::binom.test(k, 2000)$conf.int[1]
stopifnot(lower(1900) < .94, lower(1901) >= .94)
needs_inclusions <- cells$guaranteed < 1901L
stopifnot(sum(needs_inclusions) == 15L, all(cells$uncertain[needs_inclusions] == 0L),
          max(1901L - cells$guaranteed) == 18L, min(cells$inactive) == 1910L,
          sum(cells$uncertain) == 1417L, sum(cells$uncertain > 0L) == 44L)
origin <- cells$h_a == 0 & cells$h_b == 0
max_origin_upper <- max(vapply(cells$inactive[origin], function(k) {
  stats::binom.test(k, 2000)$conf.int[2]
}, numeric(1)))
stopifnot(max_origin_upper <= .97)
cat("Cells needing more inclusions:", sum(needs_inclusions), "\n")
cat("Active rows with unknown inclusion:", sum(cells$uncertain),
    "across", sum(cells$uncertain > 0L), "cells already clear on inactive rows.\n")
cat("Largest origin upper bound:", format(max_origin_upper, digits = 8), "\n")

# The canonical model has A = Vm_hat = Vy_hat = 1 and B = n.
# Reflection makes both standardized fitted coefficients nonnegative.
canonical_endpoints <- function(n, x, y) {
  prep <- list(n = n, delta = 1, a_hat = x, b_hat = y / sqrt(n),
               Vm_hat = 1, Vy_hat = 1, quad_m = c(n + x^2, x, 1),
               quad_y = c(n + y^2, y * sqrt(n), n),
               ll_free = 2 * .mbco_gll(n, 1, n))
  excess <- function(t) {
    # At zero the profile is the better of the two quadratic zero branches.
    if (t == 0) return(n * log1p(min(x^2, y^2) / n) - critical)
    fit <- .mbco_fit_pmed(prep, t)
    if (!isTRUE(fit$converged)) return(NA_real_)
    2 * (prep$ll_free - fit$ll) - critical
  }
  center <- x * y / sqrt(2 * (n + y^2))
  vapply(c(-1, 1), function(direction) {
    outer <- center + direction * (1 + x + y) / sqrt(n)
    stats::uniroot(excess, sort(c(center, outer)), extendInt = "yes", tol = 1e-11)$root
  }, numeric(1))
}

baseline_error <- function(row) {
  normalized <- canonical_endpoints(row$N, row$x, row$y)
  observed <- stats::qnorm(c(row$ci_lower, row$ci_upper))
  oriented <- rbind(observed, -rev(observed))
  scales <- drop(oriented %*% normalized) / sum(normalized^2)
  errors <- apply(abs(oriented - scales %o% normalized), 1L, max)
  errors[scales <= 0] <- Inf
  min(errors)
}

paired <- saved$rep <= 50L
stopifnot(all(stats::complete.cases(saved[c("ci_lower", "ci_upper")]) == paired),
          sum(paired) == 5000L, all(saved$ci_lower[paired] > .0001),
          all(saved$ci_upper[paired] < .9999),
          all(saved$ci_upper[paired] > saved$ci_lower[paired]))
pairs <- saved[paired, ]
errors <- vapply(seq_len(nrow(pairs)), function(i) baseline_error(pairs[i, ]), numeric(1))
cat("Paired endpoint rows:", length(errors), "\n")
cat("Largest baseline probit endpoint discrepancy:", format(max(errors), digits = 8), "\n")
stopifnot(all(is.finite(errors)), max(errors) < 1e-8)
