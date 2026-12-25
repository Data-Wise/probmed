#' MBCO limits of the indirect effect from the likelihood region (#248)
#'
#' With the variances and nuisance terms profiled out, -2 times the log likelihood ratio is
#' `n * (log1p((x - u)^2) + log1p((y - v)^2))` for the paths `x` and `y` in units of `sqrt(n)` times their
#' maximum-likelihood standard errors, with estimates `u` and `v`. It rises along every ray from the estimate, so the
#' accepted indirect effects are one interval. For a target `p = x * y` other than 0 the smallest ratio is
#' at a real root of a quartic (van Giersbergen, 2014); for 0 it is at `x = 0` or `y = 0`. Each limit
#' is the only root on its side.
#' @keywords internal
.ie_result <- function(bounds = NULL, reason = NA_character_) {
  ok <- !is.null(bounds) && all(is.finite(bounds))
  if (!ok) bounds <- c(lower = NA_real_, upper = NA_real_)
  st <- if (ok) "ok" else "failed"
  list(bounds = bounds, endpoint_status = c(lower = if (ok) "root" else "failed", upper = if (ok) "root" else "failed"),
       status = st, verified = ok, components = matrix(if (ok) bounds else numeric(0), ncol = 2L, dimnames = list(NULL, c("lower", "upper"))), reason = reason)
}

#' @rdname dot-ie_result
#' @keywords internal
.ie_lr_min <- function(p, u, v, n) {
  if (p == 0) return(n * log1p(min(u^2, v^2)))
  h <- c(p^2 * (1 + u^2), -2 * p * v * (1 + u^2) - 2 * u * p^2, NA, -2 * p * v - 2 * u * (1 + v^2), 1 + v^2)
  s <- sqrt(abs(p))
  q <- c(-2 * h[1L], -h[2L] * s, 0, h[4L] * s^3, 2 * h[5L] * s^4)
  x <- Re(polyroot(q / max(abs(q)))) * s
  x <- x[x != 0] # any real x is feasible, so a poor root cannot lower the ratio below its minimum
  n * min(log1p((x - u)^2) + log1p((p / x - v)^2))
}

#' @rdname dot-ie_result
#' @keywords internal
.mbco_ie_limits <- function(prep, crit) {
  .ie_try({
    n <- prep$n
    sa <- sqrt(n * prep$Vm_hat / prep$quad_m[[3L]])
    sb <- sqrt(n * prep$Vy_hat / prep$quad_y[[3L]])
    if (!all(is.finite(c(sa, sb))) || min(sa, sb) <= 0) return(.ie_result(reason = "an unidentified path"))
    u <- prep$a_hat / sa
    v <- prep$b_hat / sb
    # First way: the root of the profiled ratio on each side of the estimate.
    l <- expm1(crit / n)
    half <- sqrt(l + l^2 / 4) * sqrt(u^2 + v^2 + 1) * (1 + 1e-8)
    root <- vapply(c(-1, 1), function(d) {
      h <- stats::uniroot(function(h) .ie_lr_min(u * v + d * h, u, v, n) - crit, c(0, half), tol = 1e-14 * half, maxiter = 500L)$root
      d * h
    }, numeric(1))
    # Second way: the largest and smallest product over the accepted region.
    top <- sqrt(l)
    edge <- vapply(c(-1, 1), function(d) {
      f <- function(t) {
        y <- top * sin(t)
        d * y * v + abs(u + y) * sqrt(pmax(expm1(crit / n - log1p(y^2)), 0))
      }
      t <- seq(-pi / 2, pi / 2, length.out = 801L)
      z <- f(t)
      i <- which(z >= c(-Inf, z[-801L]) & z >= c(z[-1L], -Inf))
      d * max(vapply(i, function(k) stats::optimize(f, t[c(max(k - 1L, 1L), min(k + 1L, 801L))], maximum = TRUE, tol = 1e-10)$objective, 1), z)
    }, numeric(1))
    if (max(abs(root - edge)) > 1e-6 * diff(root)) return(.ie_result(reason = "two calculations of the limits disagree"))
    .ie_result(stats::setNames(sa * sb * (u * v + root), c("lower", "upper")))
  })
}

#' @rdname dot-ie_result
#' @keywords internal
.ie_try <- function(expr) {
  tryCatch(expr, error = function(e) .ie_result(reason = paste0("numerical failure (", conditionMessage(e), ")")))
}
