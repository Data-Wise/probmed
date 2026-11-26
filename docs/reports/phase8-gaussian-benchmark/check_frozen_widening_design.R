# Run from the repository root. Fixed inputs only. No saved rows are read.
source("R/compute-mbco.R")
source("R/compute-mbco-verified.R")

critical <- stats::qchisq(.95, 1)
radius <- sqrt(critical)
band_start <- sqrt(2) + radius
band_end <- 2 * band_start
window <- .27
ell <- stats::qnorm(stats::pnorm(window) - sqrt(17 / 400) / 2)

cutoff <- function(x, y) {
  norm <- sqrt(x^2 + y^2)
  ifelse(band_start <= norm & norm < band_end, 1.01 * critical, critical)
}

clip_endpoint <- function(n, A, delta, paths) {
  magnitude <- abs(paths)
  if (!all(ell < magnitude & magnitude <= window)) return(NULL)
  list(sign = prod(sign(paths)) * sign(delta),
       log_abs_q = log(abs(delta)) - log(A) / 2 + sum(log(magnitude - ell)) -
         log(2 * (n + magnitude[2]^2)) / 2)
}

keeps_clip_side <- function(endpoint, q) {
  sign(q) == endpoint$sign && log(abs(q)) >= endpoint$log_abs_q
}

clip_side_label <- function(endpoint) {
  if (endpoint$sign > 0) "P_med > 0.5" else "P_med < 0.5"
}

offset <- 1e-10
probes <- c(band_start - offset, band_start, band_start + offset,
            band_end - offset, band_end, band_end + offset, 100)
stopifnot(identical(cutoff(probes, 0) > critical,
                    c(FALSE, TRUE, TRUE, TRUE, FALSE, FALSE, FALSE)))

for (direction in c(-1, 1)) {
  stopifnot(is.null(clip_endpoint(100, 25, 1, c(direction * ell, .12))),
            is.null(clip_endpoint(100, 25, 1, c(direction * (ell - offset), .12))),
            is.null(clip_endpoint(100, 25, 1, c(direction * (window + offset), .12))),
            !is.null(clip_endpoint(100, 25, 1, c(direction * window, .12))))
  weak <- c(direction, 1) * (ell + offset)
  endpoint <- clip_endpoint(100, 25, 1, weak)
  q <- endpoint$sign * exp(endpoint$log_abs_q)
  label <- if (direction > 0) "P_med > 0.5" else "P_med < 0.5"
  stopifnot(q != 0, stats::pnorm(q) == .5,
            !keeps_clip_side(endpoint, 0), !keeps_clip_side(endpoint, -q),
            !keeps_clip_side(endpoint, q / 2), keeps_clip_side(endpoint, q * 2),
            identical(clip_side_label(endpoint), label),
            clip_endpoint(100, 25, -1, weak)$sign == -endpoint$sign,
            cutoff(weak[1], weak[2]) == critical)
}

# Fixed orthogonal design vectors give known residual variances and paths.
check_fit <- function(n, path_a, path_b, control, delta) {
  tx <- rep(c(-1, 1), length.out = n)
  covariate <- rep(c(-1, -1, 1, 1), length.out = n)
  error_m <- rep(rep(c(-1, 1), each = 4), length.out = n)
  error_y <- tx * covariate * error_m
  dm <- if (control) cbind(1, covariate) else matrix(1, n, 1)
  dy <- cbind(dm, tx)
  mediator <- path_a * sqrt(1.3 / n) * tx + sqrt(1.3) * error_m + .3 * control * covariate
  outcome <- path_b * sqrt(.7 / (n * 1.3)) * mediator - .2 * tx +
    sqrt(.7) * error_y + .25 * control * covariate
  quad_m <- .mbco_quadratic(dm, mediator, tx)
  quad_y <- .mbco_quadratic(dy, outcome, mediator)
  a_hat <- quad_m[2] / quad_m[3]
  b_hat <- quad_y[2] / quad_y[3]
  Vm <- .mbco_sse(quad_m, a_hat) / n
  Vy <- .mbco_sse(quad_y, b_hat) / n
  prep <- list(n = n, delta = delta, a_hat = a_hat, b_hat = b_hat, Vm_hat = Vm,
               Vy_hat = Vy, quad_m = quad_m, quad_y = quad_y,
               ll_free = .mbco_gll(n * Vm, Vm, n) + .mbco_gll(n * Vy, Vy, n))
  x <- a_hat * sqrt(quad_m[3] / Vm)
  y <- b_hat * sqrt(quad_y[3] / Vy)
  stopifnot(max(abs(c(x - path_a, y - path_b, Vm - 1.3, Vy - .7))) < 1e-10)

  center <- a_hat * delta * b_hat / sqrt(2 * (b_hat^2 * Vm + Vy))
  lr <- function(q) {
    if (q == 0) return(n * log1p(min(x^2, y^2) / n))
    fit <- .mbco_fit_pmed(prep, q)
    stopifnot(isTRUE(fit$converged), length(fit$basins) == 2L)
    2 * (prep$ll_free - fit$ll)
  }
  invert <- function(cut) {
    vapply(c(-1, 1), function(direction) {
      bracket <- sort(c(center, center + direction * 16 / n))
      root <- stats::uniroot(function(q) lr(q) - cut, bracket,
                            extendInt = "yes", tol = 1e-11, check.conv = TRUE)
      stopifnot(abs(root$f.root) < 1e-6)
      root$root
    }, numeric(1))
  }
  baseline <- invert(critical)
  adjusted <- invert(cutoff(x, y))
  endpoint <- clip_endpoint(n, quad_m[3], delta, c(x, y))
  if (is.null(endpoint)) {
    stopifnot(adjusted[1] <= baseline[1] + 1e-10, adjusted[2] >= baseline[2] - 1e-10)
    if (cutoff(x, y) > critical) stopifnot(all(c(adjusted[1] < baseline[1], adjusted[2] > baseline[2])))
  } else {
    q <- endpoint$sign * exp(endpoint$log_abs_q)
    stopifnot(baseline[1] < q, q < baseline[2], lr(q) < critical,
              sign(q) == sign(center), abs(q) < abs(center),
              keeps_clip_side(endpoint, center), !keeps_clip_side(endpoint, 0))
  }
}

check_fit(104, .16, .22, TRUE, 1)
check_fit(1000, .16, .22, FALSE, -2)
check_fit(104, 3, -3, TRUE, -2)
check_fit(1000, 1, 4, FALSE, 1)
check_fit(1000, 8, .2, TRUE, 1)

# Ideal-origin lower bound on fractional width savings after widening.
active_savings <- (17 / 400) * (radius - sqrt(2) * window)^2 / 2 /
  (radius^2 + 2 * radius * sqrt(pi / 2))
widening_cost <- .01 * exp(-band_start^2 / 2) *
  (1 + 2 * (band_start + 1 / band_start) / radius)
stopifnot(active_savings - widening_cost > .005)
cat("Verified cutoff boundaries, directional clipping, and five fitted fixtures.\n")
cat(sprintf("Ideal-origin mean width reduction bound: %.4f%%.\n",
            100 * (active_savings - widening_cost)))
