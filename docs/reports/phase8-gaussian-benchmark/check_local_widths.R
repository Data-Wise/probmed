# Deterministic quadrature for widths in the unit-Gaussian product experiment.
window <- 0.21
outer_radius <- stats::qnorm(0.975)
inner_radius <- stats::qnorm(stats::pnorm(window) - sqrt(11 / 400) / 2)

# After a 45-degree rotation the product is (s^2 - w^2)/2. For fixed
# w = w0 + radius * t, choose the largest |s|. The resulting objective
# is concave in t on [-1, 1]. Its derivative determines the maximizer.
max_product <- function(s, w, radius) {
  lo <- rep(-1, length(s))
  hi <- rep(1, length(s))
  for (i in seq_len(45L)) {
    t <- (lo + hi) / 2
    derivative <- -abs(s) * t / sqrt(1 - t^2) - 2 * radius * t - w
    lo <- ifelse(derivative > 0, t, lo)
    hi <- ifelse(derivative > 0, hi, t)
  }
  t <- (lo + hi) / 2
  ((abs(s) + radius * sqrt(1 - t^2))^2 - (w + radius * t)^2) / 2
}

width <- function(x, y, radius) {
  s <- (x + y) / sqrt(2)
  w <- (x - y) / sqrt(2)
  max_product(s, w, radius) + max_product(w, s, radius)
}

quadrature <- function(off_diagonal) {
  order <- length(off_diagonal) + 1L
  jacobi <- matrix(0, order, order)
  i <- seq_len(order - 1L)
  jacobi[cbind(i, i + 1L)] <- off_diagonal
  node <- eigen(jacobi + t(jacobi), symmetric = TRUE)
  list(x = node$values, weight = node$vectors[1L, ]^2)
}

compare <- function(u, v, order) {
  i <- seq_len(order - 1L)
  normal <- quadrature(sqrt(i))
  uniform <- quadrature(i / sqrt(4 * i^2 - 1))
  full <- expand.grid(x = normal$x + u, y = normal$x + v)
  inside <- expand.grid(x = window * uniform$x, y = window * uniform$x)
  w_inside <- as.vector(outer(uniform$weight, uniform$weight)) * (2 * window)^2 *
    stats::dnorm(inside$x - u) * stats::dnorm(inside$y - v)
  activation <- (stats::pnorm(window - u) - stats::pnorm(-window - u)) *
    (stats::pnorm(window - v) - stats::pnorm(-window - v))
  stopifnot(abs(sum(w_inside) - activation) < 1e-12)
  old_inside <- sum(w_inside * width(inside$x, inside$y, outer_radius))
  new_inside <- sum(w_inside * width(inside$x, inside$y, inner_radius))
  baseline <- sum(as.vector(outer(normal$weight, normal$weight)) *
    width(full$x, full$y, outer_radius))
  c(activation = activation, old_inside = old_inside / activation,
    new_inside = new_inside / activation, old_mean = baseline,
    new_mean = baseline - old_inside + new_inside,
    mean_reduction_pct = 100 * (old_inside - new_inside) / baseline)
}

stopifnot(abs(width(0, 0, outer_radius) - outer_radius^2) < 1e-12)
means <- rbind(c(0, 0), c(0.25, 0.25), c(0.5, 0.5), c(1, 0.5), c(2, 0))
run <- function(size) t(apply(means, 1L, function(p) compare(p[1L], p[2L], size)))
coarse <- run(64)
fine <- run(96)
stopifnot(max(abs(coarse[, "mean_reduction_pct"] - fine[, "mean_reduction_pct"])) < 0.005)
print(cbind(means, fine), digits = 7)
