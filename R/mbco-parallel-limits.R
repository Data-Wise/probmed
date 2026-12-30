# Limits of the parallel MBCO intervals (#248): the likelihood-ratio region is searched by branch and bound, and a limit
# is given only when a lower bound of the likelihood ratio rules out every value beyond it. Derivation, notation and
# section numbers: tasks/DERIVATION-parallel-mbco.md. Every function here starts with .pl_.
#
# M is an n x k matrix. designs_m[[j]] is the design of mediator equation j without the treatment, intercept first.
# design_y is the outcome design without the mediators: intercept, treatment, covariates.

# Bound on the rounding error of one least-squares fit, in standard errors of its coefficients (times a constant
# near 1): eps * columns * sqrt(n) * condition number of the centered, scaled design * length of the response /
# length of its residuals. D is the design without the intercept.
.pl_fit_error <- function(D, v) {
  center <- function(v) {
    v <- as.matrix(v)
    for (i in 1:2) v <- sweep(v, 2L, colMeans(v))
    v
  }
  D <- center(D)
  len <- sqrt(colSums(D^2))
  if (!all(is.finite(len)) || any(len == 0)) {
    return(Inf)
  }
  D <- sweep(D, 2L, len, "/")
  d <- svd(D, nu = 0L, nv = 0L)$d
  q <- qr(D, tol = 1e-14)
  v <- center(v)
  if (nrow(D) <= ncol(D) || d[ncol(D)] == 0) {
    return(Inf)
  }
  .Machine$double.eps * ncol(D) * sqrt(nrow(D)) * d[1L] / d[ncol(D)] * sqrt(sum(v^2) / sum(qr.resid(q, v)^2))
}

# ---- sufficient statistics, unit free (every residual sum of squares is 1) -------------------------------
.pl_reduce <- function(X, M, Y, designs_m, design_y, crit) {
  M <- as.matrix(M)
  n <- length(X)
  k <- ncol(M)
  bad <- function(code) list(code = code)
  if (!all(is.finite(X), is.finite(M), is.finite(Y), is.finite(design_y), is.finite(unlist(designs_m)))) {
    return(bad("data"))
  }
  # The first column of every design is the intercept: all columns are centered (twice, for a large offset).
  # lm() keeps every column (checked by the caller), so the centered design has full rank too.
  center <- function(v) {
    v <- as.matrix(v)
    for (i in 1:2) v <- sweep(v, 2L, colMeans(v))
    v
  }
  full <- TRUE
  project <- function(D) {
    if (ncol(D) < 2L) {
      return(center)
    }
    D <- center(D[, -1L, drop = FALSE])
    q <- qr(sweep(D, 2L, sqrt(colSums(D^2)), "/"), tol = 1e-7)
    if (q$rank < ncol(D)) full <<- FALSE
    function(v) {
      v <- center(v)
      qr.resid(q, qr.resid(q, v))
    }
  }
  rm <- lapply(designs_m, project)
  ry <- project(design_y)
  if (!full) {
    return(bad("dependent"))
  }
  x <- vapply(rm, function(f) drop(f(X)), numeric(n))
  size_x <- sqrt(max(colSums(x^2)))
  x_ok <- sqrt(colSums(x^2)) > pmax(1e-9 * sqrt(sum((X - mean(X))^2)), 1e-13 * sqrt(sum(X^2)))
  if (!all(is.finite(x_ok)) || !all(x_ok)) {
    return(bad("dependent"))
  }
  x <- x / size_x
  S <- colSums(x^2)
  m <- vapply(seq_len(k), function(j) drop(rm[[j]](M[, j])), numeric(n))
  a <- colSums(x * m) / S
  em <- m - sweep(x, 2L, a, "*")
  size_m <- sqrt(colSums(em^2))
  if (any(!(size_m / sqrt(n) > 1e-12 * apply(abs(M), 2L, max)))) {
    return(bad("no_residual"))
  }
  z <- ry(sweep(center(M), 2L, size_m, "/"))
  y <- drop(ry(Y)) # centered first: dividing a large offset loses digits
  qz <- qr(sweep(z, 2L, sqrt(colSums(z^2)), "/"), tol = 1e-8)
  if (!all(is.finite(z)) || qz$rank < k) {
    return(bad("dependent"))
  }
  qz <- qr(z, tol = 1e-14, LAPACK = FALSE)
  if (qz$rank < k) {
    return(bad("dependent"))
  }
  b <- qr.coef(qz, y)
  ey <- drop(qr.resid(qz, y))
  size_y <- sqrt(sum(ey^2))
  if (!(size_y / sqrt(n) > 1e-12 * max(abs(Y)))) {
    return(bad("no_residual"))
  }
  err <- vapply(seq_len(k), function(j) .pl_fit_error(cbind(X, designs_m[[j]][, -1L]), M[, j]), 0)
  err <- c(err, .pl_fit_error(cbind(design_y[, -1L], M), Y))
  if (!isTRUE(max(err) <= 1e-5 * min(1, sqrt(crit)))) {
    return(bad("dependent"))
  }
  # b = bhat + W v with |v|^2 the scaled increase of the outcome sum of squares
  W <- backsolve(qr.R(qz), diag(k))
  W <- W[order(qz$pivot), , drop = FALSE]
  list(
    code = NULL, fit_error = max(err), n = n, k = k,
    a = unname(a / size_m), b = unname(b / size_y), S = unname(S), W = W,
    size_x = size_x, size_m = size_m, size_y = size_y, x = x, em = em, z = z, ey = ey
  )
}

# ---- likelihood ratio / n and value of a full point (d, v, log Vm, log Vy) ---------------------------------
.pl_point <- function(st, th) {
  k <- st$k
  d <- th[1:k]
  v <- th[k + 1:k]
  l <- th[2 * k + 1:k]
  ly <- th[3 * k + 1]
  b <- st$b + drop(st$W %*% v)
  a <- st$a + d / sqrt(st$S)
  num <- sum(a * b)
  u <- sum(b^2 * exp(l)) + exp(ly)
  list(
    a = a, b = b, lr = sum(l + expm1(-l) + exp(-l) * d^2) + ly + expm1(-ly) + exp(-ly) * sum(v^2),
    num = num, u = u, value = if (st$pmed) num / sqrt(u) else num
  )
}

# Largest feasible multiple of `th` (the estimate is 0). Feasibility is checked, not assumed.
.pl_shrink <- function(st, th, L) {
  if (!all(is.finite(th))) {
    return(NULL)
  }
  f <- function(s) .pl_point(st, s * th)$lr - L
  if (f(1) <= 0 && f(1) > -1e-13 * L) {
    return(th)
  }
  hi <- 1
  for (i in 1:60) {
    if (isTRUE(f(hi) > 0)) break
    hi <- hi * 2
  }
  lo <- 0
  for (i in 1:60) {
    mid <- (lo + hi) / 2
    if (isTRUE(f(mid) <= 0)) lo <- mid else hi <- mid
  }
  lo * th
}

# Local improvement. Its result is used only after .pl_shrink() has made it feasible.
.pl_polish <- function(st, th, L) {
  k <- st$k
  r <- sqrt(L)
  unit <- sqrt(sum((st$b / sqrt(st$S))^2) + sum(crossprod(st$W, st$a)^2) + 1e-6 * sum(st$W^2) * r^2) * r
  if (st$pmed) unit <- min(unit, 1)
  if (!is.finite(unit) || unit <= 0) unit <- 1
  obj <- function(s) {
    p <- .pl_point(st, s * r)
    l <- s[2 * k + 1:k] * r
    ly <- s[3 * k + 1] * r
    gd <- p$b / sqrt(st$S)
    gv <- drop(crossprod(st$W, p$a))
    gl <- numeric(k)
    gy <- 0
    if (st$pmed) {
      e <- exp(l)
      h <- -p$num / (2 * p$u^1.5)
      gd <- gd / sqrt(p$u)
      gv <- gv / sqrt(p$u) + h * drop(crossprod(st$W, 2 * p$b * e))
      gl <- h * p$b^2 * e
      gy <- h * exp(ly)
    }
    list(objective = -p$value / unit, gradient = -c(gd, gv, gl, gy) * r / unit)
  }
  con <- function(s) {
    th <- s * r
    d <- th[1:k]
    v <- th[k + 1:k]
    l <- th[2 * k + 1:k]
    ly <- th[3 * k + 1]
    list(
      constraints = .pl_point(st, th)$lr / L - 1,
      jacobian = matrix(
        c(2 * exp(-l) * d, 2 * exp(-ly) * v, 1 - exp(-l) * (1 + d^2), 1 - exp(-ly) * (1 + sum(v^2))) * r / L,
        1L
      )
    )
  }
  for (i in 1:2) {
    o <- tryCatch(nloptr::nloptr(th / r, obj,
      eval_g_ineq = con, lb = rep(-8, 3 * k + 1), ub = rep(8, 3 * k + 1),
      opts = list(algorithm = "NLOPT_LD_SLSQP", xtol_rel = 1e-13, ftol_rel = 1e-15, maxeval = 400)
    ), error = function(e) NULL)
    if (is.null(o) || !all(is.finite(o$solution))) break
    new <- .pl_shrink(st, o$solution * r, L)
    if (is.null(new) || !isTRUE(.pl_point(st, new)$value > .pl_point(st, th)$value)) break
    th <- new
  }
  th
}

# ---- lower bound of LR/n over a cell, for points with value >= t (derivation.md, section 3) -----------------
# min over y in [ylo, yhi] of log y + q / y - 1 + g y: concave in q and in g. Returns value and minimizer.
.pl_inner_min <- function(q, g, rng) {
  h <- function(y) log(y) + q / y - 1 + g * y
  disc <- 1 + 4 * g * q
  y <- ifelse(disc >= 0, 2 * q / (1 + sqrt(pmax(disc, 0))), rng[2])
  y <- pmin(pmax(y, rng[1]), rng[2])
  v <- h(y)
  v2 <- h(rep(rng[2], length(y)))
  far <- v2 < v
  far <- far %in% TRUE
  y[far] <- rng[2]
  v[far] <- v2[far]
  list(v = v, y = y)
}

# Range of p = b^2 on a cell; the cell holds the range of z = b - bhat. x0, x1: the same minus bhat^2.
.pl_square_range <- function(st, lo, hi) {
  el <- st$b + lo
  eh <- st$b + hi
  xl <- lo * (2 * st$b + lo)
  xh <- hi * (2 * st$b + hi)
  in0 <- el < 0 & eh > 0
  list(
    p0 = ifelse(in0, 0, pmin(el^2, eh^2)), p1 = pmax(el^2, eh^2),
    x0 = ifelse(in0, -st$b^2, pmin(xl, xh)), x1 = pmax(xl, xh)
  )
}

# Multipliers `m`: nu >= 0 for the value; rho_j >= 0 for (b_j - lo_j)(b_j - hi_j) <= 0; s1, s0 >= 0 for
# q <= q1 and q >= q0; w1, w0 >= 0 for u <= u1 and u >= u0. Every m >= 0 gives a valid bound.
# A bound that cannot be computed (overflow) is no bound: -Inf. The search then keeps the last valid one.
.pl_cell_bound <- function(st, cell, t, m, eta) {
  tryCatch(.pl_cell_bound_try(st, cell, t, m, eta), error = function(e) list(value = -Inf, m = m, eta = eta))
}
.pl_cell_bound_try <- function(st, cell, t, m, eta) {
  k <- st$k
  rng <- st$rng
  nu <- m[1]
  rho <- m[1 + 1:k]
  sg <- m[k + 2:3]
  tau <- m[k + 4:5]
  if (!st$pmed) {
    kap <- 0
    e0 <- 1
  } # D = 1
  else if (t >= 0) { # secant of sqrt(u) on the cell's range of u
    s <- sqrt(cell$u)
    kap <- 1 / sum(s)
    e0 <- s[1] * s[2] / sum(s)
  } else {
    kap <- 1 / (2 * eta)
    e0 <- eta / 2
  } # any tangent of sqrt(u)
  cc <- nu * t * kap + tau[1] - tau[2]
  g <- cc - nu^2 / (4 * st$S)
  lo <- cell$lo
  hi <- cell$hi
  # x0, x1 are p0 - bhat^2 and p1 - bhat^2, formed without cancellation
  r <- .pl_square_range(st, lo, hi)
  p0 <- r$p0
  p1 <- r$p1
  x0 <- r$x0
  x1 <- r$x1
  dp <- pmax(x1 - x0, 1e-300)
  w <- .pl_inner_min(rep(1, 2L * k), c(g * p0, g * p1), rng)
  i0 <- 1:k
  i1 <- k + i0
  # Secant of a concave function: its slope lies between the end slopes. Clipping it there and taking the
  # smaller intercept keeps the line below the function when rounding spoils the slope of a narrow range.
  beta <- pmin(pmax((w$v[i1] - w$v[i0]) / dp, g * w$y[i1]), g * w$y[i0])
  alpha <- pmin(w$v[i0] - beta * x0, w$v[i1] - beta * x1) # line in p - bhat^2
  z <- .pl_inner_min(1 + cell$q, c(cc, cc), rng)
  dq <- max(cell$q[2] - cell$q[1], 1e-300)
  by <- min(max((z$v[2] - z$v[1]) / dq, 1 / z$y[2]), 1 / z$y[1])
  ay <- min(z$v - by * cell$q)
  # Quadratic in v, with b = bhat + z and z = W v. Everything is written in z, since terms in b itself cancel
  # when bhat is large compared with the cell.
  bq <- beta + rho
  lin <- 2 * beta * st$b - rho * (lo + hi) - nu * st$a
  byy <- by + sg[1] - sg[2]
  A <- crossprod(st$W, bq * st$W)
  A[st$dg] <- A[st$dg] + byy
  R <- tryCatch(chol.default(A), error = function(e) NULL)
  if (is.null(R)) {
    return(list(value = -Inf, m = m, eta = eta))
  }
  Ai <- chol2inv(R)
  gv <- drop(crossprod(st$W, lin))
  v <- -0.5 * drop(Ai %*% gv)
  Av <- drop(A %*% v)
  x <- drop(st$W %*% v)
  b <- st$b + x
  q <- sum(v^2)
  # The minimum is at least the value at v minus |gradient|^2 / (4 lambda_min), whatever the rounding in v.
  val <- sum(alpha) + sum(rho * lo * hi) + ay - sg[1] * cell$q[2] + sg[2] * cell$q[1] -
    tau[1] * cell$u[2] + tau[2] * cell$u[1] +
    nu * (t * e0 - st$ab) + sum(v * (Av + gv)) - sum((2 * Av + gv)^2) * sqrt(sum(Ai^2)) / 4
  # Allowance for rounding: 100 machine epsilons times the size of every term that was added
  ax <- drop(abs(st$W) %*% abs(v))
  size <- 3 * (k + 1) + sum(abs(w$v)) + sum(abs(beta) * (abs(x0) + abs(x1))) +
    sum(abs(cc) * p1 + nu^2 * p1 / (4 * st$S)) * rng[2] +
    sum(rho * pmax(abs(lo), abs(hi))^2) + sum(abs(z$v)) + (by + sum(sg)) * (q + cell$q[2]) + abs(cc) * rng[2] +
    sum(tau) * cell$u[2] * (tau[1] + tau[2] > 0) +
    nu * (abs(t) * (e0 + kap * (sum(p1) + 1) * rng[2]) + sum(abs(st$a * st$b))) +
    sum((abs(beta) + rho) * ax^2) + sum((2 * abs(beta * st$b) + rho * (abs(lo) + abs(hi)) + nu * abs(st$a)) * ax)
  # The same for forming and factoring A and the linear term, for every v of the cell
  # (|v|^2 <= q1), not only the minimizer
  size <- size + (sum((abs(beta) + rho) * st$w2) + by + sum(sg)) * cell$q[2] +
    sum((2 * abs(beta * st$b) + rho * (abs(lo) + abs(hi)) + nu * abs(st$a)) * sqrt(st$w2)) * sqrt(cell$q[2])
  val <- val - 100 * .Machine$double.eps * size
  if (!is.finite(val)) {
    return(list(value = -Inf, m = m, eta = eta))
  }
  p <- b^2
  xp <- x * (2 * st$b + x)
  fr <- (xp - x0) / dp
  fq <- (q - cell$q[1]) / dq
  # gradient and (negative) curvature of the bound in m: envelope theorem, constraints at the minimizer
  py0 <- p0 * w$y[i0]
  ey <- (p1 * w$y[i1] - py0) / dp
  py <- py0 + ey * (xp - x0)
  eq <- (z$y[2] - z$y[1]) / dq
  uu <- sum(py) + z$y[1] + eq * (q - cell$q[1])
  grad <- c(
    sum(py * (t * kap - nu / (2 * st$S))) + t * kap * (uu - sum(py)) + t * e0 - sum(st$a * b),
    (x - lo) * (x - hi), q - cell$q[2], cell$q[1] - q, uu - cell$u[2], cell$u[1] - uu
  )
  # A = V' diag(D m-part) V with V = rbind(W, I): columns of D are the derivatives of A in m
  dn <- t * kap - nu / (2 * st$S)
  one <- rep(1, k)
  nul <- numeric(k)
  D <- cbind(
    c(ey * dn, t * kap * eq * one), rbind(diag(k), matrix(0, k, k)), c(nul, one), c(nul, -one),
    c(ey, eq * one), -c(ey, eq * one)
  )
  lift <- c(b, v)
  liftx <- c(x, v)
  J <- crossprod(st$V, 2 * lift * D)
  J[, 1 + 1:k] <- crossprod(st$V, 2 * liftx * D[, 1 + 1:k])
  J[, 1] <- J[, 1] - drop(crossprod(st$W, st$a))
  J[, 1 + 1:k] <- J[, 1 + 1:k] - t(st$W * (lo + hi))
  G <- st$V %*% Ai %*% t(st$V)
  dG <- G[st$dv]
  H <- crossprod(J, Ai %*% J) / 2
  H[1, 1] <- H[1, 1] + sum(py / (2 * st$S))
  H2 <- crossprod(D, G^2 %*% D)
  H2[1, 1] <- H2[1, 1] + sum(ey * dG[1:k] / (2 * st$S))
  list(
    value = val, v = v, b = b, x = x, xp = xp, p = p, q = q, x0 = x0, x1 = x1,
    alpha = alpha, beta = beta, by = by, ay = ay,
    g = g, cc = cc, kap = kap, e0 = e0, grad = grad, H = H, m = m, eta = eta,
    ld = 2 * sum(log(R[st$dg])), grad2 = drop(dG %*% D), H2 = H2, D = D, Ri = backsolve(R, st$dk, transpose = TRUE)
  )
}

# Point that attains the relaxed minimum when every secant is replaced by the function itself
.pl_relaxed_point <- function(st, r) {
  ym <- .pl_inner_min(rep(1, st$k), r$g * r$p, st$rng)
  yy <- .pl_inner_min(1 + r$q, r$cc, st$rng)
  list(
    th = c(r$m[1] * r$b * ym$y / (2 * sqrt(st$S)), r$v, log(ym$y), log(yy$y)), om = ym$v, oy = yy$v,
    u = sum(r$p * ym$y) + yy$y
  )
}

# Ascent in the multipliers (the bound is concave in m). It affects speed only, never validity. The matrix A
# must stay positive definite, so a small multiple `mu` of log det A is added while climbing.
.pl_best_bound <- function(st, cell, t, m, eta, need, tries = 30L, patience = 3L) {
  k <- st$k
  nm <- length(m)
  cut <- c(1, k + 3:5)
  best <- r <- .pl_cell_bound(st, cell, t, m, eta)
  for (i in 1:12) {
    if (is.finite(r$value)) break
    m[cut] <- m[cut] / 2
    best <- r <- .pl_cell_bound(st, cell, t, m, eta)
  }
  if (!is.finite(r$value)) best <- r <- .pl_cell_bound(st, cell, t, c(m[1], numeric(nm - 1L)), eta)
  if (!is.finite(r$value)) best <- r <- .pl_cell_bound(st, cell, t, numeric(nm), eta)
  if (!is.finite(r$value)) {
    return(best)
  }
  # second start: multipliers that cost about a tenth of `need` over the widths of this cell
  m2 <- m
  wd <- cell$hi - cell$lo
  m2[1 + 1:k] <- pmax(m[1 + 1:k], 0.1 * need / k / wd^2)
  m2[k + 2] <- max(m[k + 2], 0.1 * need / (cell$q[2] - cell$q[1]))
  s <- .pl_cell_bound(st, cell, t, m2, r$eta)
  if (s$value > r$value) best <- r <- s
  slow <- 0L
  mf <- 0.1
  ridge <- 1e-8
  for (i in seq_len(tries)) {
    if (best$value > need) break
    if (st$pmed && t < 0) {
      tangent <- sqrt(max(.pl_relaxed_point(st, r)$u, 1e-300))
      s <- .pl_cell_bound(st, cell, t, r$m, min(max(tangent, sqrt(cell$u[1])), sqrt(cell$u[2])))
      if (s$value > r$value) r <- s
      if (r$value > best$value) best <- r
    }
    mu <- mf * (need - best$value) / k
    m <- r$m
    gr <- r$grad + mu * r$grad2
    H <- r$H + mu * r$H2
    if (!all(is.finite(c(gr, H)))) break
    free <- m > 0 | gr > 0
    if (!st$pmed) free[nm - 0:1] <- FALSE
    for (j in c(k + 2, k + 4)) {
      if (free[j] && free[j + 1]) { # the two ends of one range: move one of them
        drop1 <- if (m[j] > 0 || m[j + 1] > 0) j + (m[j] >= m[j + 1]) else j + (gr[j] >= gr[j + 1])
        free[drop1] <- FALSE
      }
    }
    step <- numeric(nm)
    for (j in seq_len(nm)) { # Newton step with the multipliers kept nonnegative
      f <- which(free)
      if (!length(f)) break
      h <- H[f, f, drop = FALSE]
      sc <- sqrt(pmax(h[cbind(seq_along(f), seq_along(f))], 1e-300))
      h <- h / outer(sc, sc)
      h[cbind(seq_along(f), seq_along(f))] <- 1 + ridge
      x <- tryCatch(solve.default(h, gr[f] / sc) / sc, error = function(e) gr[f] / sc^2)
      step[] <- 0
      step[f] <- x
      bad <- f[m[f] + x < 0 & m[f] <= 0]
      if (!length(bad)) break
      free[bad] <- FALSE
    }
    if (!all(is.finite(step))) break
    neg <- step < 0
    al <- 1
    if (any(neg)) al <- min(1, max(min(-m[neg] / step[neg]), 0.05)) # clip at the bound after a partial step
    # stay inside the region where A is positive definite (first-order step length to its border)
    B <- r$Ri %*% t(st$V)
    B <- B %*% (drop(r$D %*% step) * t(B))
    if (!all(is.finite(B))) break
    B <- eigen(B, symmetric = TRUE, only.values = TRUE)$values[k]
    if (B < 0) al <- min(al, -0.9 / B)
    new <- NULL
    merit <- r$value + mu * r$ld
    for (h in 1:10) {
      mm <- pmax(m + al * step, 0)
      for (j in c(k + 2, k + 4)) mm[j + 0:1] <- mm[j + 0:1] - min(mm[j + 0:1])
      s <- .pl_cell_bound(st, cell, t, mm, r$eta)
      if (is.finite(s$value) && s$value + mu * s$ld > merit) {
        new <- s
        break
      }
      al <- al / 3
    }
    ridge <- if (is.null(new) || h > 3L) min(100 * ridge, 1) else if (h == 1L) max(ridge / 10, 1e-9) else ridge
    if (is.null(new)) {
      if (mf < 1e-4) break
      mf <- mf / 10
      r <- best
      next
    }
    r <- new
    if (r$value > best$value) {
      best <- r
    } else {
      mf <- mf / 10
      r <- best
      if (mf < 1e-4) break
      next
    }
    slow <- if (new$value + mu * new$ld - merit < 0.03 * (need - best$value)) slow + 1L else 0L
    if (slow >= patience) break
  }
  best
}

# ---- one limit: the largest value on {LR <= crit}, certified ---------------------------------------------
.pl_certified_max <- function(st, crit, tol = 1e-5, max_cells = 3000L) {
  L <- crit / st$n
  k <- st$k
  # range of any variance ratio on the accepted set: roots of log y + 1/y - 1 = L (widened by rounding)
  f <- function(l) l + expm1(-l) - L
  low <- -1
  while (f(low) < 0) low <- 2 * low
  up <- 1
  while (f(up) < 0) up <- 2 * up
  bis <- function(o, i) {
    for (s in 1:80) {
      m <- (o + i) / 2
      if (f(m) > 0) o <- m else i <- m
    }
    o
  }
  st$rng <- exp(c(bis(low, 0), bis(up, 0))) * c(1 - 1e-14, 1 + 1e-14)
  qmax <- expm1(L) * (1 + 1e-12)
  st$L <- L
  st$dg <- cbind(1:k, 1:k)
  st$dk <- diag(k)
  st$dv <- cbind(1:(2 * k), 1:(2 * k))
  st$V <- rbind(st$W, diag(k))
  st$ab <- sum(st$a * st$b)
  st$w2 <- rowSums(st$W^2)
  half <- sqrt(rowSums(st$W^2) * qmax) * (1 + 1e-12)
  root <- list(lo = -half, hi = half, q = c(0, qmax))
  r <- .pl_square_range(st, root$lo, root$hi)
  root$u <- c((sum(r$p0) + 1) * st$rng[1] * (1 - 1e-12), (sum(r$p1) + 1) * st$rng[2] * (1 + 1e-12))
  est <- .pl_point(st, numeric(3 * k + 1))$value
  # first proposal: steepest direction, or the leading singular pair when the gradient vanishes
  sv <- svd(st$W / sqrt(st$S), nu = 1L, nv = 1L)
  r <- sqrt(L)
  g <- c(st$b / sqrt(st$S), crossprod(st$W, st$a))
  start <- g / max(sqrt(sum(g^2)), 1e-300) + 0.1 * c(sv$u, sv$v)
  best <- .pl_polish(st, .pl_shrink(st, c(0.5 * r * start / sqrt(sum(start^2)), numeric(k + 1)), L), L)
  top <- .pl_point(st, best)$value
  if (!isTRUE(top > est)) {
    return(list(code = "no_proposal", cells = 0L))
  }
  eps <- tol * (top - est)
  need <- L * (1 + 1e-9)
  target <- top + eps
  b1 <- .pl_best_bound(st, root, target, c(2 * L / (top - est), numeric(k + 4)), sqrt(.pl_point(st, best)$u), need)
  root_b <- if (is.null(b1$m)) list(m = c(2 * L / (top - est), numeric(k + 4)), eta = 1) else b1
  cells <- list(list(c = root, b = b1, t = target))
  low_b <- b1$value
  done <- 1L
  polished <- 0L
  repeat {
    if (!length(cells)) break
    i <- which.min(low_b)
    cur <- cells[[i]]
    cells[[i]] <- NULL
    low_b <- low_b[-i]
    if (cur$b$value > need) next
    if (cur$t != target) { # the target rose since this bound was computed
      cur$t <- target
      cur$b <- .pl_best_bound(st, cur$c, target, cur$b$m, cur$b$eta, need, 80L, 8L)
      if (cur$b$value > need) next
    }
    if (done >= max_cells) {
      return(list(code = "search_limit", cells = done))
    }
    b <- cur$b
    cl <- cur$c
    if (!is.finite(b$value)) { # no convex relaxation found: cut the widest b range
      j <- which.max((cl$hi - cl$lo) / half)
      kids <- .pl_cut_b(cl, j, (cl$lo[j] + cl$hi[j]) / 2)
    } else {
      rp <- .pl_relaxed_point(st, b)
      cand <- .pl_shrink(st, rp$th, L)
      if (!is.null(cand)) {
        val <- .pl_point(st, cand)$value
        if (isTRUE(val > top + 0.5 * eps) || polished < 3L) {
          polished <- polished + 1L
          cand <- .pl_polish(st, cand, L)
          val <- .pl_point(st, cand)$value
          if (isTRUE(val > top)) {
            best <- cand
            top <- val
            if (top + 0.5 * eps > target) target <- top + eps
          }
        }
      }
      # split where the relaxation loses most
      in_p <- b$xp > b$x0 & b$xp < b$x1
      m <- b$m
      q <- cl$q
      u <- cl$u
      loss_u <- if (!st$pmed || rp$u <= u[1] || rp$u >= u[2]) {
        0
      } else {
        m[k + 4] * (u[2] - rp$u) + m[k + 5] * (rp$u - u[1]) +
          abs(m[1] * target * (sqrt(rp$u) - b$e0 - b$kap * rp$u))
      }
      loss <- c(
        ifelse(in_p, rp$om - (b$alpha + b$beta * b$xp), 0), m[1 + 1:k] * pmax((b$x - cl$lo) * (cl$hi - b$x), 0),
        if (b$q > q[1] && b$q < q[2]) {
          rp$oy - (b$ay + b$by * b$q) + m[k + 2] * (q[2] - b$q) + m[k + 3] * (b$q - q[1])
        } else {
          0
        },
        loss_u
      )
      w <- which.max(loss)
      at <- function(x, lo, hi) min(max(x, lo + 0.2 * (hi - lo)), hi - 0.2 * (hi - lo))
      if (!(loss[w] > 0.02 * (need - b$value))) { # the losses do not explain the gap: cut the widest range
        rel_u <- if (st$pmed) diff(log(cl$u)) / diff(log(root$u)) else 0
        rel <- c((cl$hi - cl$lo) / (2 * half), diff(cl$q) / qmax, rel_u)
        w <- which.max(rel)
        w <- k + w
        x <- if (w <= 2 * k) (cl$lo[w - k] + cl$hi[w - k]) / 2 else if (w == 2 * k + 1) mean(cl$q) else sqrt(prod(cl$u))
      } else {
        x <- if (w <= k) b$xp[w] else if (w <= 2 * k) b$x[w - k] else if (w == 2 * k + 1) b$q else rp$u
      }
      if (w <= k) {
        kids <- .pl_cut_p(cl, w, at(x, b$x0[w], b$x1[w]), st$b[w])
      } else if (w <= 2 * k) {
        kids <- .pl_cut_b(cl, w - k, at(x, cl$lo[w - k], cl$hi[w - k]))
      } else if (w == 2 * k + 1) {
        x <- at(x, cl$q[1], cl$q[2])
        kids <- list(cl, cl)
        kids[[1]]$q[2] <- x
        kids[[2]]$q[1] <- x
      } else {
        x <- exp(at(log(x), log(cl$u[1]), log(cl$u[2])))
        kids <- list(cl, cl)
        kids[[1]]$u[2] <- x
        kids[[2]]$u[1] <- x
      }
    }
    for (kid in kids) {
      if (st$pmed) { # u = sum b_j^2 y_j + y_y also follows from the ranges of b
        r <- .pl_square_range(st, kid$lo, kid$hi)
        kid$u <- c(
          max(kid$u[1], (sum(r$p0) + 1) * st$rng[1] * (1 - 1e-12)),
          min(kid$u[2], (sum(r$p1) + 1) * st$rng[2] * (1 + 1e-12))
        )
        if (!all(is.finite(kid$u))) stop("overflow in the range of the variance")
        if (kid$u[1] >= kid$u[2]) next
      }
      done <- done + 1L
      m0 <- if (is.null(b$m)) root_b$m else b$m
      eta0 <- if (is.null(b$eta)) root_b$eta else b$eta
      nb <- .pl_best_bound(st, kid, target, m0, eta0, need)
      if (!(nb$value > need)) {
        cells[[length(cells) + 1L]] <- list(c = kid, b = nb, t = target)
        low_b <- c(low_b, nb$value)
      }
    }
  }
  list(value = top, est = est, bound = target, point = best, code = NULL, cells = done)
}
.pl_cut_b <- function(cl, j, x) {
  k <- list(cl, cl)
  k[[1]]$hi[j] <- x
  k[[2]]$lo[j] <- x
  k
}
.pl_cut_p <- function(cl, j, x, b0) { # split b_j^2 at b0^2 + x, in terms of z = b_j - b0: one, two or three intervals
  lo <- cl$lo[j]
  hi <- cl$hi[j]
  s <- sqrt(max(b0^2 + x, 0))
  out <- list()
  near <- x / (abs(b0) + s)
  far <- -2 * abs(b0) - near # z at |b_j| = s, on the side of b0 and across 0
  if (!is.finite(near)) {
    near <- s
    far <- -s
  }
  e <- if (b0 >= 0) c(far, near) else c(-near, -far)
  for (r in list(c(lo, min(hi, e[1])), c(max(lo, e[1]), min(hi, e[2])), c(max(lo, e[2]), hi))) {
    if (r[1] < r[2]) {
      z <- cl
      z$lo[j] <- r[1]
      z$hi[j] <- r[2]
      out[[length(out) + 1L]] <- z
    }
  }
  out
}

# The model as lm() fits it: original columns in the package's order (intercept, treatment, mediators,
# covariates). `full` is FALSE when lm() drops a column. In the package the fits exist already and `lr` is
# .mbco_parallel_ll().
.pl_lm_view <- function(X, M, Y, designs_m, design_y) {
  n <- length(X)
  k <- ncol(M)
  sse <- function(q, v) sum(qr.resid(q, v)^2)
  fm <- lapply(seq_len(k), function(j) stats::lm.fit(cbind(designs_m[[j]][, 1L], X, designs_m[[j]][, -1L]), M[, j]))
  fy <- stats::lm.fit(cbind(design_y[, 1:2], M, design_y[, -(1:2)]), Y)
  fits <- c(fm, list(fy))
  if (!all(vapply(fits, function(f) f$rank == length(f$coefficients), NA))) {
    return(list(full = FALSE))
  }
  se <- function(f, i) sqrt(diag(chol2inv(f$qr$qr[1:f$rank, 1:f$rank, drop = FALSE]))[i] * mean(f$residuals^2))
  qm <- lapply(designs_m, qr)
  qy <- qr(design_y)
  v <- vapply(fits, function(f) mean(f$residuals^2), 0)
  list(
    full = TRUE, a = vapply(fm, function(f) f$coefficients[[2L]], 0), b = unname(fy$coefficients[2L + 1:k]),
    se = c(vapply(fm, se, 0, 2L), se(fy, 2L + 1:k)), v = v,
    lr = function(a, b, Vm, Vy) {
      s <- c(vapply(seq_len(k), function(j) sse(qm[[j]], M[, j] - a[j] * X), 0), sse(qy, Y - drop(M %*% b)))
      n * sum(log(c(Vm, Vy) / v) + s / n / c(Vm, Vy) - 1)
    }
  )
}

# Doubles below about 2.2e-308 have a fixed spacing of 2^-1074.
.pl_spacing <- function(v) max(.Machine$double.eps * max(abs(v)), 2^-1074)

# Exponent e such that v * 2^-e has centered values of size 1 to 2. Scaling by a power of 2 is exact, and squares of
# the scaled values neither underflow nor overflow.
.pl_exponent <- function(v) {
  m <- max(abs(v - mean(v)))
  if (!is.finite(m) || m == 0) 0 else max(min(floor(log2(m)), 1000), -1000)
}
.pl_scale_columns <- function(D) {
  D[] <- vapply(seq_len(ncol(D)), function(i) D[, i] * 2^-.pl_exponent(D[, i]), numeric(nrow(D)))
  D
}

.pl_reasons <- c(
  search_limit = "the search for the limits did not finish within its step limit",
  dependent = "the predictors are too nearly dependent for accurate limits",
  no_residual = "a mediator or the outcome has no residual variance beyond rounding error",
  precision = "the interval is too narrow, or too close to 0 or 1, for the precision of the computer",
  size = "a variable or the contrast has values that are too large or too small",
  unconfirmed = "the original data did not confirm the limits",
  no_proposal = "no accepted value beyond the estimate was found",
  data = "the data have missing or infinite values",
  internal = "internal error"
)

.pl_limits <- function(X, M, Y, designs_m, design_y, contrast = NULL, level = 0.95, max_cells = 3000L) {
  # The order of the columns that the search relies on. A violation is a fault of the caller, not of the data.
  column <- function(D, i) if (ncol(D) >= i) as.numeric(D[, i])
  ones <- rep(1, length(X))
  ordered <- all(vapply(c(designs_m, list(design_y)), function(D) identical(column(D, 1L), ones), NA)) &&
    identical(column(design_y, 2L), as.numeric(X))
  if (!ordered) stop("The designs must start with the intercept and, for the outcome, the treatment.", call. = FALSE)
  tryCatch(
    .pl_limits_try(X, M, Y, designs_m, design_y, contrast, level, max_cells),
    error = function(e) .pl_result("internal", detail = conditionMessage(e))
  )
}

.pl_result <- function(code = NULL, bounds = NULL, cells = NA_integer_, detail = NULL, points = NULL, error = NULL) {
  ok <- is.null(code)
  if (!ok) bounds <- c(NA_real_, NA_real_)
  bounds <- stats::setNames(bounds, c("lower", "upper"))
  end <- if (ok) "root" else "failed"
  reason <- if (ok) NA_character_ else paste(c(.pl_reasons[[code]], detail), collapse = ": ")
  list(
    bounds = bounds, endpoint_status = c(lower = end, upper = end), status = if (ok) "ok" else "failed", verified = ok,
    components = matrix(if (ok) bounds else numeric(0), ncol = 2L, dimnames = list(NULL, c("lower", "upper"))),
    reason = reason, code = if (ok) NA_character_ else code, cells = cells, certified = TRUE,
    points = points, error = error
  )
}

# What a result keeps: the points and errors are for tests.
.pl_public <- function(r) r[setdiff(names(r), c("points", "error"))]

.pl_limits_try <- function(X, M, Y, designs_m, design_y, contrast, level, max_cells) {
  X <- as.numeric(X)
  Y <- as.numeric(Y)
  M <- unname(as.matrix(M))
  storage.mode(M) <- "double"
  designs_m <- lapply(designs_m, function(D) unname(as.matrix(D)))
  design_y <- unname(as.matrix(design_y))
  if (!all(is.finite(X), is.finite(M), is.finite(Y), is.finite(design_y), is.finite(unlist(designs_m)))) {
    return(.pl_result("data"))
  }
  pmed <- !is.null(contrast)
  if (!pmed) contrast <- 1
  # Outside this range products of the data can overflow or lose digits, here or in the caller's own fit.
  largest <- function(D) apply(abs(as.matrix(D)), 2L, max)
  size <- c(largest(X), largest(Y), largest(M), unlist(lapply(c(designs_m, list(design_y)), largest)), abs(contrast))
  if (any(size[size > 0] < 1e-60 | size[size > 0] > 1e60)) {
    return(.pl_result("size"))
  }
  ex <- .pl_exponent(X)
  ey <- .pl_exponent(Y)
  em <- vapply(seq_len(ncol(M)), function(j) .pl_exponent(M[, j]), 0)
  X <- X * 2^-ex
  Y <- Y * 2^-ey
  M <- .pl_scale_columns(M)
  designs_m <- lapply(designs_m, .pl_scale_columns)
  design_y <- .pl_scale_columns(design_y)
  pv <- .pl_lm_view(X, M, Y, designs_m, design_y)
  if (!pv$full) {
    return(.pl_result("dependent"))
  }
  crit <- stats::qchisq(level, 1) # the checks shrink with the interval
  st <- .pl_reduce(X, M, Y, designs_m, design_y, crit)
  if (!is.null(st$code)) {
    return(.pl_result(st$code))
  }
  k <- st$k
  # The reduced problem has the fit of lm().
  est <- c(st$a * st$size_m / st$size_x, st$b * st$size_y / st$size_m)
  tight <- min(1, sqrt(crit))
  same <- all(
    abs(est - c(pv$a, pv$b)) <= 1e-5 * tight * pv$se,
    abs(c(st$size_m, st$size_y)^2 / (st$n * pv$v) - 1) <= 1e-8 * tight
  )
  if (!isTRUE(same)) {
    return(.pl_result("unconfirmed"))
  }
  st$pmed <- pmed
  a0 <- st$a
  # The largest value of dir times the quantity.
  side <- function(dir) {
    st$a <- dir * a0
    r <- .pl_certified_max(st, crit, max_cells = max_cells)
    if (!is.null(r$code)) {
      return(r)
    }
    # The limiting point in the units of the data, checked on the original columns.
    p <- .pl_point(st, r$point)
    raw <- list(
      a = dir * p$a * st$size_m / st$size_x, b = p$b * st$size_y / st$size_m,
      Vm = st$size_m^2 * exp(r$point[2 * k + 1:k]) / st$n, Vy = st$size_y^2 * exp(r$point[3 * k + 1]) / st$n
    )
    gap <- do.call(pv$lr, raw) - crit
    if (!isTRUE(abs(gap) <= 1e-5 * crit)) {
      return(list(code = "unconfirmed", cells = r$cells))
    }
    r$raw <- list(a = raw$a * 2^(em - ex), b = raw$b * 2^(ey - em), Vm = raw$Vm * 2^(2 * em), Vy = raw$Vy * 2^(2 * ey))
    # What rounding of the fit and this gap can move the limit by, as shares of its distance from the estimate.
    r$bound <- r$bound + (st$fit_error / sqrt(crit) + abs(gap) / crit) * (r$bound - r$est)
    r
  }
  sgn <- if (pmed) sign(contrast) else 1
  up <- side(sgn)
  if (!is.null(up$code)) {
    return(.pl_result(up$code, cells = c(NA_integer_, up$cells)))
  }
  lo <- side(-sgn)
  cells <- c(lo$cells, up$cells)
  if (!is.null(lo$code)) {
    return(.pl_result(lo$code, cells = cells))
  }
  f <- if (pmed) {
    function(z) stats::pnorm(z * abs(contrast) * 2^-ex / st$size_x * sqrt(st$n) / sqrt(2))
  } else {
    function(z) z * st$size_y / st$size_x * 2^(ey - ex)
  }
  out <- c(f(-lo$value), f(up$value))
  err <- c(out[1L] - f(-lo$bound), f(up$bound) - out[2L])
  width <- diff(out)
  sound <- all(is.finite(c(out, err, width))) && width > 0 && all(err <= 1e-4 * width) &&
    .pl_spacing(out) <= 1e-5 * width
  if (!isTRUE(sound)) {
    return(.pl_result("precision", cells = cells))
  }
  .pl_result(bounds = out, cells = cells, points = list(lower = lo$raw, upper = up$raw), error = err)
}
