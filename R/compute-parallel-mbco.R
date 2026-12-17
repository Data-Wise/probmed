#' Build design matrices and free-fit summaries for the parallel MBCO fit.
#'
#' Generalizes `.mbco_prep` to k parallel mediators. `Dm_list[[j]]` is the
#' design for mediator j (intercept + its covariates) with the treatment
#' term removed; `Dy` is the outcome design (intercept + treatment + outcome
#' covariates) with all mediator terms removed. The b-paths multiply the columns
#' of `M` (n x k).
#'
#' @keywords internal
.mbco_prep_parallel <- function(extract, x_ref, x_value) {
  # Also checked in .pmed_compute_parallel(); kept here because tests call this directly.
  .pmed_parallel_require_gaussian(extract)
  if (x_value == x_ref) {
    stop("method = \"mbco\" requires x_ref != x_value (a non-degenerate ",
      "treatment contrast).",
      call. = FALSE
    )
  }
  data <- extract@data
  if (is.null(data)) {
    stop("method = \"mbco\" needs the source data to refit constrained models, ",
      "but extract@data is NULL.",
      call. = FALSE
    )
  }

  tx <- extract@treatment
  meds <- extract@mediators
  out <- extract@outcome
  k <- length(meds)
  cov_y <- setdiff(extract@outcome_predictors, c("(Intercept)", tx, meds))

  cov_m_list <- lapply(seq_len(k), function(j) {
    setdiff(extract@mediator_predictors[[j]], c("(Intercept)", tx))
  })
  Dm_list <- lapply(cov_m_list, function(cm) {
    stats::model.matrix(stats::reformulate(if (length(cm)) cm else "1"), data)
  })
  Dy <- stats::model.matrix(stats::reformulate(c(tx, cov_y)), data)

  fm_list <- lapply(seq_len(k), function(j) {
    stats::lm(stats::reformulate(c(tx, cov_m_list[[j]]), meds[j]), data)
  })
  fy <- stats::lm(stats::reformulate(c(tx, meds, cov_y), out), data)

  cy <- stats::coef(fy)
  a_hat <- vapply(fm_list, function(fm) unname(stats::coef(fm)[tx]), numeric(1))
  b_hat <- vapply(meds, function(m) unname(cy[m]), numeric(1))
  Vm_hat <- vapply(fm_list, function(fm) stats::sigma(fm)^2, numeric(1))
  Vy_hat <- stats::sigma(fy)^2
  ll_free <- sum(vapply(
    fm_list, function(fm) as.numeric(stats::logLik(fm)), numeric(1)
  )) + as.numeric(stats::logLik(fy))

  # Delta-method SD of S = sum(a_j b_j), for the IE inversion search scale only
  # (independence approximation; the scale need not be exact).
  se_a <- vapply(seq_len(k), function(j) {
    summary(fm_list[[j]])$coefficients[tx, "Std. Error"]
  }, numeric(1))
  sy_co <- summary(fy)$coefficients
  se_b <- vapply(meds, function(m) sy_co[m, "Std. Error"], numeric(1))
  sd_ie <- sqrt(sum(b_hat^2 * se_a^2 + a_hat^2 * se_b^2))

  list(
    M = as.matrix(data[, meds, drop = FALSE]),
    Y = data[[out]], X = data[[tx]],
    Dm_list = Dm_list, Dy = Dy, n = nrow(data), k = k,
    # Precomputed QR of the FIXED design matrices: the constrained optimizers
    # only change the response (Y - M b, M_j - a_j X), never the design, so
    # decomposing once and reusing qr.resid avoids re-factorizing every nll call.
    qr_Dy = qr(Dy), qr_Dm_list = lapply(Dm_list, qr),
    delta = x_value - x_ref,
    a_hat = a_hat, b_hat = b_hat, Vm_hat = Vm_hat, Vy_hat = Vy_hat,
    ll_free = ll_free, sd_ie = sd_ie, a_se = se_a, b_se = se_b
  )
}

#' Residual sum of squares against a precomputed QR decomposition.
#' @keywords internal
.qr_sse <- function(qr_obj, y) {
  sum(qr.resid(qr_obj, y)^2) # qr.resid is base, not stats
}

#' Joint Gaussian log-likelihood for the parallel free model at given params.
#'
#' Each mediator residual `M[,j] - a_j X` is OLS-profiled on `Dm_list[[j]]`;
#' the outcome residual `Y - M b` is OLS-profiled on `Dy`. Returns the summed
#' maximized log-likelihood for the supplied `(a, Vm, b, Vy)`.
#'
#' @keywords internal
.mbco_parallel_ll <- function(prep, a, Vm, b, Vy) {
  n <- prep$n
  ll <- 0
  for (j in seq_len(prep$k)) {
    sse_mj <- .qr_sse(prep$qr_Dm_list[[j]], prep$M[, j] - a[j] * prep$X)
    ll <- ll + .mbco_gll(sse_mj, Vm[j], n)
  }
  sse_y <- .qr_sse(prep$qr_Dy, prep$Y - as.numeric(prep$M %*% b))
  ll + .mbco_gll(sse_y, Vy, n)
}

#' Deterministic perturbed warm starts for the parallel MBCO optimizers.
#'
#' Returns `base` followed by `n_extra` jittered copies. The jitter draws from a
#' fixed local RNG seed whose prior global state is restored on exit, so the
#' starts (and hence the MBCO interval) stay reproducible and seed-free for the
#' caller. The constrained surfaces are multimodal / penalty-walled, so a single
#' warm start can stick below the true constrained MLE; multistart guards that.
#'
#' @keywords internal
.mbco_parallel_starts <- function(base, n_extra, sd = 0.25) {
  starts <- list(base)
  if (n_extra <= 0L) {
    return(starts)
  }
  if (exists(".Random.seed", envir = .GlobalEnv)) {
    old_seed <- get(".Random.seed", envir = .GlobalEnv)
    on.exit(assign(".Random.seed", old_seed, envir = .GlobalEnv), add = TRUE)
  } else {
    on.exit(
      if (exists(".Random.seed", envir = .GlobalEnv)) {
        rm(".Random.seed", envir = .GlobalEnv)
      },
      add = TRUE
    )
  }
  set.seed(20260611L)
  for (i in seq_len(n_extra)) {
    starts[[length(starts) + 1L]] <- base + stats::rnorm(length(base), 0, sd)
  }
  starts
}

#' Run Nelder-Mead from several starts, returning the best maximized
#' log-likelihood (`-min value`) among the starts that converged, or NA if
#' every start fails, hits the evaluation limit or is penalized.
#'
#' The first start (the analytic warm start) gets the full iteration budget; the
#' remaining (perturbed) starts are capped low -- they exist only to escape a
#' nearby false basin, so a start that does not converge quickly is abandoned
#' cheaply rather than burning the full budget against the penalty wall.
#'
#' @keywords internal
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

#' Maximized log-likelihood under the constraint joint P_med = pnorm(qstar).
#'
#' Returns `NA_real_` when no start reaches a feasible fit; callers treat that
#' as a failed profile, never as a statistical rejection. The constraint
#' `delta * S / sqrt(2 sum(b^2 Vm) + 2 Vy) = qstar`, `S = sum(a*b)`, is solved
#' exactly for one path: the mediator `k` with the largest fitted `|b|` has
#' `a_k = (S_target - sum_{j != k} a_j b_j) / b_k`, where
#' `S_target = qstar * sqrt(2 sum(b^2 Vm) + 2 Vy) / delta`. The optimizer works over
#' `(a_j for j != k, log Vm_1..k, b_1..k, log Vy)` (3k coords) with intercepts / direct
#' effect / covariates OLS-profiled. There is no penalty wall and no special case at
#' `qstar = 0` (`S_target = 0`), so the profile is smooth through the null, for any
#' treatment contrast. Pinning the path with the largest `|b|` keeps `b_k` away from zero
#' near the optimum; a start with `|b_k|` below `1e-9` is infeasible.
#'
#' @keywords internal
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

#' Maximized log-likelihood under the constraint sum(a*b) = ie0 (parallel).
#'
#' Pins the last b-path via `b_k = (ie0 - sum_{j<k} a_j b_j) / a_k`; Vy is free
#' (MLE = SSE_Y / n). Optimizes over `(a_1..k, log Vm_1..k, b_1..k-1)`. Because
#' the b_k = .../a_k substitution makes the profile multimodal away from the
#' point estimate, warm-starts from two basins (as the single-mediator IE fit).
#'
#' @keywords internal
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

#' Outward scan offsets: `linear` steps of `step`, then steps that double.
#'
#' The doubling bounds the number of constrained fits to about
#' `linear + log2(range / step)` however small `step` is, so a profile that never crosses
#' (a weakly identified fit) cannot run for `range / step` iterations. A crossing found in
#' the doubling zone is bracketed by a wider interval, which `uniroot()` then refines.
#'
#' @keywords internal
.mbco_scan_offsets <- function(step, range, linear = 8L) {
  offsets <- step * seq_len(linear)
  width <- step
  while (utils::tail(offsets, 1L) < range) {
    width <- width * 2
    offsets <- c(offsets, utils::tail(offsets, 1L) + width)
  }
  offsets
}

#' Likelihood-ratio inversion for the parallel MBCO interval, with failure handling.
#'
#' Walks outward from `est` in steps of `step` until `excess` (the LR statistic
#' minus the cutoff) turns positive, then refines the crossing with `uniroot`.
#' Unlike `.mbco_invert()`, an `NA` from `excess` (a failed constrained fit) is
#' never read as a rejection: that endpoint is `NA` with status
#' `"profile_failure"`. A refined root is accepted only when the statistic is
#' a sign change across it and `|excess(root)|` is at most half of the smaller
#' neighbor value (`"root_check_failed"` otherwise), so a jump discontinuity or an
#' endpoint set by the optimizer instead of the likelihood ratio cannot pass.
#' When any endpoint fails both bounds are `NA`. An endpoint at the domain edge
#' has status `"truncated"`.
#'
#' @return A list with `bounds` (named `lower`, `upper`), `endpoint_status`,
#'   `status` (`"ok"`, `"truncated"` or `"failed"`) and `verified`.
#' @keywords internal
.mbco_invert_checked <- function(est, excess, domain, step, check_tol = 1e-2) {
  lo <- domain[1]
  hi <- domain[2]
  offsets <- .mbco_scan_offsets(step, hi - lo)
  eps <- step / 10
  endpoint <- function(dir) {
    inner <- est
    for (off in offsets) {
      outer <- min(max(est + dir * off, lo), hi)
      v <- excess(outer)
      if (!is.finite(v)) return(list(value = NA_real_, status = "profile_failure"))
      # A bracket wider than one step (the doubling zone) is probed at interior points whether or
      # not its outer endpoint is positive, so a rejection region that lies strictly inside it is
      # found and the first sign change is the one that is refined. This narrows the bracket; it
      # cannot rule out a positive island narrower than the probe spacing, so it assumes the
      # profile does not oscillate between probes (it is smooth, and single-peaked in practice).
      lo_b <- inner
      hi_b <- outer
      found <- v > 0
      if (abs(outer - inner) > 1.5 * step) {
        prev <- inner
        for (pt in inner + (outer - inner) * seq_len(8L) / 9) {
          vv <- excess(pt)
          # A failed interior fit blanks the endpoint, including an interval the old scan never
          # probed (outer endpoint not positive, or clamped at the domain edge).
          if (!is.finite(vv)) return(list(value = NA_real_, status = "profile_failure"))
          if (vv > 0) {
            hi_b <- pt
            found <- TRUE
            break
          }
          prev <- pt
        }
        lo_b <- prev
      }
      if (found) {
        ur <- tryCatch(
          stats::uniroot(excess, sort(c(lo_b, hi_b)), tol = step / 100),
          error = function(e) NULL
        )
        if (is.null(ur) || !is.finite(ur$root)) {
          return(list(value = NA_real_, status = "profile_failure"))
        }
        root <- ur$root
        v_in <- excess(root - dir * eps)
        v_out <- excess(root + dir * eps)
        if (!all(is.finite(c(ur$f.root, v_in, v_out)))) {
          return(list(value = NA_real_, status = "root_check_failed"))
        }
        # A genuine crossing changes sign across the root and sits near zero
        # relative to its neighbors; a jump discontinuity has |f(root)| as large
        # as the values on either side.
        crossing <- v_in <= check_tol && v_out >= -check_tol &&
          abs(ur$f.root) <= 0.5 * min(abs(v_in), abs(v_out))
        if (!crossing) return(list(value = NA_real_, status = "root_check_failed"))
        return(list(value = root, status = "root"))
      }
      inner <- outer
      if (outer <= lo || outer >= hi) return(list(value = outer, status = "truncated"))
    }
    list(value = outer, status = "truncated")
  }
  low <- endpoint(-1)
  up <- endpoint(+1)
  endpoint_status <- c(lower = low$status, upper = up$status)
  ok <- !any(endpoint_status %in% c("profile_failure", "root_check_failed"))
  # A failed endpoint blanks the whole interval: a half interval is not reported.
  list(
    bounds = if (ok) c(lower = low$value, upper = up$value)
             else c(lower = NA_real_, upper = NA_real_),
    endpoint_status = endpoint_status,
    status = if (!ok) "failed" else if (any(endpoint_status == "truncated")) "truncated" else "ok",
    verified = ok && all(endpoint_status == "root")
  )
}

#' MBCO confidence interval for parallel joint P_med (Gaussian).
#'
#' Deterministic likelihood-ratio inversion (Tofighi & Kelley, 2020) for the
#' joint parallel estimand and for the total indirect effect `sum(a*b)`, reusing
#' the generic `.mbco_invert` engine. Gaussian outcome and mediators only.
#'
#' @keywords internal
.pmed_parallel_mbco <- function(extract, x_ref, x_value, ci_level = 0.95, ...) {
  prep <- .mbco_prep_parallel(extract, x_ref, x_value)

  a <- prep$a_hat
  b <- prep$b_hat
  delta <- prep$delta
  s_hat <- sum(a * b)
  dhat <- delta * s_hat / sqrt(2 * sum(b^2 * prep$Vm_hat) + 2 * prep$Vy_hat)
  est <- as.numeric(stats::pnorm(dhat))
  ie_est <- s_hat

  crit <- stats::qchisq(ci_level, df = 1)
  # A failed constrained fit is not statistical rejection: it returns NA, and
  # the verified inversion then withholds the interval instead of reporting an
  # endpoint that the optimizer, not the likelihood ratio, determined.
  excess_pmed <- function(ps) {
    ps <- min(max(ps, 1e-5), 1 - 1e-5)
    ll0 <- .mbco_ll_constrained_pmed_parallel(prep, stats::qnorm(ps))
    if (is.na(ll0)) {
      return(NA_real_)
    }
    -2 * (ll0 - prep$ll_free) - crit
  }
  # The outward step is 0.01 on the P_med scale, or one delta-method SD of P_med when that is
  # smaller (the doubling scan keeps a tiny step cheap): with a small treatment contrast the whole interval is narrower than 0.01, and a
  # fixed step would probe targets far outside the likelihood's support and withhold it.
  den_hat <- sqrt(2 * sum(b^2 * prep$Vm_hat) + 2 * prep$Vy_hat)
  sd_p <- stats::dnorm(stats::qnorm(est)) * abs(delta) * prep$sd_ie / den_hat
  pmed_step <- if (is.finite(sd_p) && sd_p > 0) min(0.01, max(sd_p, 1e-12)) else 0.01
  pmed_scan <- .mbco_invert_checked(est, excess_pmed,
    domain = c(1e-4, 1 - 1e-4), step = pmed_step)
  ci <- pmed_scan$bounds

  if (is.finite(prep$sd_ie) && prep$sd_ie > 0) {
    excess_ie <- function(ie0) {
      ll0 <- .mbco_ll_constrained_ie_parallel(prep, ie0)
      if (is.na(ll0)) {
        return(NA_real_)
      }
      -2 * (ll0 - prep$ll_free) - crit
    }
    # Coarser than the single-mediator step: it only needs to bracket the
    # crossing (uniroot refines to step/100), and each constrained fit here is
    # a multistart optimization, so fewer outward steps is a large saving.
    ie_scan <- .mbco_invert_checked(
      ie_est, excess_ie,
      domain = c(ie_est - 12 * prep$sd_ie, ie_est + 12 * prep$sd_ie),
      step = prep$sd_ie / 6
    )
    ie_ci <- ie_scan$bounds
  } else {
    ie_ci <- c(lower = NA_real_, upper = NA_real_)
    ie_scan <- list(status = "failed", verified = FALSE)
  }

  PmedResult(
    estimate = est,
    ci_lower = unname(ci["lower"]),
    ci_upper = unname(ci["upper"]),
    ci_level = ci_level,
    method = "mbco",
    n_boot = NA_integer_,
    boot_estimates = numeric(0),
    ie_estimate = ie_est,
    ie_ci_lower = unname(ie_ci["lower"]),
    ie_ci_upper = unname(ie_ci["upper"]),
    ie_boot_estimates = numeric(0),
    x_ref = x_ref,
    x_value = x_value,
    source_extract = extract,
    # converged tracks the P_med interval only; the IE interval is reported
    # separately and may be NA on a degenerate design.
    converged = isTRUE(pmed_scan$verified),
    diagnostics = list(pmed = pmed_scan, ie = ie_scan)
  )
}
