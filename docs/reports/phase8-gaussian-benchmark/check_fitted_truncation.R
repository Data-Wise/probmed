# From the repository root. All fixture columns are fixed orthogonal vectors.
# The saved-origin check reads frozen likelihood ratios. No RNG is used.
source("R/compute-mbco-verified.R")
source("R/compute-mbco.R")
source("inst/sim/calibration/calib_mbco_null_t5_baseline.R")

critical <- stats::qchisq(.95, 1)
window <- .21
ell <- stats::qnorm(stats::pnorm(window) - sqrt(11 / 400) / 2)

fixture <- function(n, xhat, yhat, contrast = 2, control = TRUE) {
  tx <- rep(c(-1, 1), length.out = n)
  covariate <- rep(c(-1, -1, 1, 1), length.out = n)
  em <- rep(rep(c(-1, 1), each = 4), length.out = n)
  ey <- tx * covariate * em
  Vm <- 1.3
  Vy <- .7
  a <- xhat * sqrt(Vm / n)
  b <- yhat * sqrt(Vy / (n * Vm))
  m <- a * tx + .3 * covariate * control + sqrt(Vm) * em
  y <- -.2 * tx + b * m + .25 * covariate * control + sqrt(Vy) * ey
  dm <- if (control) cbind(1, covariate) else matrix(1, n, 1)
  dy <- cbind(dm, tx)
  fm <- stats::lm.fit(cbind(dm, tx), m)
  fy <- stats::lm.fit(cbind(dy, m), y)
  Vm_hat <- sum(fm$residuals^2) / n
  Vy_hat <- sum(fy$residuals^2) / n
  prep <- list(n = n, delta = contrast, X = tx, M = m, Y = y, Dm = dm, Dy = dy,
               a_hat = unname(tail(fm$coefficients, 1)),
               b_hat = unname(tail(fy$coefficients, 1)), Vm_hat = Vm_hat, Vy_hat = Vy_hat,
               quad_m = .mbco_quadratic(dm, m, tx), quad_y = .mbco_quadratic(dy, y, m),
               ll_free = .mbco_gll(n * Vm_hat, Vm_hat, n) + .mbco_gll(n * Vy_hat, Vy_hat, n))
  stopifnot(max(abs(c(prep$a_hat - a, prep$b_hat - b, Vm_hat - Vm, Vy_hat - Vy))) < 1e-12)
  prep
}

scales <- function(fit) {
  sa <- sqrt(fit$Vm_hat / fit$quad_m[3])
  sb <- sqrt(fit$Vy_hat / fit$quad_y[3])
  c(a = sa, b = sb, q = abs(fit$delta) * sa * sb / sqrt(2 * fit$Vy_hat))
}

fitted_probit <- function(fit) {
  fit$a_hat * fit$delta * fit$b_hat / sqrt(2 * (fit$b_hat^2 * fit$Vm_hat + fit$Vy_hat))
}

clip_probit <- function(fit, bounds) {
  x <- fit$a_hat / scales(fit)["a"]
  y <- fit$b_hat / scales(fit)["b"]
  paths <- abs(c(x, y))
  if (all(paths > ell & paths <= window)) {
    q_cut <- fitted_probit(fit) * prod(1 - ell / paths)
    bounds[if (q_cut > 0) 1L else 2L] <- q_cut
  }
  bounds
}

# Independent profile objective. With h = sqrt(2)*q/delta, choose
# a^2 = h^2*Vm + gap^2 and b = sign(a)*h*sqrt(Vy)/gap.
# Optimize the two variances and gap directly, in standardized coordinates.
oracle <- function(fit, target, sign_a) {
  n <- fit$n
  sc <- scales(fit)
  q <- target * sc["q"]
  h <- sqrt(2) * q / fit$delta
  loss <- function(par) {
    if (any(!is.finite(par)) || any(abs(par) > 100)) return(1e50)
    ratio <- par[2:3] / sqrt(n)
    Vm <- fit$Vm_hat * exp(ratio[1])
    Vy <- fit$Vy_hat * exp(ratio[2])
    gap <- sc["a"] * exp(par[1])
    a <- sign_a * sqrt(h^2 * Vm + gap^2)
    b <- sign_a * h * sqrt(Vy) / gap
    sum(n * (ratio + expm1(-ratio))) + fit$quad_m[3] * (a - fit$a_hat)^2 / Vm +
      fit$quad_y[3] * (b - fit$b_hat)^2 / Vy
  }
  gap_hints <- pmax(1e-12, c(1, abs(fit$a_hat / sc["a"]),
                              abs(target) / max(.01, abs(fit$b_hat / sc["b"])),
                              sqrt(abs(target))))
  fits <- lapply(log(gap_hints), function(gap) {
    stats::nlminb(c(gap, 0, 0), loss, control = list(rel.tol = 1e-12, eval.max = 400))
  })
  values <- vapply(fits, function(ans) ans$objective, numeric(1))
  best <- min(values)
  stopifnot(is.finite(best), sum(abs(values - best) < 1e-7) >= 2L)
  best
}

oracle_profile <- function(fit, target) {
  if (target == 0) {
    return(min(fit$n * log1p(c(fit$quad_m[3] * fit$a_hat^2 / fit$Vm_hat,
                                fit$quad_y[3] * fit$b_hat^2 / fit$Vy_hat) / fit$n)))
  }
  min(oracle(fit, target, -1), oracle(fit, target, 1))
}

check_fixture <- function(fit) {
  scale <- scales(fit)["q"]
  q_est <- fitted_probit(fit)
  targets <- c(-6, -.75, -.01, .01, .75, 6)
  branch_error <- max(vapply(targets, function(t) {
    actual <- .mbco_fit_pmed(fit, t * scale)
    stopifnot(actual$converged)
    shipped <- vapply(actual$basins, function(basin) 2 * (fit$ll_free - basin$ll), numeric(1))
    expected <- vapply(c(-1, 1), function(s) oracle(fit, t, s), numeric(1))
    max(abs(shipped - expected))
  }, numeric(1)))
  stopifnot(abs(.mbco_lr_at(fit, .5) - oracle_profile(fit, 0)) < 1e-8)
  center <- q_est / scale
  bounds <- vapply(c(-1, 1), function(direction) {
    excess <- function(t) oracle_profile(fit, t) - critical
    distance <- 1
    while (excess(center + direction * distance) <= 0) {
      distance <- distance * 2
      stopifnot(distance < 1024)
    }
    stats::uniroot(excess, sort(c(center, center + direction * distance)), tol = 1e-10)$root
  }, numeric(1))
  raw <- .mbco_invert_verified(stats::pnorm(q_est), function(p) .mbco_lr_at(fit, p) - critical,
                               domain = c(1e-4, 1 - 1e-4), step = .01, anchors = .5)
  # A research check on the local target scale; its search bracket comes from the oracle.
  local <- .mbco_invert_verified(center, function(t) {
    2 * (fit$ll_free - .mbco_fit_pmed(fit, t * scale)$ll) - critical
  }, domain = bounds + c(-1, 1), step = .5, anchors = 0)
  adjusted <- clip_probit(fit, bounds * scale)
  path <- abs(c(fit$a_hat, fit$b_hat) / scales(fit)[c("a", "b")])
  active <- all(path > ell & path <= window)
  stopifnot(all(is.finite(adjusted)), adjusted[1] < q_est, q_est < adjusted[2],
            (prod(adjusted) > 0) == active,
            if (active) sign(adjusted[1]) == sign(q_est) else all(adjusted == bounds * scale))
  data.frame(max_branch_lr_error = branch_error,
             probability_scan = if (is.null(raw$reason)) raw$status else raw$reason,
             probability_endpoint_error = if (raw$verified) max(abs(stats::qnorm(raw$bounds) / scale - bounds)) else NA_real_,
             local_scan = if (is.null(local$reason)) local$status else local$reason,
             local_endpoint_error = if (local$verified) max(abs(local$bounds - bounds)) else NA_real_)
}

fixtures <- list(weak_positive_control = fixture(128, .17, .11),
                 weak_negative = fixture(1024, .17, -.12, control = FALSE),
                 weak_reversed_contrast = fixture(1024, .17, -.12, contrast = -2),
                 weak_larger_n = fixture(8192, .18, .12),
                 stronger_a = fixture(1024, 8, .1),
                 stronger_b = fixture(1024, .1, 8, control = FALSE))
results <- do.call(rbind, lapply(fixtures, check_fixture))
stopifnot(all(results$max_branch_lr_error < 1e-6),
          all(results$probability_scan == "ok"), all(results$probability_endpoint_error < 1e-5),
          all(results$local_scan == "ok"), all(results$local_endpoint_error < 1e-6))
print(results, digits = 6)

failed <- .mbco_invert_verified(0, function(t) if (t == 1) NA_real_ else t^2 - critical,
                                domain = c(-3, 3), step = .5, anchors = 1)
stopifnot(!failed$verified, identical(failed$reason, "profile_failure"), all(is.na(failed$bounds)))

# A signed endpoint can be positive on the probit scale and round to .5.
boundary <- fixture(1024, ell * (1 + 1e-6), ell * (1 + 1e-6))
boundary_cut <- clip_probit(boundary, c(-1, 1))[1]
stopifnot(boundary_cut > 0, stats::pnorm(boundary_cut) == .5)
cat(sprintf("Near the activation boundary, positive probit endpoint %.6g rounds to P_med = .5.\n", boundary_cut))

finite_origin <- function(n, q) {
  df <- n - q - 0:1
  s <- sqrt(df / n)
  null_tail <- 2 * stats::pt(-s * sqrt(n * expm1(critical / n)), df)
  band <- 2 * (stats::pt(s * window, df) - stats::pt(s * ell, df))
  1 - prod(null_tail) - prod(band)
}

saved <- utils::read.csv("inst/sim/results/calibration/mbco_null/replications.csv.gz")
origin <- saved[saved$h_a == 0 & saved$h_b == 0, ]
stopifnot(nrow(origin) == 8000L, !anyDuplicated(origin[c("N", "cov", "rep")]),
          max(abs(origin$lr_true - pmin(origin$lr_a0, origin$lr_b0))) < 1e-8)
a_ml <- sqrt(origin$N * expm1(origin$lr_a0 / origin$N))
b_ml <- sqrt(origin$N * expm1(origin$lr_b0 / origin$N))
inside <- a_ml <= window & b_ml <= window
active <- inside & a_ml > ell & b_ml > ell
origin$accepted <- origin$lr_true <= critical & !active
origin$outside_accepted <- origin$lr_true <= critical & !inside
scores <- do.call(rbind, lapply(split(origin, list(origin$N, origin$cov)), function(cell) {
  stopifnot(nrow(cell) == 2000L)
  cp <- stats::binom.test(sum(cell$accepted), nrow(cell))$conf.int
  data.frame(h_a = 0, h_b = 0, N = cell$N[1], cov = cell$cov[1], reps = nrow(cell),
             coverage = mean(cell$accepted), ci_lower = cp[1], ci_upper = cp[2],
             exact_gaussian = finite_origin(cell$N[1], 2L + as.integer(cell$cov[1])),
             outside_accepted = sum(cell$outside_accepted),
             outside_upper = stats::binom.test(sum(cell$outside_accepted), nrow(cell))$conf.int[2])
}))
scores <- t5_cell_gates(scores)
stopifnot(all(scores$origin_gate == "INCONCLUSIVE"), all(scores$exact_gaussian > .97),
          all(scores$outside_upper > .97))
scores <- scores[order(scores$N, scores$cov), ]
print(scores[c("N", "cov", "accepted", "coverage", "ci_lower", "ci_upper", "exact_gaussian", "origin_gate")],
      digits = 8, row.names = FALSE)
print(scores[c("N", "cov", "outside_accepted", "outside_upper")], digits = 8, row.names = FALSE)
