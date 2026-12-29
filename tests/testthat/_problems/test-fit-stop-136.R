# Extracted from test-fit-stop.R:136

# prequel ----------------------------------------------------------------------
fs_data <- function(seed, n = 300) {
  set.seed(seed)
  z <- round(stats::rnorm(n) * 1024) / 1024
  z2 <- stats::rnorm(n)
  X <- stats::rnorm(n) + 0.7 * z2
  M <- 0.5 * X + z2 + stats::rnorm(n)
  lp <- 0.4 * M + 0.2 * X + z2
  # t1 and t2 span what z and z2 span with the intercept. Condition number: about 3e15 (k = 1e-6), 3e13 (k = 1e-4).
  data.frame(X, M, Y = lp + stats::rnorm(n), YB = stats::rbinom(n, 1, stats::plogis(lp - mean(lp))), z, z2,
             t1 = 2^30 + z, bad = z + 1e-6 * z2, fine = z + 1e-4 * z2)
}
fs_run <- function(d, cov_m, cov_y, family_y = stats::gaussian(), method = "plugin", y = "Y", ...) {
  suppressWarnings(pmed(stats::reformulate(c("X", "M", cov_y), y), formula_m = stats::reformulate(c("X", cov_m), "M"),
                        data = d, treatment = "X", mediator = "M", family_y = family_y, method = method,
                        n_boot = 100, seed = 1, ...))
}

# test -------------------------------------------------------------------------
d <- fs_data(1)
d$rare <- c(1, rep(0, nrow(d) - 1))
expect_s7_class(fs_run(d, c("z", "rare"), c("z", "rare")), PmedResult)
big <- transform(d, X = 2000 + X, M = 300 + M)
r <- pmed(Y ~ X * M + z, formula_m = M ~ X + z, data = big, treatment = "X", mediator = "M", method = "plugin",
            x_ref = 2000, x_value = 2001)
expect_s7_class(r, PmedResult)
r <- pmed(Y ~ 0 + X + M, formula_m = M ~ 0 + X, data = d, treatment = "X", mediator = "M", method = "plugin")
