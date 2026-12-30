# Limits of parallel MBCO (#248, tasks/SPEC-parallel-mbco-limits-2026-12-30.md).

pl_fixture <- function() readRDS(test_path("fixtures", "parallel-mbco-limits.rds"))

# What .pl_certified_max() adds to the reduced data before it bounds a range.
pl_state <- function(st) {
  k <- st$k
  st$dg <- cbind(1:k, 1:k)
  st$dk <- diag(k)
  st$dv <- cbind(1:(2 * k), 1:(2 * k))
  st$V <- rbind(st$W, diag(k))
  st
}

pl_run <- function(d, q, ...) {
  .pl_limits(d$X, d$M, d$Y, d$designs_m, d$design_y, contrast = if (q == "pmed") d$contrast, level = d$level, ...)
}

pl_data <- function(n = 60, k = 2, seed = 1, level = 0.95) {
  set.seed(seed)
  X <- stats::rnorm(n)
  C <- stats::rnorm(n)
  M <- vapply(seq_len(k), function(j) 0.4 * X + 0.3 * C + stats::rnorm(n), numeric(n))
  Y <- drop(M %*% rep(0.4, k)) + 0.2 * X + stats::rnorm(n)
  list(X = X, M = M, Y = Y, designs_m = rep(list(cbind(1, C)), k), design_y = cbind(1, X, C), contrast = 1, level = level)
}

# --- The saved exact limits ---

test_that("the limits are those of independent methods, and a moved limit would be caught", {
  skip_if_not_installed("nloptr")
  data <- pl_fixture()$data
  expect_gte(length(data), 30L)
  for (d in data) {
    for (q in c("ie", "pmed")) {
      why <- paste(d$id, q)
      r <- pl_run(d, q)
      width <- diff(d[[q]])
      expect_true(r$verified, info = why)
      expect_identical(r$status, "ok", info = why)
      # The promise is 1e-4 of the width. 1e-6 is a regression check, on every platform.
      expect_lt(max(abs(r$bounds - d[[q]])) / width, 1e-6, label = why)
      # Positive control: limits that are too narrow by 2e-4 of the width fail this check.
      moved <- r$bounds + c(2e-4, -2e-4) * width
      expect_gt(max(abs(moved - d[[q]])) / width, 1e-4, label = why)
      expect_length(r$error, 2L)
      expect_true(all(is.finite(r$error) & r$error >= 0 & r$error <= 1e-4 * width), info = why)
    }
  }
})

test_that("the constrained fits of another solver put each limit on the cutoff", {
  skip_if_not_installed("nloptr")
  d <- generate_parallel_data(n = 400, seed = 1)
  ex <- extract_parallel(d)
  r <- pmed(ex, method = "mbco")
  prep <- .mbco_prep_parallel(ex, 0, 1)
  crit <- stats::qchisq(0.95, 1)
  lr_p <- function(p) 2 * (prep$ll_free - .mbco_ll_constrained_pmed_parallel(prep, stats::qnorm(p)))
  lr_ie <- function(s) 2 * (prep$ll_free - .mbco_ll_constrained_ie_parallel(prep, s))
  check <- function(lr, limits) {
    width <- diff(limits)
    expect_lt(max(abs(vapply(limits, lr, 0) - crit)), 5e-4)
    # The same check fails for limits moved inward by 2e-4 of the width.
    expect_gt(min(abs(vapply(limits + c(2e-4, -2e-4) * width, lr, 0) - crit)), 5e-4)
  }
  check(lr_p, c(r@ci_lower, r@ci_upper))
  check(lr_ie, c(r@ie_ci_lower, r@ie_ci_upper))
})

# --- The bound that rules values out ---

test_that("the computed bound is never above the exact one, and close to it", {
  cells <- pl_fixture()$cells
  expect_gte(length(cells), 100L)
  short <- vapply(cells, function(s) {
    value <- .pl_cell_bound(pl_state(s$st), s$cell, s$t, s$m, s$eta)$value
    (s$exact - value) / s$st$L
  }, 0)
  expect_true(all(is.finite(short)))
  expect_gte(min(short), 0)
  expect_lt(max(short), 1e-6)
})

test_that("a range that holds an accepted point is not ruled out by huge multipliers", {
  # 8,099 of 17,225 such ranges were ruled out before rounding in forming the matrix was allowed for.
  L <- stats::qchisq(0.95, 1) / 100
  f <- function(l) l + expm1(-l) - L
  rng <- exp(c(stats::uniroot(f, c(-2, 0), tol = 1e-14)$root, stats::uniroot(f, c(0, 2), tol = 1e-14)$root))
  q <- expm1(L)
  set.seed(4)
  value <- vapply(1:3000, function(i) {
    W <- matrix(c(1, 0, if (i %% 3) stats::runif(1, 0.05, 3) else 1 / 3, 1), 2) * 10^sample(0:5, 1)
    W[2, ] <- W[2, ] / max(abs(W[2, ]))
    st <- pl_state(list(k = 2, a = c(0, 0), b = c(0, 0), S = c(1, 1), W = W, pmed = FALSE, n = 100, L = L,
                        w2 = rowSums(W^2), ab = 0, rng = rng))
    # Along b1 = 0 the value is a2 * b2, and its largest accepted value is known.
    v <- c(-W[1, 2], W[1, 1])
    b2 <- abs(sum(W[2, ] * v / sqrt(sum(v^2))))
    top <- expm1(L / 2) * b2
    wd <- 10^stats::runif(1, -14, -6)
    half <- sqrt(rowSums(W^2) * q)
    cell <- list(lo = c(-wd, -half[2]), hi = c(wd, half[2]), q = c(0, q), u = c(1e-3, 1e3))
    m <- c(stats::runif(1, 0.5, 12) / b2, 10^stats::runif(1, 10, 22), 0, 0, 0, 0, 0)
    .pl_cell_bound(st, cell, 0.9 * top, m, 1)$value
  }, 0)
  expect_gt(sum(is.finite(value)), 500L)
  expect_lte(max(value), L * (1 + 1e-9))
})

test_that("random ranges around an accepted point have a bound of at most its likelihood ratio", {
  set.seed(11)
  finite <- 0L
  for (i in 1:40) {
    d <- pl_data(n = sample(c(12, 40, 200), 1), k = sample(2:4, 1), seed = 100 + i)
    crit <- stats::qchisq(0.95, 1)
    st <- .pl_reduce(d$X, d$M, d$Y, d$designs_m, d$design_y, crit)
    k <- st$k
    L <- crit / st$n
    st <- pl_state(c(st, list(pmed = i %% 2 == 0, L = L, ab = sum(st$a * st$b), w2 = rowSums(st$W^2), rng = c(0.01, 100))))
    for (j in 1:15) {
      th <- .pl_shrink(st, stats::rnorm(3 * k + 1) * sqrt(L), L)
      p <- .pl_point(st, th)
      z <- drop(st$W %*% th[k + 1:k])
      q <- sum(th[k + 1:k]^2)
      r <- 10^stats::runif(k, -8, 0) * (abs(z) + 0.01)
      cell <- list(lo = z - r * stats::runif(k), hi = z + r * stats::runif(k), q = q * c(0.5, 1.5), u = p$u * c(0.8, 1.2))
      m <- c(stats::rexp(1) * L / (abs(p$value) + 0.01), stats::rexp(k) * L * 10^stats::runif(k, -2, 4), 0, 0, 0, 0)
      # The point has at least the value t, so its own likelihood ratio is the most the bound may be.
      bound <- .pl_cell_bound(st, cell, p$value - 1e-6 * abs(p$value), m, sqrt(p$u))$value
      finite <- finite + is.finite(bound)
      expect_lte(bound, p$lr * (1 + 1e-9))
    }
  }
  expect_gt(finite, 300L)
})

# --- Every reason for a missing limit ---

test_that("each check withholds both limits with its own code and reason", {
  skip_if_not_installed("nloptr")
  d <- pl_data()
  with <- function(...) utils::modifyList(d, list(...))
  withheld <- function(d, code, q = c("ie", "pmed"), ...) {
    for (one in q) {
      r <- pl_run(d, one, ...)
      expect_identical(r$code, code, info = one)
      expect_identical(unname(r$bounds), c(NA_real_, NA_real_), info = one)
      expect_identical(list(r$status, r$verified, r$certified), list("failed", FALSE, TRUE), info = one)
      expect_identical(unname(r$endpoint_status), c("failed", "failed"), info = one)
      expect_match(r$reason, .pl_reasons[[code]], fixed = TRUE, info = one)
    }
  }
  withheld(with(Y = replace(d$Y, 3, NA)), "data")
  withheld(with(Y = d$Y * 1e-162), "size")
  withheld(with(Y = d$Y * 1e70), "size")
  withheld(with(contrast = 1e61), "size", "pmed")
  withheld(with(contrast = 1e-61), "size", "pmed")
  expect_true(pl_run(with(contrast = 1e61), "ie")$verified)
  withheld(with(M = cbind(d$M[, 1], d$M[, 1])), "dependent")
  withheld(with(M = cbind(d$M[, 1], d$M[, 1] + 1e-9 * d$M[, 2])), "dependent")
  withheld(with(Y = drop(d$M %*% c(0.4, 0.4))), "no_residual")
  withheld(with(contrast = 60), "precision", "pmed")
  withheld(d, "search_limit", max_cells = 1L)
  # A design in another order is a fault of the caller.
  expect_error(pl_run(with(design_y = d$design_y[, c(1, 3, 2)]), "ie"), "must start with the intercept")
  turned <- d
  turned$designs_m[[2]] <- turned$designs_m[[2]][, 2:1]
  expect_error(pl_run(turned, "ie"), "must start with the intercept")
  local({
    local_mocked_bindings(.pl_reduce = function(...) stop("overflow"))
    withheld(d, "internal")
    expect_match(pl_run(d, "ie")$reason, "internal error: overflow", fixed = TRUE)
  })
  # The checks that ordinary data do not reach.
  local_mocked_bindings(.pl_certified_max = function(...) list(code = "no_proposal", cells = 0L))
  withheld(d, "no_proposal")
})

test_that("a fit or a limit that the original data do not confirm is withheld", {
  skip_if_not_installed("nloptr")
  d <- pl_data()
  real <- .pl_lm_view
  local({
    local_mocked_bindings(.pl_lm_view = function(...) {
      v <- real(...)
      v$b <- v$b * 1.001
      v
    })
    expect_identical(pl_run(d, "ie")$code, "unconfirmed")
  })
  local_mocked_bindings(.pl_lm_view = function(...) {
    v <- real(...)
    lr <- v$lr
    v$lr <- function(...) lr(...) + 1e-3
    v
  })
  expect_identical(pl_run(d, "ie")$code, "unconfirmed")
  expect_identical(pl_run(d, "pmed")$code, "unconfirmed")
})

test_that("near copies among the covariates never give a wrong limit", {
  skip_if_not_installed("nloptr")
  # Four covariates, each almost a copy of the one before (by 2^-dl). lm() keeps them, but its fit is off, and without
  # the check of its accuracy limits were wrong by up to 16% of the width. All values are exact binary fractions, and
  # the rows without covariates carry the paths, so the right limits come from those rows alone.
  near_copies <- function(seed, dl) {
    set.seed(seed)
    n <- 120
    d0 <- 2^-dl
    centered <- function() {
      v <- round(stats::rnorm(12) * 64) / 64
      v[1] <- v[1] - sum(v)
      v
    }
    block <- function(i, v) replace(numeric(n), i, v)
    part <- function(j) block(72 + (j - 1) * 12 + 1:12, centered())
    H <- matrix(1)
    for (i in 1:6) H <- rbind(cbind(H, H), cbind(H, -H))
    H <- H[sample(64), sample(2:64, 4)]
    E <- vapply(1:4, function(i) block(9:72, H[, i]), numeric(n))
    C <- E
    for (i in 1:3) C[, i + 1] <- (1 - d0^2 / 2) * E[, i] + d0 * E[, i + 1]
    X <- E[, 4] + part(1)
    M <- cbind(0.625 * X + part(2), 0.5 * X + part(3))
    Y <- 0.25 * X + drop(M %*% c(0.5, 0.375)) + part(4)
    make <- function(keep, C = NULL) {
      z <- function(v) ifelse(keep, v, 0)
      list(X = z(X), M = cbind(z(M[, 1]), z(M[, 2])), Y = z(Y), designs_m = rep(list(cbind(rep(1, n), C)), 2),
           design_y = cbind(1, z(X), C), contrast = 1, level = 0.95)
    }
    list(copies = make(rep(TRUE, n), C), exact = make(rowSums(abs(C)) == 0))
  }
  ok <- 0L
  for (dl in c(2, 4, 6, 10, 14, 18, 20, 21, 22, 23)) {
    for (seed in 1:4) {
      d <- near_copies(seed, dl)
      for (q in c("ie", "pmed")) {
        r <- pl_run(d$copies, q)
        truth <- pl_run(d$exact, q)$bounds
        if (r$verified) {
          ok <- ok + 1L
          expect_lt(max(abs(r$bounds - truth)) / diff(truth), 1e-4, label = paste(dl, seed, q))
        } else {
          expect_true(r$code %in% c("dependent", "unconfirmed"), info = paste(dl, seed, q))
        }
      }
    }
  }
  expect_gt(ok, 10L)
})

test_that("a P_med next to 0 or 1 is right or withheld", {
  skip_if_not_installed("nloptr")
  d <- pl_data(n = 40, seed = 3)
  one <- pl_run(d, "pmed")
  z <- stats::qnorm(one$bounds) # the limits on this scale are proportional to the contrast
  seen <- character(0)
  for (contrast in -c(2, 10, 20, 40, 80, 100, 110, 120, 140)) {
    d$contrast <- contrast
    r <- pl_run(d, "pmed")
    seen <- c(seen, r$status)
    truth <- stats::pnorm(sort(unname(z) * contrast))
    if (r$verified) expect_lt(max(abs(r$bounds - truth)) / diff(truth), 1e-4, label = contrast) else expect_identical(r$code, "precision")
  }
  expect_setequal(seen, c("ok", "failed"))
  # Next to 1 numbers have a fixed spacing. This interval is about 5e-12 wide, so its limits have four digits, and
  # errors in them round to 0. With many rows only the check of the spacing can refuse it.
  d <- pl_data(n = 5000, seed = 3)
  d$contrast <- stats::qnorm(5e-12, lower.tail = FALSE) / stats::qnorm(pl_run(d, "pmed")$bounds[["lower"]])
  expect_identical(pl_run(d, "pmed")$code, "precision")
})

# --- Invariance ---

test_that("units, order and the sign of the contrast do not change the limits", {
  skip_if_not_installed("nloptr")
  d <- pl_data(k = 3, seed = 5)
  D <- stats::rnorm(60)
  d$designs_m[[2]] <- cbind(1, D) # different covariates per equation
  d$design_y <- cbind(d$design_y, D)
  p <- pl_run(d, "pmed")
  s <- pl_run(d, "ie")
  expect_true(p$verified && s$verified)
  close <- function(a, b) expect_lt(max(abs(a - b)) / diff(unname(b)), 1e-7)
  u <- d
  u$X <- d$X * 1e-20
  u$M <- sweep(d$M, 2, c(1e15, 1e-9, 7), "*")
  u$Y <- d$Y * 1e30
  u$design_y[, 2] <- u$X
  u$design_y[, 3] <- 1e12 * d$design_y[, 3]
  u$contrast <- 1e-20
  close(pl_run(u, "pmed")$bounds, p$bounds)
  close(pl_run(u, "ie")$bounds / 1e50, s$bounds)
  o <- d
  o$M <- d$M[, c(3, 1, 2)]
  o$designs_m <- d$designs_m[c(3, 1, 2)]
  o$design_y <- d$design_y[, c(1, 2, 4, 3)]
  close(pl_run(o, "pmed")$bounds, p$bounds)
  close(pl_run(o, "ie")$bounds, s$bounds)
  r <- d
  r$contrast <- -1
  close(1 - rev(pl_run(r, "pmed")$bounds), p$bounds)
})

test_that("the search uses no random numbers", {
  skip_if_not_installed("nloptr")
  d <- pl_data(k = 3, seed = 6)
  stats::runif(1)
  before <- .Random.seed
  first <- pl_run(d, "pmed")
  expect_identical(.Random.seed, before)
  set.seed(99)
  expect_identical(pl_run(d, "pmed"), first)
  # Not even with the state put back afterward: no function on the way names a generator.
  ns <- asNamespace("probmed")
  named <- unlist(lapply(c(ls(ns, all.names = TRUE, pattern = "^[.]pl_"), ".pmed_parallel_mbco", ".mbco_prep_parallel",
                           ".mbco_parallel_ll", ".qr_sse", ".mbco_gll"), function(f) {
    if (is.function(ns[[f]])) all.names(body(ns[[f]]))
  }))
  expect_true("nloptr" %in% named)
  expect_length(intersect(named, c("set.seed", "sample", "sample.int", ".Random.seed", ".with_preserved_rng",
                                   "runif", "rnorm", "rexp", "rbinom", "rchisq", "rt")), 0L)
})

test_that("pmed() passes each equation's own covariates to the search", {
  skip_if_not_installed("nloptr")
  set.seed(12)
  n <- 80
  d <- data.frame(C1 = stats::rnorm(n), C2 = stats::rnorm(n), X = rep(0:1, n / 2))
  d$M1 <- 0.5 * d$X + 0.5 * d$C1 + stats::rnorm(n)
  d$M2 <- 0.3 * d$X + 0.5 * d$C2 + stats::rnorm(n)
  d$Y <- 0.4 * d$M1 + 0.4 * d$M2 + 0.6 * d$C2 + stats::rnorm(n)
  # The treatment is not the first predictor.
  m <- list(stats::lm(M1 ~ C1 + X, d), stats::lm(M2 ~ C2 + X, d))
  ex <- medfit::extract_mediation(m[[1]], mediator_models = m[2], model_y = stats::lm(Y ~ C2 + M2 + X + M1, d),
                                  treatment = "X", mediator = c("M1", "M2"), structure = "parallel", data = d)
  r <- pmed(ex, method = "mbco", x_ref = 0, x_value = 1)
  want <- function(contrast) {
    .pl_limits(d$X, cbind(d$M1, d$M2), d$Y, list(cbind(1, d$C1), cbind(1, d$C2)), cbind(1, d$X, d$C2), contrast)$bounds
  }
  expect_equal(c(r@ci_lower, r@ci_upper), unname(want(1)), tolerance = 1e-8)
  expect_equal(c(r@ie_ci_lower, r@ie_ci_upper), unname(want(NULL)), tolerance = 1e-8)
})
