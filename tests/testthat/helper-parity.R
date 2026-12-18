# Helpers for the parity gate (tests/testthat/test-parity-gate.R):
#   - parity_closed_form        -- exact Gaussian single-mediator P_med
#   - parity_standin_params     -- known parameters of the stand-in data
#   - parity_generate_standin   -- seeded stand-in for the Imagery experiment
#   - parity_binary_reference   -- exact integral reference for a binary outcome
#   - parity_suff_stats         -- sufficient statistics of the Gaussian MBCO problem
#   - parity_mbco_profile       -- independent profile log-likelihood at P_med = p
#   - parity_mbco_interval      -- independent MBCO limits (optim, not nloptr)
#   - parity_imagery_constants  -- hard-coded Imagery summary statistics
#
# Everything here is independent of probmed's own code: the references use only
# base R and stats. A reference that called probmed would only prove
# reproducibility; these prove accuracy.

#' Exact P_med for a single-mediator Gaussian model.
#'
#' P_med = pnorm(a * b * delta / sqrt(2 * (b^2 * sigma_m^2 + sigma_y^2))).
#' Treatment is held fixed in the outcome model, so c' cancels. `sigma_m` and
#' `sigma_y` are the residual SDs; the caller chooses the convention (OLS
#' divisor n - p, as in `sigma(lm)`, or ML divisor n).
parity_closed_form <- function(a, b, sigma_m, sigma_y, delta = 1) {
  stats::pnorm(a * b * delta / sqrt(2 * (b^2 * sigma_m^2 + sigma_y^2)))
}

#' Hard-coded Imagery (RMediation::memory_exp) summary statistics.
#'
#' Fitted constants and sums of squares from lm(imagery ~ x) and
#' lm(recall ~ x + imagery), recorded as numbers only (no data rows are
#' vendored; memory_exp comes from the GPL package RMediation). `sxx` is the
#' sum of squares of the 0/1 treatment about its mean, n1 * n0 / n.
parity_imagery_constants <- function() {
  list(
    n = 369L,
    a = 3.64017867638416,
    b = 0.582674853568446,
    c_prime = 0.0452930303921399,
    sse_m = 2002.70012930528,
    sse_y = 3129.72876115882,
    sxx = 92.2168021680217,
    sigma_m_ols = 2.33601125451340,
    sigma_y_ols = 2.92423861519131
  )
}

#' Known parameters of the stand-in generator.
#'
#' Chosen near the Imagery fit (a 3.64, b 0.58, c' 0.045, residual SDs 2.34 and
#' 2.92, n = 369, 188 treated and 181 control). The mediator and outcome are
#' Gaussian here, whereas the real ones are counts, so the stand-in is a
#' parameter-matched Gaussian model, not a copy of the data.
parity_standin_params <- function() {
  list(
    n0 = 181L, n1 = 188L,
    i_m = 3.8, a = 3.64, sigma_m = 2.34,
    i_y = 8.74, c_prime = 0.045, b = 0.58, sigma_y = 2.92
  )
}

#' Exact P_med of the stand-in's data-generating model (known truth).
parity_standin_truth <- function(p = parity_standin_params()) {
  parity_closed_form(p$a, p$b, p$sigma_m, p$sigma_y)
}

#' Generate the stand-in data: x (0/1), mediator `m`, outcome `y`, and the
#' dichotomized outcome `y_high` (1 if y is at or above the sample median).
parity_generate_standin <- function(seed = 2026, p = parity_standin_params()) {
  set.seed(seed)
  x <- rep(c(0, 1), c(p$n0, p$n1))
  m <- p$i_m + p$a * x + stats::rnorm(length(x), sd = p$sigma_m)
  y <- p$i_y + p$c_prime * x + p$b * m + stats::rnorm(length(x), sd = p$sigma_y)
  d <- data.frame(x = x, m = m, y = y)
  d$y_high <- as.numeric(d$y >= stats::median(d$y))
  d
}

#' Fitted constants of the Gaussian models, with the OLS residual SD.
parity_fit_gaussian <- function(d) {
  fm <- stats::lm(m ~ x, data = d)
  fy <- stats::lm(y ~ x + m, data = d)
  list(
    a = unname(stats::coef(fm)["x"]), b = unname(stats::coef(fy)["m"]),
    sigma_m = stats::sigma(fm), sigma_y = stats::sigma(fy)
  )
}

#' Exact reference P_med for a Gaussian mediator and a logistic outcome.
#'
#' P_med = 0.5 + 0.5 * (R1 - R0), R_j = integral of expit(eta_y(x = 1, m))
#' against the Gaussian mediator density of arm j. Treatment is held at 1 in the
#' outcome model for both risks; only the mediator distribution moves from
#' control (arm 0) to treated (arm 1). `fit_m` is an lm, `fit_y` a binomial glm
#' with terms x and m.
parity_binary_reference <- function(fit_m, fit_y) {
  cm <- stats::coef(fit_m)
  cy <- stats::coef(fit_y)
  sd_m <- stats::sigma(fit_m)
  risk <- function(arm) {
    mu <- cm[["(Intercept)"]] + cm[["x"]] * arm
    f <- function(m) {
      stats::plogis(cy[["(Intercept)"]] + cy[["x"]] + cy[["m"]] * m) *
        stats::dnorm(m, mu, sd_m)
    }
    stats::integrate(f, mu - 12 * sd_m, mu + 12 * sd_m,
      rel.tol = 1e-12, subdivisions = 1000L
    )$value
  }
  0.5 + 0.5 * (risk(1) - risk(0))
}

#' Sufficient statistics of the Gaussian MBCO problem for a 0/1 treatment.
#'
#' With intercepts and the direct effect profiled out, the M-equation SSE as a
#' function of a is sse_m + (a - a_hat)^2 * sxx, and the Y-equation SSE as a
#' function of b is sse_y + (b - b_hat)^2 * sse_m (the mediator partialled on
#' the intercept and treatment has sum of squares sse_m).
parity_suff_stats <- function(d) {
  fm <- stats::lm(m ~ x, data = d)
  fy <- stats::lm(y ~ x + m, data = d)
  list(
    n = nrow(d),
    a = unname(stats::coef(fm)["x"]), b = unname(stats::coef(fy)["m"]),
    sse_m = sum(stats::residuals(fm)^2), sse_y = sum(stats::residuals(fy)^2),
    sxx = sum((d$x - mean(d$x))^2)
  )
}

#' Sufficient statistics of the Gaussian MBCO problem with covariates.
#'
#' `formula_m` and `formula_y` may hold any covariate terms (factors, `poly()`,
#' interactions); they are expanded with stats::model.matrix, never by probmed.
#' By Frisch-Waugh, sxx is the sum of squares of the treatment column after
#' partialling the other M-equation columns, and smm that of the mediator after
#' partialling the other Y-equation columns (smm equals sse_m only when the two
#' equations share their covariates).
parity_suff_stats_cov <- function(d, formula_m, formula_y, x = "x", m = "m") {
  fm <- stats::lm(formula_m, data = d)
  fy <- stats::lm(formula_y, data = d)
  Dm <- stats::model.matrix(fm)
  Dy <- stats::model.matrix(fy)
  resid_ss <- function(y, D) sum(stats::lm.fit(D, y)$residuals^2)
  list(
    n = nrow(d),
    a = unname(stats::coef(fm)[x]), b = unname(stats::coef(fy)[m]),
    sse_m = sum(stats::residuals(fm)^2), sse_y = sum(stats::residuals(fy)^2),
    sxx = resid_ss(Dm[, x], Dm[, colnames(Dm) != x, drop = FALSE]),
    smm = resid_ss(Dy[, m], Dy[, colnames(Dy) != m, drop = FALSE])
  )
}

#' Stand-in data with numeric, two-level and three-level factor covariates.
parity_generate_covariates <- function(seed = 7, n = 300) {
  set.seed(seed)
  x <- stats::rbinom(n, 1, 0.5)
  z <- stats::rnorm(n)
  g2 <- factor(sample(c("u", "v"), n, replace = TRUE))
  g3 <- factor(sample(c("A", "B", "C"), n, replace = TRUE))
  m <- 0.7 * x + 0.25 * z + 0.4 * (g2 == "v") + 0.3 * (g3 == "B") -
    0.3 * (g3 == "C") + stats::rnorm(n)
  y <- 0.5 * m + 0.2 * x + 0.15 * z + 0.3 * (g2 == "v") + 0.4 * (g3 == "B") +
    stats::rnorm(n)
  data.frame(x = x, m = m, y = y, z = z, g2 = g2, g3 = g3)
}

#' Same statistics from the hard-coded Imagery constants.
parity_suff_stats_imagery <- function() {
  k <- parity_imagery_constants()
  k[c("n", "a", "b", "sse_m", "sse_y", "sxx")]
}

#' Free (unconstrained) joint log-likelihood from sufficient statistics.
parity_mbco_ll_free <- function(s) {
  -s$n / 2 * (log(2 * pi * s$sse_m / s$n) + 1) -
    s$n / 2 * (log(2 * pi * s$sse_y / s$n) + 1)
}

#' Independent profile log-likelihood at P_med = p (delta = 1).
#'
#' Solver differs from probmed's (nloptr SBPLX on a reduced problem): the
#' constraint pnorm(a b / sqrt(2 (b^2 vm + vy))) = p is solved for vy, so
#' vy = S - b^2 vm with S = a^2 b^2 / (2 qnorm(p)^2). The inner problem in vm
#' is one-dimensional (stats::optimize); the outer problem in (log|a|, log|b|)
#' uses stats::optim (BFGS, several starts), for both admissible sign branches.
#' The sign of a*b must equal the sign of qnorm(p).
parity_mbco_profile <- function(s, p) {
  q <- stats::qnorm(p)
  if (abs(q) < 1e-6) stop("parity_mbco_profile: p too close to 0.5", call. = FALSE)
  n <- s$n
  # Mediator sum of squares left after partialling the Y-equation regressors;
  # equals sse_m when the two equations share their covariates.
  smm <- if (is.null(s$smm)) s$sse_m else s$smm
  branch <- function(sa) {
    sb <- sign(q) * sa
    nll <- function(par) {
      a <- sa * exp(par[1])
      b <- sb * exp(par[2])
      big_s <- a^2 * b^2 / (2 * q^2)
      # Steps outside any plausible range are rejected, not evaluated.
      if (!is.finite(big_s) || big_s < 1e-300 || max(abs(par)) > 8) return(1e100)
      vm_max <- big_s / b^2
      sse_m <- s$sse_m + (a - s$a)^2 * s$sxx
      sse_y <- s$sse_y + (b - s$b)^2 * smm
      inner <- function(w) {
        vm <- w * vm_max
        vy <- big_s - b^2 * vm
        val <- -(-n / 2 * log(2 * pi * vm) - sse_m / (2 * vm) -
          n / 2 * log(2 * pi * vy) - sse_y / (2 * vy))
        if (is.finite(val)) val else 1e100
      }
      # w in (0, 1); coarse grid then optimize, to be safe against a flat edge.
      grid <- seq(0.001, 0.999, length.out = 200)
      w0 <- grid[which.min(vapply(grid, inner, numeric(1)))]
      lo <- max(w0 - 0.01, 1e-9)
      hi <- min(w0 + 0.01, 1 - 1e-9)
      stats::optimize(inner, c(lo, hi), tol = 1e-12)$objective
    }
    starts <- list(
      log(abs(c(s$a, s$b))),
      log(abs(c(s$a, s$b))) + c(0.2, -0.2),
      log(abs(c(s$a, s$b))) + c(-0.2, 0.2),
      log(abs(c(s$a, s$b))) + c(0.5, 0.5)
    )
    vals <- vapply(starts, function(st) {
      fit <- stats::optim(st, nll,
        method = "BFGS",
        control = list(reltol = 1e-14, maxit = 500L)
      )
      # Polish with Nelder-Mead from the BFGS solution.
      fit2 <- stats::optim(fit$par, nll,
        method = "Nelder-Mead",
        control = list(reltol = 1e-15, maxit = 2000L)
      )
      -min(fit$value, fit2$value)
    }, numeric(1))
    max(vals)
  }
  max(branch(1), branch(-1))
}

#' Independent MBCO interval for P_med from sufficient statistics.
#'
#' Inverts the profile likelihood-ratio statistic against qchisq(level, 1) with
#' stats::uniroot, stepping outward from the ML point estimate. Returns
#' c(lower, upper).
parity_mbco_interval <- function(s, level = 0.95) {
  crit <- stats::qchisq(level, df = 1)
  ll_free <- parity_mbco_ll_free(s)
  excess <- function(p) 2 * (ll_free - parity_mbco_profile(s, p)) - crit
  # ML point estimate (divisor n), the centre of the LR inversion.
  vm <- s$sse_m / s$n
  vy <- s$sse_y / s$n
  est <- stats::pnorm(s$a * s$b / sqrt(2 * (s$b^2 * vm + vy)))
  edge <- function(dir) {
    inner <- est
    for (k in seq_len(200L)) {
      outer <- min(max(est + dir * 0.01 * k, 1e-4), 1 - 1e-4)
      if (excess(outer) > 0) {
        return(stats::uniroot(excess, sort(c(inner, outer)), tol = 1e-10)$root)
      }
      inner <- outer
    }
    NA_real_
  }
  c(lower = edge(-1), upper = edge(1))
}

#' Standard error of an empirical quantile of an i.i.d. sample: the
#' asymptotic formula sqrt(p (1 - p) / n) / f(q), with f(q) the Gaussian-kernel
#' density estimate (stats::density) at the sample quantile. This is not the
#' Maritz-Jarrett estimator, which weights the order statistics.
parity_quantile_se <- function(x, prob) {
  q <- stats::quantile(x, prob, names = FALSE)
  f <- stats::approxfun(stats::density(x, n = 4096L))(q)
  sqrt(prob * (1 - prob) / length(x)) / f
}
