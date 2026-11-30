# Deterministic diagnostic only; not a uniform coverage certificate.
# Run from this directory with Rscript --vanilla.
source("check_test_family.R")

disk_radius <- sqrt(-2 * log(1 - 0.0275))
axis_u <- seq(0, 15, by = 0.005)
axis_tail <- stats::pnorm(-sqrt(chi1) - axis_u) +
  stats::pnorm(axis_u - sqrt(chi1))
axis_lr_reject <- axis_tail * chi1_tail(chi1)
axis_disk <- stats::pchisq(disk_radius^2, df = 2, ncp = axis_u^2)
axis_size <- axis_lr_reject + axis_disk

targets <- 10^seq(-4, 2, length.out = 13)
factors <- c(1, 1.05, 1.2, 1.5, 2, 3, 5, 10, 20)
cases <- expand.grid(target = targets, factor = factors)
cases$u <- sqrt(cases$target) * cases$factor
cases$v <- cases$target / cases$u
cases$coverage <- mapply(
  function(target, u, v) {
    acceptance(target, u, v, chi1, disk_radius^2,
               tolerance = 1e-10, mesh = 0.35)
  },
  cases$target, cases$u, cases$v
)

cat(sprintf("disk radius: %.12f\n", disk_radius))
cat(sprintf("origin rejection: %.12f\n", max(axis_size[1])))
cat(sprintf("max axis rejection on grid: %.12f at u=%.3f\n",
            max(axis_size), axis_u[which.max(axis_size)]))
cat(sprintf("min contour coverage on grid: %.12f\n", min(cases$coverage)))
print(cases[order(cases$coverage)[1:10], ], row.names = FALSE,
      digits = 10)
