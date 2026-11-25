# Deterministic quadrature for widths in the unit-Gaussian product experiment.
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 0L || identical(args, "27"))
larger <- identical(args, "27")
window <- if (larger) 0.27 else 0.21
origin_target <- if (larger) 0.955 else 0.97
outer_radius <- stats::qnorm(0.975)
inner_radius <- stats::qnorm(stats::pnorm(window) - sqrt((if (larger) 17 else 11) / 400) / 2)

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

product_interval <- function(x, y, radius) {
  s <- (x + y) / sqrt(2)
  w <- (x - y) / sqrt(2)
  cbind(lower = -max_product(w, s, radius), upper = max_product(s, w, radius))
}

width <- function(interval) interval[, "upper"] - interval[, "lower"]

sign_truncated <- function(x, y, interval) {
  active <- abs(x) > inner_radius & abs(y) > inner_radius &
    abs(x) <= window & abs(y) <= window
  same_sign <- x * y > 0
  cut <- (abs(x) - inner_radius) * (abs(y) - inner_radius)
  interval[active & same_sign, "lower"] <- cut[active & same_sign]
  interval[active & !same_sign, "upper"] <- -cut[active & !same_sign]
  interval
}

band_probability <- function(u, lower, upper) {
  stats::pnorm(upper - u) - stats::pnorm(lower - u) +
    stats::pnorm(-lower - u) - stats::pnorm(-upper - u)
}

quadrature <- function(off_diagonal) {
  order <- length(off_diagonal) + 1L
  jacobi <- matrix(0, order, order)
  i <- seq_len(order - 1L)
  jacobi[cbind(i, i + 1L)] <- off_diagonal
  node <- eigen(jacobi + t(jacobi), symmetric = TRUE)
  list(x = node$values, weight = node$vectors[1L, ]^2)
}

compare_truncation <- function(u, v, uniform, baseline) {
  band_width <- window - inner_radius
  positives <- inner_radius + band_width * (1 + uniform$x) / 2
  values <- c(-positives, positives)
  weights <- rep(uniform$weight, 2L) * band_width
  grid <- expand.grid(x = values, y = values)
  mass <- as.vector(outer(weights, weights)) *
    stats::dnorm(grid$x - u) * stats::dnorm(grid$y - v)
  activation <- band_probability(u, inner_radius, window) *
    band_probability(v, inner_radius, window)
  stopifnot(abs(sum(mass) - activation) < 1e-12)
  original <- product_interval(grid$x, grid$y, outer_radius)
  adjusted <- sign_truncated(grid$x, grid$y, original)
  old_width <- width(original)
  new_width <- width(adjusted)
  stopifnot(all(new_width >= old_width / 2 - 1e-12))
  savings <- sum(mass * (old_width - new_width))
  c(trim_activation = activation, trim_old_active = sum(mass * old_width) / activation,
    trim_new_active = sum(mass * new_width) / activation, trim_mean = baseline - savings,
    trim_reduction_pct = 100 * savings / baseline)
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
  old_inside <- sum(w_inside * width(product_interval(inside$x, inside$y, outer_radius)))
  new_inside <- sum(w_inside * width(product_interval(inside$x, inside$y, inner_radius)))
  baseline <- sum(as.vector(outer(normal$weight, normal$weight)) *
    width(product_interval(full$x, full$y, outer_radius)))
  c(activation = activation, old_inside = old_inside / activation,
    new_inside = new_inside / activation, old_mean = baseline,
    new_mean = baseline - old_inside + new_inside,
    mean_reduction_pct = 100 * (old_inside - new_inside) / baseline,
    compare_truncation(u, v, uniform, baseline))
}

stopifnot(abs(width(product_interval(0, 0, outer_radius)) - outer_radius^2) < 1e-12)
edges <- c(-2, -window, -0.1, -inner_radius, 0, inner_radius, 0.1, window, 2)
fixtures <- expand.grid(x = edges, y = edges)
x <- fixtures$x
y <- fixtures$y
original <- product_interval(x, y, outer_radius)
small <- original
inside <- abs(x) <= window & abs(y) <= window
small[inside, ] <- product_interval(x[inside], y[inside], inner_radius)
adjusted <- sign_truncated(x, y, original)
reflected <- sign_truncated(-x, y, product_interval(-x, y, outer_radius))
swapped <- sign_truncated(y, x, product_interval(y, x, outer_radius))
excludes_zero <- adjusted[, "lower"] > 0 | adjusted[, "upper"] < 0
stopifnot(all(adjusted[, "lower"] >= original[, "lower"]),
          all(adjusted[, "upper"] <= original[, "upper"]),
          all(adjusted[, "lower"] <= small[, "lower"] + 1e-12),
          all(adjusted[, "upper"] >= small[, "upper"] - 1e-12),
          all(adjusted[, "lower"] < x * y & x * y < adjusted[, "upper"]),
          all(width(adjusted) >= width(original) / 2 - 1e-12),
          max(abs(reflected + adjusted[, 2:1])) < 1e-12,
          max(abs(swapped - adjusted)) < 1e-12,
          all(excludes_zero == ((inside & abs(x) > inner_radius & abs(y) > inner_radius) |
                               (!inside & abs(x) > outer_radius & abs(y) > outer_radius))))
stopifnot(abs(1 - 0.05^2 - band_probability(0, inner_radius, window)^2 - origin_target) < 1e-12)

means <- rbind(c(0, 0), c(0.25, 0.25), c(0.5, 0.5), c(1, 0.5), c(2, 0))
run <- function(size) t(apply(means, 1L, function(p) compare(p[1L], p[2L], size)))
coarse <- run(64)
fine <- run(96)
stopifnot(max(abs(coarse[, "mean_reduction_pct"] - fine[, "mean_reduction_pct"])) < 0.005,
          max(abs(coarse[, "trim_reduction_pct"] - fine[, "trim_reduction_pct"])) < 0.005)
if (!larger) print(cbind(means, fine[, 1:6]), digits = 7)
print(cbind(means, fine[, 7:11]), digits = 7)
cat("Checked 81 endpoint fixtures, exact origin formula, and two quadrature orders.\n")
