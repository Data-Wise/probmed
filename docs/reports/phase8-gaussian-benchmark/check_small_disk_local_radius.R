# Deterministic integration screen only; no simulation or model fitting.
sink("/dev/null")
source("check_test_family.R")
sink()

outer <- 0.30
extra_origin <- function(inner) {
  density <- function(x) {
    ymax <- sqrt(pmax(0, outer^2 - x^2))
    stats::dnorm(x) * (stats::pnorm(ymax) - stats::pnorm(inner))
  }
  if (inner >= outer / sqrt(2)) return(0)
  4 * stats::integrate(
    density, inner, sqrt(outer^2 - inner^2),
    rel.tol = 1e-11, abs.tol = 1e-14
  )$value
}
inner <- stats::uniroot(
  function(r) extra_origin(r) - 0.0275,
  c(0, outer / sqrt(2)), tol = 1e-12
)$root
cat(sprintf("outer radius=%.12f inner radius=%.12f\n", outer, inner))
cat(sprintf("origin coverage=%.12f\n", 1 - 0.0025 - extra_origin(inner)))

targets <- 10^seq(-4, 2, length.out = 13)
factors <- c(1, 1.05, 1.2, 1.5, 2, 3, 5, 10, 20)
grid <- expand.grid(target = targets, factor = factors)
grid$u <- sqrt(grid$target) * grid$factor
grid$v <- grid$target / grid$u
grid$coverage <- NA_real_
for (i in seq_len(nrow(grid))) {
  theta <- grid$target[i]
  u <- grid$u[i]
  v <- grid$v[i]
  grid$coverage[i] <- tryCatch({
    outside <- acceptance(theta, u, v, chi1, outer^2,
                          tolerance = 1e-8, mesh = 0.35)
    inside <- acceptance(theta, u, v, inner^2, 0,
                         tolerance = 1e-8, mesh = 0.35) -
      acceptance(theta, u, v, inner^2, outer^2,
                 tolerance = 1e-8, mesh = 0.35)
    outside + inside
  }, error = function(e) NA_real_)
}
ok <- is.finite(grid$coverage)
cat(sprintf("contour integrations: %d completed, %d errors\n",
            sum(ok), sum(!ok)))
if (any(!ok)) print(grid[!ok, ], row.names = FALSE)
cat(sprintf("minimum completed contour coverage: %.12f\n",
            min(grid$coverage[ok])))
print(grid[order(grid$coverage)[seq_len(10)], ], row.names = FALSE,
      digits = 12)

axis_extra <- function(u) {
  density <- function(x) {
    ymax <- sqrt(pmax(0, outer^2 - x^2))
    (stats::dnorm(x - u) + stats::dnorm(x + u)) *
      (stats::pnorm(ymax) - stats::pnorm(inner))
  }
  2 * stats::integrate(
    density, inner, sqrt(outer^2 - inner^2),
    rel.tol = 1e-10, abs.tol = 1e-13
  )$value
}
u_axis <- seq(0, 12, by = 0.02)
lr_tail <- stats::pnorm(-sqrt(chi1) - u_axis) +
  stats::pnorm(u_axis - sqrt(chi1))
axis_coverage <- 1 - lr_tail * chi1_tail(chi1) -
  vapply(u_axis, axis_extra, numeric(1))
axis_min <- which.min(axis_coverage)
cat(sprintf("minimum completed axis coverage: %.12f at u=%.2f\n",
            axis_coverage[axis_min], u_axis[axis_min]))

theta <- 0.25
u <- v <- 0.5
coverage <- acceptance(theta, u, v, chi1, outer^2,
                       tolerance = 1e-10, mesh = 0.3) +
  acceptance(theta, u, v, inner^2, 0,
             tolerance = 1e-10, mesh = 0.3) -
  acceptance(theta, u, v, inner^2, outer^2,
             tolerance = 1e-10, mesh = 0.3)
cat(sprintf("coverage at theta=0.25, mu=(0.5,0.5): %.12f\n", coverage))
