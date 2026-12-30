# Writes parallel-mbco-limits.rds, read by test-mbco-parallel-limits.R (#248). Not run by the tests.
#   Rscript tests/testthat/fixtures/make-parallel-mbco-limits.R JUDGE_FOLDER
# JUDGE_FOLDER is _agents_workspace/mbco-parallel-248/m0/v4/judge of the author's machine (not in git). Its references
# come from other methods: a grid over the paths for two mediators, or many starts of a compiled solver.
# `cells` holds ranges met in real searches and constructed ones, with the exact bound from Rmpfr (400 bits).
root <- getwd()
judge <- commandArgs(TRUE)[1]
suppressMessages(pkgload::load_all(root, quiet = TRUE))
setwd(judge)
source("lib4.R")

# 1. Data sets with reference limits.
o <- readRDS("all.rds")
o <- o[o$status == "ok" & !is.na(o$r_val) & o$n <= 40 & !o$lmdrop, ]
full <- names(which(table(o$id) == 4))
u <- o[!duplicated(o$id) & o$id %in% full, ]
set.seed(248)
ids <- unlist(lapply(split(u$id, paste(u$fam, u$k)), function(v) sample(v, min(length(v), 2L))))
data <- lapply(unname(ids), function(id) {
  z <- case_of(id)
  a <- args_of(z)
  r <- o[o$id == id, ]
  ref <- function(q) {
    v <- as.numeric(r$r_val[r$quantity == q])
    side <- r$side[r$quantity == q]
    c(lower = v[side == "lower"], upper = v[side == "upper"])
  }
  c(lapply(a, unname), list(contrast = z$x_value - z$x_ref, level = z$level, ie = ref("ie"), pmed = ref("pmed"),
                            source = r$ref[1], id = id))
})
data <- lapply(data, function(d) c(d[1:3], list(designs_m = lapply(d$designs_m, unname)), d[-(1:4)]))

# 2. The exact bound of a cell: the formulas of .pl_cell_bound_try() without rounding, for two mediators.
mp <- function(x) Rmpfr::mpfr(x, 400)
exact_bound <- function(st, cell, t, m, eta) {
  k <- 2L
  nu <- mp(m[1]); rho <- mp(m[2:3]); sg <- mp(m[4:5]); tau <- mp(m[6:7]); t <- mp(t)
  S <- mp(st$S); W <- lapply(1:2, function(i) mp(st$W[i, ])); a <- mp(st$a); b <- mp(st$b); rng <- mp(st$rng)
  if (!st$pmed) { kap <- mp(0); e0 <- mp(1) } else if (t >= 0) {
    s <- sqrt(mp(cell$u)); kap <- 1 / sum(s); e0 <- s[1] * s[2] / sum(s)
  } else { kap <- 1 / (2 * mp(eta)); e0 <- mp(eta) / 2 }
  cc <- nu * t * kap + tau[1] - tau[2]
  g <- cc - nu^2 / (4 * S)
  lo <- mp(cell$lo); hi <- mp(cell$hi); q <- mp(cell$q)
  # min over y in rng of log y + q / y - 1 + g y, at the ends and at the stationary points
  inner <- function(q, g) {
    h <- function(y) log(y) + q / y - 1 + g * y
    y <- list(rng[1], rng[2])
    disc <- 1 + 4 * g * q
    if (disc >= 0) y <- c(y, list(2 * q / (1 + sqrt(disc))))
    y <- Filter(function(y) y >= rng[1] && y <= rng[2], y)
    v <- lapply(y, h)
    Reduce(min, v)
  }
  alpha <- mp(0); beta <- list(); el <- b + lo; eh <- b + hi
  for (j in 1:2) {
    p1 <- max(el[j]^2, eh[j]^2)
    p0 <- if (el[j] < 0 && eh[j] > 0) mp(0) else min(el[j]^2, eh[j]^2)
    w0 <- inner(mp(1), g[j] * p0); w1 <- inner(mp(1), g[j] * p1)
    beta[[j]] <- (w1 - w0) / (p1 - p0)
    alpha <- alpha + w0 - beta[[j]] * p0   # a line in p = b^2
  }
  z0 <- inner(1 + q[1], cc); z1 <- inner(1 + q[2], cc)
  by <- (z1 - z0) / (q[2] - q[1]); ay <- z0 - by * q[1]
  # quadratic in v with b = bhat + W v
  A <- function(i, l) sum(do.call(c, lapply(1:2, function(j) (beta[[j]] + rho[j]) * W[[j]][i] * W[[j]][l]))) + if (i == l) by + sg[1] - sg[2] else 0
  lin <- function(i) sum(do.call(c, lapply(1:2, function(j) (2 * beta[[j]] * b[j] - rho[j] * (lo[j] + hi[j]) - nu * a[j]) * W[[j]][i])))
  a11 <- A(1, 1); a12 <- A(1, 2); a22 <- A(2, 2); g1 <- lin(1); g2 <- lin(2); det <- a11 * a22 - a12^2
  if (!(a11 > 0 && det > 0)) return(NA_real_)
  const <- alpha + beta[[1]] * b[1]^2 + beta[[2]] * b[2]^2 + sum(rho * lo * hi) + ay - sg[1] * q[2] + sg[2] * q[1] -
    tau[1] * mp(cell$u[2]) + tau[2] * mp(cell$u[1]) + nu * (t * e0 - sum(a * b))
  as.numeric(const - (a22 * g1^2 - 2 * a12 * g1 * g2 + a11 * g2^2) / (4 * det))
}
seen <- list()
real <- .pl_cell_bound
trace_env <- list2env(as.list(asNamespace("probmed"), all.names = TRUE), parent = asNamespace("probmed"))
for (f in ls(trace_env, all.names = TRUE, pattern = "^[.]pl_")) if (is.function(trace_env[[f]])) environment(trace_env[[f]]) <- trace_env
trace_env$.pl_cell_bound <- function(st, cell, t, m, eta) {
  seen[[length(seen) + 1L]] <<- list(st = st, cell = cell, t = t, m = m, eta = eta)
  real(st, cell, t, m, eta)
}
two <- Filter(function(d) ncol(d$M) == 2L, data)
for (d in two) for (q in c("ie", "pmed")) {
  trace_env$.pl_limits(d$X, d$M, d$Y, d$designs_m, d$design_y, if (q == "pmed") d$contrast, d$level)
}
width <- vapply(seen, function(s) min((s$cell$hi - s$cell$lo) / (abs(s$cell$hi) + abs(s$cell$lo) + 1e-300)), 0)
pick <- unique(c(order(width)[seq(1, 400, by = 10)], sample(length(seen), 80)))
keep <- c("k", "a", "b", "S", "W", "pmed", "n", "L", "rng", "ab", "w2")
cells <- lapply(seen[pick], function(s) {
  s$exact <- exact_bound(s$st, s$cell, s$t, s$m, s$eta)
  s$st <- s$st[keep]
  s
})
cells <- Filter(function(s) is.finite(s$exact), cells)
cat(length(data), "data sets,", length(seen), "ranges seen,", length(cells), "kept\n")
saveRDS(list(data = data, cells = cells), file.path(root, "tests/testthat/fixtures/parallel-mbco-limits.rds"),
        version = 3, compress = "xz")
