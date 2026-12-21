# Helpers for the treatment-by-mediator interaction tests (#192,
# tests/testthat/test-xm-interaction.R). Independent of probmed's own code.

# Common DGP (spec): X ~ N(0, 1), M = 0.5 X + e_M,
# Y = 0.3 X + 0.4 M + d X M + e_Y, sigma_M = sigma_Y = 1.
xm_dgp <- function(d = 0.4, n = 5000L, seed = 20201220L) {
  set.seed(seed)
  dat <- data.frame(X = stats::rnorm(n))
  dat$C <- stats::rnorm(n)
  dat$M <- 0.5 * dat$X + stats::rnorm(n)
  dat$Y <- 0.3 * dat$X + 0.4 * dat$M + d * dat$X * dat$M + stats::rnorm(n)
  dat
}

# Two contrasts: theta_M(-1) = 0 makes the truth at outcome_treatment = "x_ref" exactly
# 0.5 for contrast A, so B is added.
xm_contrasts <- list(A = c(x_ref = -1, x_value = 1), B = c(x_ref = 0, x_value = 2))

# Exact P_med(h): Phi(a (x_value - x_ref) theta / sqrt(2 (theta^2 sM^2 + sY^2)))
xm_closed_form <- function(a, b, d, h, delta, sigma_m = 1, sigma_y = 1) {
  theta <- b + d * h
  stats::pnorm(a * delta * theta / sqrt(2 * (theta^2 * sigma_m^2 + sigma_y^2)))
}

xm_held <- function(contrast, outcome_treatment) {
  if (identical(outcome_treatment, "x_value")) contrast[["x_value"]] else contrast[["x_ref"]]
}

# Fitted parameters of the raw lm fits, read independently of probmed.
xm_fit_parts <- function(dat) {
  fm <- stats::lm(M ~ X, dat)
  fy <- stats::lm(Y ~ X + M + X:M, dat)
  list(a = unname(stats::coef(fm)["X"]), b = unname(stats::coef(fy)["M"]),
       d = unname(stats::coef(fy)["X:M"]), sigma_m = stats::sigma(fm),
       sigma_y = stats::sigma(fy))
}

xm_pmed <- function(dat, contrast, outcome_treatment, formula_y = Y ~ X + M + X:M,
                    method = "plugin", ...) {
  pmed(formula_y, formula_m = M ~ X, data = dat, treatment = "X",
       mediator = "M", x_ref = contrast[["x_ref"]],
       x_value = contrast[["x_value"]], outcome_treatment = outcome_treatment, method = method, ...)
}

# A medfit InteractionMediationData for the common DGP (optionally with a covariate)
xm_extract <- function(dat = xm_dgp(n = 800L), formula_y = Y ~ X + M + X:M,
                       formula_m = M ~ X, ...) {
  medfit::extract_mediation(stats::lm(formula_m, dat), treatment = "X",
                            mediator = "M", model_y = stats::lm(formula_y, dat),
                            data = dat, ...)
}
