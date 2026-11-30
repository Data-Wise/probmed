# Deterministic integration checks; no simulation or model fitting.
sink("/dev/null")
source("check_test_family.R")
sink()

outer <- 0.52
inner <- 0.20
extra_origin <- function() {
  density <- function(x) {
    ymax <- sqrt(pmax(0, outer^2 - x^2))
    stats::dnorm(x) * (stats::pnorm(ymax) - stats::pnorm(inner))
  }
  4 * stats::integrate(
    density, inner, sqrt(outer^2 - inner^2),
    rel.tol = 1e-12, abs.tol = 1e-14
  )$value
}

extra <- extra_origin()
cat(sprintf("origin added rejection: %.12f\n", extra))
cat(sprintf("origin coverage: %.12f\n", 1 - chi1_tail(chi1)^2 - extra))

theta <- 0.3136
u <- v <- 0.56
coverage <- acceptance(theta, u, v, chi1, outer^2,
                       tolerance = 1e-12, mesh = 0.2) +
  acceptance(theta, u, v, inner^2, 0,
             tolerance = 1e-12, mesh = 0.2) -
  acceptance(theta, u, v, inner^2, outer^2,
             tolerance = 1e-12, mesh = 0.2)
cat(sprintf("coverage quadrature at theta=%.4f, mean=(%.2f,%.2f): %.12f\n",
            theta, u, v, coverage))
