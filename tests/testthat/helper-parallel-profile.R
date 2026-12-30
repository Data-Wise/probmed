# The constrained fits that parallel MBCO used before 0.12.0 (#248): a second opinion on its limits, from another
# solver and another parameterization. They can miss the best fit, so they are never the reference. The package's
# limits are tested against saved exact ones in test-mbco-parallel-limits.R.

# Deterministic perturbed warm starts for the parallel MBCO optimizers.
#
# Returns `base` followed by `n_extra` jittered copies. The jitter draws from a
# fixed local RNG seed whose prior global state is restored on exit, so the
# starts (and hence the MBCO interval) stay reproducible and seed-free for the
# caller. The constrained surfaces are multimodal / penalty-walled, so a single
# warm start can stick below the true constrained MLE; multistart guards that.
.mbco_parallel_starts <- function(base, n_extra, sd = 0.25) {
  starts <- list(base)
  if (n_extra <= 0L) {
    return(starts)
  }
  .with_preserved_rng({
    set.seed(20260611L)
    for (i in seq_len(n_extra)) {
      starts[[length(starts) + 1L]] <- base + stats::rnorm(length(base), 0, sd)
    }
  })
  starts
}

# Run Nelder-Mead from several starts, returning the best maximized
# log-likelihood (`-min value`) among the starts that converged, or NA if
# every start fails, hits the evaluation limit or is penalized.
#
# The first start (the analytic warm start) gets the full iteration budget; the
# remaining (perturbed) starts are capped low -- they exist only to escape a
# nearby false basin, so a start that does not converge quickly is abandoned
# cheaply rather than burning the full budget against the penalty wall.
.mbco_parallel_optim_best <- function(nll, starts, maxit = 1500L,
                                      maxit_extra = 400L) {
  best <- NA_real_
  unfinished <- NULL
  for (i in seq_along(starts)) {
    s <- starts[[i]]
    if (!all(is.finite(s))) next
    # ftol_rel 1e-8 is ample for a CI (P_med to ~1e-4) and avoids many extra
    # evaluations chasing negligible log-likelihood gains near the optimum.
    o <- .mbco_nlopt(s, nll, "NLOPT_LN_SBPLX",
                     maxeval = if (i == 1L) maxit else maxit_extra, ftol_rel = 1e-8)
    if (is.null(o) || !is.finite(o$value) || o$value >= 1e9) next
    if (identical(o$convergence, 0L)) {
      best <- max(best, -o$value, na.rm = TRUE)
    } else if (is.null(unfinished) || o$value < unfinished$value) {
      unfinished <- o  # kept: it may already be better than a converged local optimum
    }
  }
  # A start that exits on the evaluation limit is not accepted as it stands, but it can show
  # that the converged optimum is inferior (a local optimum of the coupled surface). Continue
  # it with a larger budget. If it still does not converge, the profile is unreliable here, so
  # return NA (a failed profile) instead of a possibly too-low log-likelihood: a too-low value
  # inflates the LR and can produce a falsely verified interval.
  # "Better" means better than the solver can resolve: ftol_rel = 1e-8 stops a run at about
  # 1e-8 * |value| absolute, so a smaller gap is the same optimum, not a different basin.
  # The threshold is relative to |best| but capped at 1e-2 (a likelihood-ratio statistic of 0.02):
  # an uncapped relative threshold grows with the arbitrary additive constant of the
  # log-likelihood (outcome units, n) and at |best| = 1e6 would discard an improvement of 0.9.
  # Past |best| ~ 1e6 the solver's own resolution (ftol_rel * |best|) can exceed the cap, which
  # only triggers more continuations; a continuation that does not converge fails the profile.
  better_by <- if (is.finite(best)) min(1e-6 * max(1, abs(best)), 1e-2) else 0
  # Cost: up to 3 rounds of 4 * maxit evaluations (18000 at the default) per call, but a
  # timing check (2026-12-16, 25 profiles each, k = 2 to 4, n = 400 to 1500) found the
  # continuation fires on a minority of calls and the slowest single profile took 0.86 s,
  # so the budget is not capped: a cap would turn slow-but-valid profiles into failed ones.
  if (!is.null(unfinished) && (!is.finite(best) || -unfinished$value > best + better_by)) {
    cont <- unfinished
    for (round in 1:3) {
      o <- .mbco_nlopt(cont$par, nll, "NLOPT_LN_SBPLX", maxeval = 4L * maxit, ftol_rel = 1e-8)
      if (is.null(o) || !is.finite(o$value) || o$value >= 1e9) return(NA_real_)
      cont <- o
      if (identical(o$convergence, 0L)) break
    }
    if (!identical(cont$convergence, 0L)) return(NA_real_)
    best <- max(best, -cont$value, na.rm = TRUE)
  }
  if (!is.finite(best)) NA_real_ else best
}

# Maximized log-likelihood under the constraint joint P_med = pnorm(qstar).
#
# Returns `NA_real_` when no start reaches a feasible fit; callers treat that
# as a failed profile, never as a statistical rejection. The constraint
# `delta * S / sqrt(2 sum(b^2 Vm) + 2 Vy) = qstar`, `S = sum(a*b)`, is solved
# exactly for one path: the mediator `k` with the largest fitted `|b|` has
# `a_k = (S_target - sum_{j != k} a_j b_j) / b_k`, where
# `S_target = qstar * sqrt(2 sum(b^2 Vm) + 2 Vy) / delta`. The optimizer works over
# `(a_j for j != k, log Vm_1..k, b_1..k, log Vy)` (3k coords) with intercepts / direct
# effect / covariates OLS-profiled. There is no penalty wall and no special case at
# `qstar = 0` (`S_target = 0`), so the profile is smooth through the null, for any
# treatment contrast. Pinning the path with the largest `|b|` keeps `b_k` away from zero
# near the optimum; a start with `|b_k|` below `1e-9` is infeasible.
.mbco_ll_constrained_pmed_parallel <- function(prep, qstar) {
  k <- prep$k
  delta <- prep$delta
  pin <- which.max(abs(prep$b_hat))
  free_a <- setdiff(seq_len(k), pin)
  b_floor <- 1e-9 * max(abs(prep$b_hat), 1e-300)

  # Optimize in unit-free coordinates: a_j / (sd M_j / sd X) and b_j / (sd Y / sd M_j), so the
  # fit does not depend on the measurement units of any variable.
  sd_m <- apply(prep$M, 2L, stats::sd)
  sa <- sd_m / stats::sd(prep$X)
  sb <- stats::sd(prep$Y) / sd_m

  nll <- function(p) {
    a <- numeric(k)
    a[free_a] <- p[seq_along(free_a)] * sa[free_a]
    Vm <- exp(p[(k - 1L) + seq_len(k)])
    b <- p[(2L * k - 1L) + seq_len(k)] * sb
    Vy <- exp(p[3L * k])
    if (abs(b[pin]) < b_floor) {
      return(1e10)
    }
    S <- qstar * sqrt(2 * sum(b^2 * Vm) + 2 * Vy) / delta
    a[pin] <- (S - sum(a[free_a] * b[free_a])) / b[pin]
    val <- -.mbco_parallel_ll(prep, a, Vm, b, Vy)
    if (!is.finite(val)) 1e10 else val
  }

  # 3k coupled coordinates: a single start can stick below the constrained MLE
  # (inflating the LR statistic). Multistart.
  base <- c(prep$a_hat[free_a] / sa[free_a], log(prep$Vm_hat), prep$b_hat / sb, log(prep$Vy_hat))
  .mbco_parallel_optim_best(nll, .mbco_parallel_starts(base, n_extra = 3L))
}

# Maximized log-likelihood under the constraint sum(a*b) = ie0 (parallel).
#
# Pins the last b-path via `b_k = (ie0 - sum_{j<k} a_j b_j) / a_k`; Vy is free
# (MLE = SSE_Y / n). Optimizes over `(a_1..k, log Vm_1..k, b_1..k-1)`. Because
# the b_k = .../a_k substitution makes the profile multimodal away from the
# point estimate, warm-starts from two basins (as the single-mediator IE fit).
.mbco_ll_constrained_ie_parallel <- function(prep, ie0) {
  n <- prep$n
  k <- prep$k
  # Floors in the units of a (mediator per treatment) and b (outcome per mediator).
  a_floor <- 1e-8 * max(prep$a_se[k], .Machine$double.eps)
  b_floor <- 1e-8 * max(prep$b_se[k], .Machine$double.eps)

  nll <- function(p) {
    a <- p[seq_len(k)]
    Vm <- exp(p[k + seq_len(k)])
    b_head <- if (k > 1L) p[2 * k + seq_len(k - 1L)] else numeric(0)
    if (abs(a[k]) < a_floor) {
      return(1e10)
    }
    b_k <- (ie0 - sum(a[-k] * b_head)) / a[k]
    b <- c(b_head, b_k)
    sse_y <- .qr_sse(prep$qr_Dy, prep$Y - as.numeric(prep$M %*% b))
    -.mbco_parallel_ll(prep, a, Vm, b, sse_y / n)
  }

  base <- c(prep$a_hat, log(prep$Vm_hat), prep$b_hat[-k])
  # The b_k = (ie0 - ...)/a_k substitution makes the profile multimodal in each
  # (a_j, b_j) pair. Start from the free MLE, the analytic second basin (a_k
  # tilted to satisfy the constraint), and k-scaled jittered starts to cover the
  # additional basins that appear as k grows.
  starts <- .mbco_parallel_starts(base, n_extra = 2L)
  if (abs(prep$b_hat[k]) > b_floor) {
    a_alt <- prep$a_hat
    a_alt[k] <- (ie0 - sum(prep$a_hat[-k] * prep$b_hat[-k])) / prep$b_hat[k]
    starts[[length(starts) + 1L]] <- c(a_alt, log(prep$Vm_hat), prep$b_hat[-k])
  }

  .mbco_parallel_optim_best(nll, starts)
}
