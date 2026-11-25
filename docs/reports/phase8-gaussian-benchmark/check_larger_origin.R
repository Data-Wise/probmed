# Run from the repository root. Replay frozen scores without generating data.
source("inst/sim/calibration/calib_mbco_null_score.R")
source("inst/sim/calibration/calib_mbco_null_t5_baseline.R")

window <- .27
ell <- stats::qnorm(stats::pnorm(window) - sqrt(17 / 400) / 2)
critical <- stats::qchisq(.95, 1)
frozen <- "inst/sim/results/calibration/mbco_null"
saved <- utils::read.csv(file.path(frozen, "replications.csv.gz"))
archived <- utils::read.csv(file.path(frozen, "scores.csv"))
audit <- audit_t5_baseline(saved, archived, score_rules)
baseline <- audit$scores[audit$scores$rule == "chi2", ]
worst <- baseline[which.min(baseline$ci_lower), ]
stopifnot(nrow(baseline) == 100L, sum(baseline$minimum_gate == "PASS") == 85L,
          sum(baseline$minimum_gate == "INCONCLUSIVE") == 15L, worst$accepted == 1883L)
print(table(baseline$minimum_gate))
print(worst[c("h_a", "h_b", "N", "cov", "accepted", "ci_lower", "ci_upper")],
      digits = 8, row.names = FALSE)

origin <- saved[saved$h_a == 0 & saved$h_b == 0, ]
stopifnot(nrow(origin) == 8000L,
          max(abs(origin$lr_true - pmin(origin$lr_a0, origin$lr_b0))) < 1e-8)
a_ml <- sqrt(origin$N * expm1(origin$lr_a0 / origin$N))
b_ml <- sqrt(origin$N * expm1(origin$lr_b0 / origin$N))
origin$inactive <- !(ell < a_ml & a_ml <= window & ell < b_ml & b_ml <= window)
origin$accepted <- origin$inactive & origin$lr_true <= critical

origin_score <- function(cell) {
  n <- nrow(cell)
  accepted <- sum(cell$accepted)
  upper_accepted <- sum(cell$inactive)
  interval <- stats::binom.test(accepted, n)$conf.int
  max_upper <- stats::binom.test(upper_accepted, n)$conf.int[2]
  N <- cell$N[1]
  df <- N - 2L - as.integer(cell$cov[1]) - 0:1
  s <- sqrt(df / N)
  null_tail <- 2 * stats::pt(-s * sqrt(N * expm1(critical / N)), df)
  band <- 2 * (stats::pt(s * window, df) - stats::pt(s * ell, df))
  data.frame(h_a = 0, h_b = 0, N, cov = cell$cov[1], reps = n,
             coverage = accepted / n, ci_lower = interval[1], ci_upper = interval[2],
             upper_accepted, max_upper, exact_gaussian = 1 - prod(null_tail) - prod(band))
}

scores <- do.call(rbind, lapply(split(origin, list(origin$N, origin$cov)), origin_score))
scores <- t5_cell_gates(scores[order(scores$N, scores$cov), ])
stopifnot(nrow(scores) == 4L, all(scores$reps == 2000L),
          all(scores$accepted == c(1907L, 1903L, 1915L, 1916L)),
          all(scores$upper_accepted == c(1913L, 1911L, 1918L, 1922L)),
          all(scores$minimum_gate == "PASS"), all(scores$max_upper <= .97))
print(scores[c("N", "cov", "accepted", "ci_lower", "ci_upper", "minimum_gate", "origin_gate")],
      digits = 8, row.names = FALSE)
print(scores[c("N", "cov", "upper_accepted", "max_upper", "exact_gaussian")],
      digits = 8, row.names = FALSE)

lower_near_gate <- vapply(1900:1901, function(k) stats::binom.test(k, 2000)$conf.int[1], numeric(1))
upper_near_gate <- vapply(1924:1925, function(k) stats::binom.test(k, 2000)$conf.int[2], numeric(1))
stopifnot(lower_near_gate[1] < .94, lower_near_gate[2] >= .94,
          upper_near_gate[1] <= .97, upper_near_gate[2] > .97)
