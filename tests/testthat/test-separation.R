# Separation detector (repair task T11): deterministic LP, not glm warnings.

test_that("complete and quasi-complete separation are detected", {
  skip_if_not_installed("lpSolve")
  x <- c(-2, -1.5, -1, -0.5, 0.5, 1, 1.5, 2)
  X <- cbind(1, x)
  expect_identical(.detect_separation(X, as.numeric(x > 0)), "separated")
  # Quasi: the two classes touch at x = 0 only.
  xq <- c(-2, -1, 0, 0, 1, 2)
  expect_identical(.detect_separation(cbind(1, xq), c(0, 0, 0, 1, 1, 1)), "separated")
  # A single class is separated trivially.
  expect_identical(.detect_separation(X, rep(1, 8)), "separated")
})

test_that("overlapping data are not flagged, even with extreme fitted probabilities", {
  skip_if_not_installed("lpSolve")
  set.seed(4)
  x <- stats::rnorm(400)
  y <- stats::rbinom(400, 1, stats::plogis(-0.2 + 0.8 * x))
  expect_identical(.detect_separation(cbind(1, x), y), "ok")
  # Steep but overlapping: fitted probabilities reach ~0/1, the classes still
  # overlap, so this is not separation. One flipped label in each tail.
  xs <- seq(-6, 6, length.out = 200)
  ys <- as.numeric(xs > 0)
  ys[c(5, 196)] <- 1 - ys[c(5, 196)]
  expect_identical(.detect_separation(cbind(1, xs), ys), "ok")
})

test_that("a separated original fit stops pmed() with an informative error", {
  skip_if_not_installed("lpSolve")
  set.seed(5)
  n <- 120
  X <- stats::rbinom(n, 1, 0.5)
  M <- 0.6 * X + stats::rnorm(n)
  d <- data.frame(X = X, M = M, Y = as.numeric(M > 0.3))
  expect_error(suppressWarnings(
    pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X",
         mediator = "M", family_y = stats::binomial(), method = "plugin")),
    "separation in the outcome model"
  )
})

test_that("non-separated binary fits record their separation status", {
  skip_if_not_installed("lpSolve")
  set.seed(6)
  n <- 200
  X <- stats::rbinom(n, 1, 0.5)
  M <- 0.6 * X + stats::rnorm(n)
  d <- data.frame(X = X, M = M, Y = stats::rbinom(n, 1, stats::plogis(0.8 * M)))
  r <- pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X",
            mediator = "M", family_y = stats::binomial(),
            method = "nonparametric_bootstrap", n_boot = 10, seed = 1)
  expect_identical(r@diagnostics$separation, c(outcome = "ok"))
  expect_identical(r@diagnostics$separated_draws, 0L)
})

test_that("the detector degrades to 'unchecked' without lpSolve", {
  testthat::local_mocked_bindings(
    requireNamespace = function(...) FALSE, .package = "base"
  )
  expect_identical(.detect_separation(cbind(1, 1:4), c(0, 0, 1, 1)), "unchecked")
})

test_that("an LP solver failure is reported as unchecked, never as ok", {
  skip_if_not_installed("lpSolve")
  testthat::local_mocked_bindings(lp = function(...) list(status = 2, objval = 0),
                                  .package = "lpSolve")
  expect_identical(.detect_separation(cbind(1, c(-1, 0, 0, 1)), c(0, 0, 1, 1)), "unchecked")
})

test_that("separation is invariant to independent predictor scaling", {
  skip_if_not_installed("lpSolve")
  set.seed(1)
  x <- rep(c(0, 1), each = 50)
  z <- stats::rnorm(length(x))
  for (scale in c(1e-9, 1, 1e9)) {
    design <- cbind(1, x, scale * z, 0)
    expect_identical(.detect_separation(design, x), "separated")
    expect_identical(.detect_separation(design, rep(c(0, 1), 50)), "ok")
  }
})

test_that("a single response class need not separate a model without intercept", {
  skip_if_not_installed("lpSolve")
  x <- matrix(rep(c(-1, 1), 4), ncol = 1)
  expect_identical(.detect_separation(x, rep(1, nrow(x))), "ok")
})

# --- Nearly dependent columns and extreme means (tasks/SPEC-dependent-predictors-2026-12-29.md) ------------------

# A predictor with three values, and a response that is separated by it with ties at the middle value.
sep_ties <- function(seed, n = 80) {
  set.seed(seed)
  x <- sample(0:2, n, TRUE)
  list(x = x, g = stats::rbinom(n, 1, 0.5), z = stats::rnorm(n), F = factor(sample(letters[1:3], n, TRUE)),
       tied = ifelse(x == 1, stats::rbinom(n, 1, 0.5), as.numeric(x == 2)), free = stats::rbinom(n, 1, 0.5))
}

test_that("separation with ties is found behind a large mean, in a product, and with dummies for the intercept", {
  skip_if_not_installed("lpSolve")
  answers <- NULL
  add <- function(X, y, want) {
    answers <<- rbind(answers, data.frame(want = want, got = .detect_separation(X, y)))
  }
  for (seed in 1:40) {
    s <- sep_ties(seed)
    day <- 2460000 + s$x
    dummies <- stats::model.matrix(~ 0 + F, data.frame(F = s$F))
    designs <- list(offset = cbind(1, 1.7e9 + s$x, s$z), square = cbind(1, day, day^2, s$z),
                    dummies = cbind(dummies, day), copy = cbind(1, 1.7e9 + s$x, s$z, s$z + 1e-8 * s$x * s$z),
                    # Without an intercept, and not spanning one.
                    none = cbind(s$x - 1, s$z))
    for (nm in names(designs)) {
      add(designs[[nm]], s$tied, "separated")
      add(designs[[nm]], s$free, "ok")
    }
    # Separated within one group only.
    y <- ifelse(s$g == 1, s$tied, s$free)
    product <- cbind(1, day, s$g, day * s$g, s$z)
    add(product, y, "separated")
    add(product, s$free, "ok")
  }
  # The solver may fail on a few, but no answer is wrong.
  expect_identical(answers$got[answers$got != "unchecked"], answers$want[answers$got != "unchecked"])
  expect_lte(sum(answers$got == "unchecked"), 4)
})

test_that("data that overlap only slightly are not called separated, in small and large samples", {
  skip_if_not_installed("lpSolve")
  # One pair of rows overlaps, by `w`; repeated outer rows add up the allowance of the first pass.
  for (n in c(50, 500, 5000)) {
    for (w in c(1e-2, 1e-3, 1e-4)) {
      set.seed(1)
      x <- c(-stats::runif(n), 2 * w, w, stats::runif(n, 2 * w, 1))
      y <- c(rep(0, n), 0, 1, rep(1, n))
      expect_identical(.detect_separation(cbind(1, x), y), "ok", label = paste(n, w))
      expect_identical(.detect_separation(cbind(1, 1.7e9 + x), y), "ok", label = paste("offset", n, w))
    }
  }
  X <- kronecker(diag(13), cbind(1, c(-1, 0, 1e-4, 1)))
  expect_identical(.detect_separation(X, rep(c(0, 1, 0, 1), 13)), "ok")
})

test_that("a slight overlap is not called separated beside an unrelated near copy", {
  skip_if_not_installed("lpSolve")
  d <- expand.grid(X = c(-1, 1, 1e-5, -1e-5), M = c(-1, 1), Z = c(-1, 1), U = c(-1, 1), i = 1:10)
  # Within every combination of the others the outcomes overlap in X.
  y <- rep(0:1, nrow(d) / 2)
  for (k in c(1e-6, 1e-8, 1e-10)) {
    # Not always provable: "unchecked" is right too.
    got <- c(.detect_separation(cbind(1, d$X, d$M, d$Z, d$Z + k * d$U), y),
             .detect_separation(cbind(1, d$Z, d$Z + k * d$U, d$M, d$X), y))
    expect_true(all(got %in% c("ok", "unchecked")), label = paste("copy", k))
  }
})

test_that("separation by the square of a raw day is found", {
  skip_if_not_installed("lpSolve")
  for (seed in 1:10) {
    s <- sep_ties(seed)
    day <- 2460000 + s$x
    expect_identical(.detect_separation(cbind(1, day, day^2), as.numeric(s$x == 1)), "separated")
  }
})

test_that("an lpSolve without a time limit is not used", {
  testthat::local_mocked_bindings(packageVersion = function(...) package_version("5.6.17"), .package = "utils")
  expect_identical(.detect_separation(cbind(1, 1:4), c(0, 0, 1, 1)), "unchecked")
})

# In every combination of `z` and `e` the outcomes overlap in `x` by `w`, so the data are not separated.
sep_overlap <- function(seed, n, w) {
  set.seed(seed)
  g <- expand.grid(z = c(-1, 1), e = c(-1, 1), y = 0:1)
  g$x <- ifelse(g$y == 0, 2 * w, w)
  bulk <- data.frame(z = round(stats::rnorm(2 * n), 3), e = round(stats::rnorm(2 * n), 3), y = rep(0:1, each = n),
                     x = c(-stats::runif(n), stats::runif(n, 2 * w, 1)))
  rbind(g, bulk)[sample(2 * n + 8), ]
}

test_that("a slight overlap beside a random near copy is never called separated", {
  skip_if_not_installed("lpSolve")
  answers <- NULL
  for (seed in 1:2) for (n in c(50, 500, 5000)) for (w in c(1e-2, 1e-3, 1e-5)) for (k in 2^-c(17, 27, 37)) {
    d <- sep_overlap(seed, n, w)
    copy <- d$z + k * d$e
    answers <- c(answers, .detect_separation(cbind(1, d$x, d$z, copy), d$y),
                 .detect_separation(cbind(copy, d$z, d$x, 1), d$y),
                 .detect_separation(cbind(d$z > 0, d$z <= 0, d$x, d$z, copy), d$y))
  }
  # The solver failed at the smallest allowance here: its optimum was above the one of a larger allowance.
  d <- sep_overlap(11, 3000, 1e-3)
  answers <- c(answers, .detect_separation(cbind(d$z + 2^-30 * d$e, d$z, d$x, 1), d$y))
  # Here the last step used the rounding error of an earlier direction.
  d <- sep_overlap(1, 5000, 1e-5)
  answers <- c(answers, .detect_separation(cbind(d$z + 2^-33 * d$e, d$z, d$x, 1), d$y))
  # Many are too close to prove, but the overlap of 1e-2 beside the coarsest copy is not.
  expect_true(all(answers %in% c("ok", "unchecked")))
  expect_gt(sum(answers == "ok"), 20)
})

test_that("bootstrap resamples of ordinary studies are decided, with stamps and near copies", {
  skip_if_not_installed("lpSolve")
  for (rate in c(0, -2)) {
    set.seed(4)
    n <- 60
    d <- data.frame(x = stats::rbinom(n, 1, 0.5), z = stats::rnorm(n), u = stats::rnorm(n))
    d$m <- 0.5 * d$x + stats::rnorm(n)
    y <- stats::rbinom(n, 1, stats::plogis(rate + 0.6 * d$m + 0.3 * d$x))
    X <- as.matrix(cbind(1, d[c("x", "m", "z", "u")]))
    stamp <- cbind(1, d$x, d$m, 1.7e9 + 3e4 * d$z, d$u)
    copy <- cbind(1, d$x, d$m, d$z, d$z + 1e-10 * d$u)
    for (i in 1:25) {
      rows <- sample(n, replace = TRUE)
      want <- .detect_separation(X[rows, ], y[rows])
      expect_true(want %in% c("ok", "separated"))
      expect_identical(.detect_separation(stamp[rows, ], y[rows]), want)
      expect_identical(.detect_separation(copy[rows, ], y[rows]), want)
    }
  }
})

test_that("one extreme value does not make overlapping data separated", {
  skip_if_not_installed("lpSolve")
  # Both outcomes occur in every combination of X and M. The solver returned a direction that broke its own limits.
  cells <- expand.grid(X = c(-1, 1), M = c(-1, 1), Y = 0:1)
  for (extreme in 10^(4:10)) {
    d <- rbind(cells, data.frame(X = extreme, M = 0, Y = 1))
    expect_false(.detect_separation(cbind(1, d$X, d$M), d$Y) == "separated", label = paste("extreme", extreme))
  }
})

test_that("a direction that breaks the limits of the program is not used", {
  skip_if_not_installed("lpSolve")
  basis <- list(Q = cbind(c(-1, 1, 1, -1) / 2), error = 1e-16)
  testthat::local_mocked_bindings(lp = function(...) list(status = 0, objval = 1, solution = c(1, 0)),
                                  .package = "lpSolve")
  expect_identical(.separation_program(basis, c(-1, 1, -1, 1), 1e-6)$answer, "unchecked")
  expect_identical(.separation_program(basis, c(-1, 1, 1, -1), 1e-6)$answer, "separated")
})

test_that("without a proof the answer is unchecked", {
  skip_if_not_installed("lpSolve")
  d <- sep_overlap(1, 500, 1e-3)
  X <- cbind(1, d$x, d$z, d$z + 2^-27 * d$e)
  expect_identical(.separation_from_fit(.separation_basis(X), d$y), NA_character_)
  # The program says "separated" at every allowance, with a direction that does not separate.
  testthat::local_mocked_bindings(.separation_program = function(...) {
    list(answer = "separated", optimum = 5, beta = c(0, 1, 0, 0))
  })
  expect_identical(.detect_separation(X, d$y), "unchecked")
  # It fails at every allowance.
  testthat::local_mocked_bindings(.separation_program = function(...) list(answer = "unchecked"))
  expect_identical(.detect_separation(X, d$y), "unchecked")
})

test_that("an allowance below the rounding error rules nothing out", {
  basis <- list(Q = diag(2), error = c(1e-6, 1e-6))
  answer <- function(slack, low, high) {
    testthat::local_mocked_bindings(.separation_program = function(basis, s, slack) {
      list(answer = "separated", optimum = if (slack < 1.5e-5) low else high)
    })
    .separation_bound(basis, c(1, 1), slack)$answer
  }
  # Proportional to the allowance.
  expect_identical(answer(1e-5, 1, 4), "ok")
  # Constant, so also there without an allowance.
  expect_identical(answer(1e-5, 1, 1), "separated")
  # The bound is 0.35 without the rounding error and 0.60 with it.
  expect_identical(answer(1e-5, 1.1, 3.35), "separated")
  # The rounding error of the optima grows with the number of rows: 0.28 for two rows, 0.58 for 10,000.
  testthat::local_mocked_bindings(.separation_program = function(basis, s, slack) {
    list(answer = "separated", optimum = if (slack < 0.02) 0.8 else 3)
  })
  coarse <- list(Q = diag(2), error = c(1e-3, 1e-3))
  expect_identical(.separation_bound(coarse, c(1, 1), 1e-2)$answer, "ok")
  expect_identical(.separation_bound(coarse, rep(1, 1e4), 1e-2)$answer, "separated")
  # Every program says "no separation", but the allowance is too small to believe it.
  testthat::local_mocked_bindings(.separation_program = function(...) list(answer = "ok", optimum = 0))
  expect_identical(.separation_bound(basis, c(1, 1), 1e-6)$answer, "unchecked")
  expect_identical(.separation_bound(basis, c(1, 1), 1e-5)$answer, "ok")
})

test_that("the rounding error of the basis counts in the proofs from a logistic fit", {
  Q <- qr.Q(qr(cbind(1, c(-2, -1, 1, 2))))
  for (y in list(c(0, 1, 0, 1), c(0, 0, 1, 1))) {
    expect_false(is.na(.separation_from_fit(list(Q = Q, error = c(1e-16, 1e-16)), y)))
    expect_identical(.separation_from_fit(list(Q = Q, error = c(1, 1)), y), NA_character_)
  }
})

test_that("the rounding error covers columns that depend on each other in a chain", {
  # Each column is far from any single other one; the inverse of R grows with every step.
  p <- 12
  R <- diag(0.6^(seq_len(p) - 1)) %*% (diag(p) - 0.8 * upper.tri(diag(p)))
  set.seed(1)
  X <- qr.Q(qr(matrix(stats::rnorm(60 * p), 60))) %*% R
  basis <- .separation_basis(X)
  inverse <- colSums(abs(solve(qr.R(qr(X, LAPACK = TRUE)))))
  expect_gt(max(basis$error), 0.5 * .Machine$double.eps * max(inverse) / sqrt(p))
})

test_that("ordinary overlapping data need no linear program, also when there are many", {
  skip_if_not_installed("lpSolve")
  testthat::local_mocked_bindings(.separation_program = function(...) stop("the linear program was used"))
  for (n in c(200, 1e5)) {
    set.seed(2)
    X <- cbind(1, matrix(stats::rnorm(n * 8), n))
    y <- stats::rbinom(n, 1, stats::plogis(drop(X %*% rep(c(0, 0.3), c(1, 8)))))
    expect_identical(.detect_separation(X, y), "ok")
  }
})

test_that("a logistic fit proves overlap or complete separation, and nothing else", {
  prove <- function(X, y) .separation_from_fit(.separation_basis(X), y)
  x <- c(-2, -1, 1, 2)
  expect_identical(prove(cbind(1, x), c(0, 1, 0, 1)), "ok")
  expect_identical(prove(cbind(1, x), c(0, 0, 1, 1)), "separated")
  # Quasi-complete: the only tie is at 0.
  expect_identical(prove(cbind(1, c(-1, 0, 0, 1)), c(0, 0, 1, 1)), NA_character_)
  testthat::local_mocked_bindings(glm.fit = function(x, y, ...) list(fitted.values = rep(0.4, length(y)), coefficients = c(0, 1)),
                                  .package = "stats")
  expect_identical(prove(cbind(1, x), c(0, 1, 0, 1)), NA_character_)
})

test_that("time stamps and near copies do not give a false or missing answer", {
  skip_if_not_installed("lpSolve")
  for (seed in 1:40) {
    set.seed(seed)
    n <- 300
    x <- stats::rnorm(n)
    z <- stats::rnorm(n)
    y <- stats::rbinom(n, 1, stats::plogis(0.5 * x + 0.2 * z))
    expect_identical(.detect_separation(cbind(1, x, 1.7e9 + 30 * z), y), "ok", label = paste("stamp", seed))
    expect_identical(.detect_separation(cbind(1, x, z, z + 1e-8 * stats::rnorm(n)), y), "ok",
                     label = paste("copy", seed))
  }
})

test_that("0/1 and factor designs with empty cells and lost levels give the answer of the plain linear program", {
  skip_if_not_installed("lpSolve")
  # The program on the columns themselves, which is right for such small designs.
  plain <- function(X, y) {
    A <- X * (2 * y - 1)
    p <- ncol(A)
    s <- lpSolve::lp("max", c(colSums(A), -colSums(A)), rbind(cbind(A, -A), diag(2 * p)),
                     c(rep(">=", nrow(A)), rep("<=", 2 * p)), c(rep(0, nrow(A)), rep(1, 2 * p)))
    if (s$objval > 1e-6) "separated" else "ok"
  }
  seen <- character(0)
  for (seed in 1:120) {
    set.seed(seed)
    n <- sample(c(20, 40, 80), 1)
    d <- data.frame(X = stats::rbinom(n, 1, 0.5), M = stats::rbinom(n, 1, 0.4),
                    F = factor(sample(letters[1:4], n, TRUE, c(0.4, 0.3, 0.2, 0.1)), levels = letters[1:4]))
    y <- stats::rbinom(n, 1, 0.5)
    if (seed %% 3 == 1) y[d$X == 0] <- 0
    if (seed %% 3 == 2) y[d$F == "d"] <- 1
    D <- stats::model.matrix(if (seed %% 2) ~ X * F else ~ X + M + F, d)
    rows <- sample(n, replace = TRUE)
    want <- plain(D[rows, ], y[rows])
    seen <- c(seen, want)
    expect_identical(.detect_separation(D[rows, ], y[rows]), want, label = paste("design", seed))
  }
  expect_gt(min(table(factor(seen, c("ok", "separated")))), 10)
})

test_that("many nearly dependent columns finish at once", {
  skip_if_not_installed("lpSolve")
  set.seed(1)
  n <- 600
  W <- matrix(stats::rnorm(n * 20), n)
  W[, 11:20] <- W[, 1:10] + 1e-7 * W[, 11:20]
  x <- stats::rnorm(n)
  y <- stats::rbinom(n, 1, stats::plogis(0.4 * x))
  took <- system.time(got <- .detect_separation(cbind(1, x, W), y))[["elapsed"]]
  expect_identical(got, "ok")
  expect_lt(took, 5)
})

test_that("a time limit is passed to the solver, and reaching it is told apart from another failure", {
  skip_if_not_installed("lpSolve")
  seen <- NULL
  testthat::local_mocked_bindings(lp = function(..., timeout = 0) {
    seen <<- timeout
    list(status = 7, objval = 0)
  }, .package = "lpSolve")
  X <- cbind(1, c(-1, 0, 0, 1))
  expect_identical(.detect_separation(X, c(0, 0, 1, 1)), "timeout")
  # Status 1 is the limit when the solver already holds a solution, but only after that time.
  testthat::local_mocked_bindings(lp = function(...) list(status = 1, objval = 0), .package = "lpSolve")
  expect_identical(.detect_separation(X, c(0, 0, 1, 1)), "unchecked")
  testthat::local_mocked_bindings(.seconds = function(expr) list(value = expr, seconds = 11))
  expect_identical(.detect_separation(X, c(0, 0, 1, 1)), "timeout")
  expect_identical(seen, 10L)
})

test_that("a refitting bootstrap stops at the third resample that reaches the time limit", {
  skip_if_not_installed("lpSolve")
  set.seed(6)
  n <- 200
  X <- stats::rbinom(n, 1, 0.5)
  M <- 0.6 * X + stats::rnorm(n)
  d <- data.frame(X = X, M = M, Y = stats::rbinom(n, 1, stats::plogis(0.8 * M)))
  for (method in c("nonparametric_bootstrap", "model_bootstrap")) {
    calls <- 0L
    testthat::local_mocked_bindings(.detect_separation = function(...) {
      calls <<- calls + 1L
      if (calls == 1L) "ok" else "timeout"
    })
    expect_error(pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M",
                      family_y = stats::binomial(), method = method, n_boot = 50, seed = 1),
                 "time limit", info = method)
    expect_identical(calls, 4L, info = method)
  }
})

test_that("a time limit in one equation counts although the other is separated", {
  d <- data.frame(X = rep(0:1, 60), M = rep(c(0, 1, 1, 0), 30), Y = rep(c(0, 1, 0), 40))
  for (method in c("nonparametric_bootstrap", "model_bootstrap")) {
    calls <- 0L
    testthat::local_mocked_bindings(.detect_separation = function(...) {
      calls <<- calls + 1L
      if (calls <= 2L) "ok" else if (calls %% 2L) "separated" else "timeout"
    })
    expect_error(pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M",
                      family_y = stats::binomial(), family_m = stats::binomial(), method = method, n_boot = 50,
                      seed = 1), "time limit", info = method)
  }
})

test_that("the time limit on the original data is reported as unchecked", {
  set.seed(6)
  n <- 200
  X <- stats::rbinom(n, 1, 0.5)
  M <- 0.6 * X + stats::rnorm(n)
  d <- data.frame(X = X, M = M, Y = stats::rbinom(n, 1, stats::plogis(0.8 * M)))
  testthat::local_mocked_bindings(.detect_separation = function(...) "timeout")
  r <- pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M",
            family_y = stats::binomial(), method = "plugin")
  expect_identical(r@diagnostics$separation, c(outcome = "unchecked"))
})

test_that("pmed() stops for a Julian-day treatment that separates the outcome with ties", {
  skip_if_not_installed("lpSolve")
  s <- sep_ties(11)
  d <- data.frame(X = 2460000 + s$x, M = s$z, Y = s$tied)
  expect_error(suppressWarnings(
    pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M", x_ref = 2460000,
         x_value = 2460001, family_y = stats::binomial(), method = "plugin")), "separation in the outcome model")
})

test_that("the refitting bootstraps give the same limits for a time stamp as for its centered copy", {
  skip_if_not_installed("lpSolve")
  set.seed(1)
  n <- 300
  C <- stats::rnorm(n)
  X <- stats::rbinom(n, 1, 0.5)
  M <- 0.5 * X + 0.3 * C + stats::rnorm(n)
  d <- data.frame(X, M, C, S = 1.7e9 + 30 * C, Y = stats::rbinom(n, 1, stats::plogis(0.5 * M + 0.2 * X + 0.2 * C)))
  for (method in c("nonparametric_bootstrap", "model_bootstrap")) {
    run <- function(fy, fm) {
      r <- pmed(fy, formula_m = fm, data = d, treatment = "X", mediator = "M", family_y = stats::binomial(),
                method = method, n_boot = 100, seed = 1)
      c(r@ci_lower, r@ci_upper, r@ie_ci_lower, r@ie_ci_upper)
    }
    expect_equal(run(Y ~ X + M + S, M ~ X + S), run(Y ~ X + M + C, M ~ X + C), tolerance = 1e-4, info = method)
  }
})

test_that("a refitting bootstrap says why an undecided check stops it or removes the limits", {
  skip_if_not_installed("lpSolve")
  set.seed(6)
  n <- 100
  X <- stats::rbinom(n, 1, 0.5)
  M <- 0.6 * X + stats::rnorm(n)
  d <- data.frame(X = X, M = M, Y = stats::rbinom(n, 1, stats::plogis(0.8 * M)))
  run <- function(method) {
    pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M", family_y = stats::binomial(),
         method = method, n_boot = 20, seed = 1)
  }
  for (method in c("nonparametric_bootstrap", "model_bootstrap")) {
    testthat::local_mocked_bindings(.detect_separation = function(...) "unchecked")
    message <- tryCatch(run(method), error = conditionMessage)
    expect_match(message, "could not decide")
    expect_no_match(message, "lpSolve")
    calls <- 0L
    testthat::local_mocked_bindings(.detect_separation = function(...) {
      calls <<- calls + 1L
      if (calls %in% 2:4) "unchecked" else "ok"
    })
    expect_warning(r <- run(method), "could not decide.*3 of 20")
    expect_true(is.na(r@ci_lower))
  }
  testthat::local_mocked_bindings(packageVersion = function(...) package_version("5.6.17"), .package = "utils")
  testthat::local_mocked_bindings(.detect_separation = function(...) "unchecked")
  expect_error(run("nonparametric_bootstrap"), "lpSolve")
})

test_that("the time limit covers the whole check, not each program", {
  skip_if_not_installed("lpSolve")
  limits <- NULL
  now <- 0
  testthat::local_mocked_bindings(lp = function(..., timeout) {
    limits <<- c(limits, timeout)
    now <<- now + 4
    list(status = 5, objval = 0)
  }, .package = "lpSolve")
  testthat::local_mocked_bindings(.clock = function() now)
  expect_identical(.detect_separation(cbind(1, c(-1, 0, 0, 1)), c(0, 0, 1, 1)), "timeout")
  expect_equal(limits, c(10, 6, 2))
})

test_that("the objective's rounding error counts when the optimum is small", {
  # 0.4 is below 0.5, but with 10,000 rows the optimum itself is known only to 0.2.
  testthat::local_mocked_bindings(.separation_program = function(...) list(answer = "ok", optimum = 0.4))
  basis <- list(Q = diag(2), error = c(1e-3, 1e-3))
  expect_identical(.separation_bound(basis, c(1, 1), 1e-2)$answer, "ok")
  expect_identical(.separation_bound(basis, rep(1, 1e4), 1e-2)$answer, "unchecked")
  # So does the cost of an uncertain direction, 0.001 for each.
  testthat::local_mocked_bindings(.separation_program = function(...) list(answer = "ok", optimum = 0.499))
  expect_identical(.separation_bound(list(Q = diag(2), error = c(1e-16, 1e-16)), c(1, 1), 1e-2)$answer, "ok")
  expect_identical(.separation_bound(list(Q = diag(2), error = c(1e-12, 1e-12)), c(1, 1), 1e-2)$answer, "unchecked")
})

test_that("a binary outcome that the extract does not store stops with the remedy", {
  skip_if_not_installed("lpSolve")
  set.seed(2)
  d <- data.frame(X = stats::rnorm(100))
  d$M <- d$X + stats::rnorm(100)
  d$Y <- stats::rbinom(100, 1, stats::plogis(d$M))
  # Without `data`, medfit stores the variables of the mediator model only.
  bare <- function(...) {
    extract_mediation(stats::lm(M ~ X, d), model_y = stats::glm(Y ~ X + M, stats::binomial(), d), treatment = "X",
                      mediator = "M", ...)
  }
  skip_if("Y" %in% names(bare()@data))
  for (method in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap")) {
    expect_error(suppressWarnings(pmed(bare(), method = method, n_boot = 20, seed = 1)),
                 "does not store the outcome `Y`.*data = ", info = method)
  }
  expect_s7_class(pmed(bare(data = d), method = "plugin"), PmedResult)
})
