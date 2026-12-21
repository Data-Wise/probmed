# Independent MBCO P_med interval: full-dimensional constrained fit (no profiling).
# Mirrors the standalone prototype's Approach-A and supports one covariate C1.
# Model: M ~ 1 + X (+ C1); Y ~ 1 + X + M (+ C1). delta = 1.

.oracle_ll_free <- function(data, covs) {
  fm <- stats::lm(stats::reformulate(c("X", covs), "M"), data)
  fy <- stats::lm(stats::reformulate(c("X", "M", covs), "Y"), data)
  as.numeric(stats::logLik(fm)) + as.numeric(stats::logLik(fy))
}

.oracle_ll_constrained <- function(data, qstar, a_sign, covs) {
  n <- nrow(data)
  Xc <- if (length(covs)) as.matrix(data[, covs, drop = FALSE]) else NULL
  ll_joint <- function(i_m, a, gm, Vm, i_y, cp, b, gy, Vy) {
    mu_m <- i_m + a * data$X + (if (is.null(Xc)) 0 else Xc %*% gm)
    mu_y <- i_y + cp * data$X + b * data$M + (if (is.null(Xc)) 0 else Xc %*% gy)
    sum(stats::dnorm(data$M, mu_m, sqrt(Vm), log = TRUE)) +
      sum(stats::dnorm(data$Y, mu_y, sqrt(Vy), log = TRUE))
  }
  if (abs(qstar) < 1e-8) {
    fm <- stats::lm(stats::reformulate(c("X", covs), "M"), data)
    fy <- stats::lm(stats::reformulate(c("X", covs), "Y"), data)
    return(as.numeric(stats::logLik(fm)) + as.numeric(stats::logLik(fy)))
  }
  fm <- stats::lm(stats::reformulate(c("X", covs), "M"), data)
  fy <- stats::lm(stats::reformulate(c("X", "M", covs), "Y"), data)
  k <- length(covs)
  sb <- sign(qstar) * a_sign
  st <- c(
    stats::coef(fm)[1], stats::coef(fm)["X"],
    if (k) stats::coef(fm)[covs] else numeric(0), log(stats::sigma(fm)^2),
    stats::coef(fy)[1], stats::coef(fy)["X"],
    log(abs(stats::coef(fy)["M"]) + 1e-3),
    if (k) stats::coef(fy)[covs] else numeric(0)
  )
  nll <- function(p) {
    i <- 1
    i_m <- p[i]
    i <- i + 1
    a <- p[i]
    i <- i + 1
    gm <- if (k) p[i:(i + k - 1)] else numeric(0)
    i <- i + k
    Vm <- exp(p[i])
    i <- i + 1
    i_y <- p[i]
    i <- i + 1
    cp <- p[i]
    i <- i + 1
    b <- sb * exp(p[i])
    i <- i + 1
    gy <- if (k) p[i:(i + k - 1)] else numeric(0)
    Vy <- a^2 * b^2 / (2 * qstar^2) - b^2 * Vm # delta fixed at 1
    if (!is.finite(Vy) || Vy <= 1e-8) {
      return(1e10)
    }
    -ll_joint(i_m, a, gm, Vm, i_y, cp, b, gy, Vy)
  }
  o <- try(
    stats::optim(unname(st), nll,
      method = "Nelder-Mead",
      control = list(maxit = 6000, reltol = 1e-11)
    ),
    silent = TRUE
  )
  if (inherits(o, "try-error") || o$value >= 1e9) {
    return(NA_real_)
  }
  -o$value
}

oracle_mbco_ci <- function(data, level = 0.95, covs = character(0)) {
  fm <- stats::lm(stats::reformulate(c("X", covs), "M"), data)
  fy <- stats::lm(stats::reformulate(c("X", "M", covs), "Y"), data)
  a <- stats::coef(fm)["X"]
  b <- stats::coef(fy)["M"]
  # The free Gaussian likelihood uses ML SSE/n variances, so its point
  # functional must use the same convention rather than residual-df scales.
  Vm <- mean(stats::residuals(fm)^2)
  Vy <- mean(stats::residuals(fy)^2)
  est <- as.numeric(stats::pnorm(a * b / sqrt(2 * (b^2 * Vm + Vy))))
  a_sign <- sign(as.numeric(a))
  if (a_sign == 0) a_sign <- 1
  ll1 <- .oracle_ll_free(data, covs)
  crit <- stats::qchisq(level, df = 1)
  excess <- function(ps) {
    ps <- min(max(ps, 1e-5), 1 - 1e-5)
    ll0 <- .oracle_ll_constrained(data, stats::qnorm(ps), a_sign, covs)
    if (is.na(ll0)) {
      return(crit + 1e3)
    }
    -2 * (ll0 - ll1) - crit
  }
  endpoint <- function(dir) {
    inner <- est
    for (k in seq_len(200)) {
      outer <- min(max(est + dir * 0.01 * k, 1e-4), 1 - 1e-4)
      if (excess(outer) > 0) {
        return(tryCatch(stats::uniroot(excess, sort(c(inner, outer)), tol = 1e-4)$root,
          error = function(e) NA_real_
        ))
      }
      inner <- outer
      if (outer <= 1e-4 || outer >= 1 - 1e-4) {
        return(outer)
      }
    }
    outer
  }
  c(estimate = est, lower = endpoint(-1), upper = endpoint(+1))
}

# ---- X:M interaction oracle (#192 slice 3, spec test 4) ----------------------
# Independent of probmed: raw parameters, no centering, built from lm() and the
# raw data only. Model: M ~ 1 + X; Y ~ 1 + X + M + X:M. P_med at held level h
# and contrast delta is Phi(a delta theta / sqrt(2 (theta^2 Vm + Vy))) with
# theta = b + d h. Under P_med = p, Vy = (a delta theta / qnorm(p))^2 / 2 -
# theta^2 Vm. The intercepts and c' are profiled by OLS (the residual sums of
# squares below are exact quadratics in a and in (b, d)); (a, log Vm, b, d)
# are optimized from four starts (the fitted values; b = -d h; b + d h near 0;
# -a), each by Nelder-Mead and then BOBYQA. A single Nelder-Mead or BFGS start
# misses the cutoff by up to 0.074 and can land in the wrong basin.
oracle_xm_setup <- function(data) {
  fm <- stats::lm(M ~ X, data)
  fy <- stats::lm(Y ~ X + M + X:M, data)
  z <- cbind(1, data$X)
  res <- function(v) qr.resid(qr(z), v)
  r_m <- data$M - mean(data$M)
  r_x <- data$X - mean(data$X)
  r_y <- res(data$Y)
  r_mm <- res(data$M)
  r_xm <- res(data$X * data$M)
  list(
    n = nrow(data),
    ll_free = as.numeric(stats::logLik(fm)) + as.numeric(stats::logLik(fy)),
    a = unname(stats::coef(fm)["X"]), b = unname(stats::coef(fy)["M"]),
    d = unname(stats::coef(fy)["X:M"]),
    log_vm = log(mean(stats::residuals(fm)^2)),
    sse_m = function(a) sum((r_m - a * r_x)^2),
    sse_y = function(b, d) sum((r_y - b * r_mm - d * r_xm)^2)
  )
}

oracle_xm_lr <- function(o, p, h, delta) {
  q <- stats::qnorm(p)
  n <- o$n
  gll <- function(sse, v) -n / 2 * log(2 * pi * v) - sse / (2 * v)
  nll <- function(par) {
    a <- par[1]
    vm <- exp(par[2])
    b <- par[3]
    d <- par[4]
    th <- b + d * h
    vy <- (a * delta * th / q)^2 / 2 - th^2 * vm
    if (!is.finite(vy) || vy <= 1e-10 || sign(a * delta * th) != sign(q)) return(1e10)
    -(gll(o$sse_m(a), vm) + gll(o$sse_y(b, d), vy))
  }
  starts <- list(
    c(o$a, o$log_vm, o$b, o$d),
    c(o$a, o$log_vm, -o$d * h, o$d),
    c(o$a, o$log_vm, o$b, -o$b / h + 0.01 * sign(q)),
    c(-o$a, o$log_vm, o$b, o$d)
  )
  vals <- vapply(starts, function(s) {
    if (!all(is.finite(s))) return(Inf)
    r <- stats::optim(s, nll, method = "Nelder-Mead",
                      control = list(maxit = 20000, reltol = 1e-15))
    r2 <- nloptr::nloptr(r$par, nll, opts = list(
      algorithm = "NLOPT_LN_BOBYQA", xtol_rel = 1e-14, ftol_abs = 1e-12,
      maxeval = 1e5))
    min(r$value, r2$objective)
  }, numeric(1))
  -2 * (-min(vals) - o$ll_free)
}
