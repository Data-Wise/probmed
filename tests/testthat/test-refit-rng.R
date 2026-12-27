# The checks around a computation, and MBCO itself, must not move the
# random-number stream (GitHub #223). A model term may draw random numbers
# each time its design is rebuilt.

rng_term <- "I(C + 0 * stats::rnorm(length(C)))"

rng_data <- function(n = 200, seed = 11) {
  set.seed(seed)
  d <- data.frame(X = stats::rbinom(n, 1, 0.5), C = stats::rnorm(n))
  d$M <- 0.5 * d$X + 0.3 * d$C + stats::rnorm(n)
  d$M2 <- 0.4 * d$X + stats::rnorm(n)
  d$Y <- 0.4 * d$M + 0.3 * d$M2 + 0.2 * d$X + 0.2 * d$C + stats::rnorm(n)
  d$B <- as.integer(d$Y > 0.3)
  d
}

rng_extract <- function(term, d = rng_data(), y = "Y", xm = FALSE, weights = NULL) {
  d$w <- if (is.null(weights)) 1 else weights
  fy <- stats::reformulate(c("X", "M", if (xm) "X:M", term), response = y)
  fm <- stats::reformulate(c("X", term), response = "M")
  environment(fy) <- environment(fm) <- environment()
  model_y <- if (y == "B") {
    stats::glm(fy, stats::binomial(), d)
  } else if (is.null(weights)) stats::lm(fy, d) else stats::lm(fy, d, weights = w)
  extract_unrecorded(stats::lm(fm, d), model_y = model_y, treatment = "X",
                            mediator = "M", data = d)
}

rng_stream <- function() get0(".Random.seed", envir = globalenv(), inherits = FALSE)

# Keep these tests from changing the stream of the tests that follow.
rng_guard <- function(code) {
  old <- rng_stream()
  on.exit(if (is.null(old)) {
    suppressWarnings(rm(".Random.seed", envir = globalenv()))
  } else {
    assign(".Random.seed", old, envir = globalenv())
  })
  force(code)
}

expect_stream_kept <- function(expr) {
  expr <- substitute(expr)
  env <- parent.frame()
  set.seed(5)
  before <- rng_stream()
  eval(expr, env)
  expect_identical(rng_stream(), before)
  rm(".Random.seed", envir = globalenv())
  eval(expr, env)
  expect_null(rng_stream())
}

test_that(".with_preserved_rng() restores the stream, value, warnings and errors", rng_guard({
  expect_stream_kept(probmed:::.with_preserved_rng(stats::rnorm(3)))
  expect_stream_kept(try(probmed:::.with_preserved_rng({
    stats::rnorm(1)
    stop("x")
  }), silent = TRUE))
  expect_stream_kept(probmed:::.with_preserved_rng({
    stats::rnorm(1)
    probmed:::.with_preserved_rng(stats::rnorm(1))
  }))
  expect_warning(v <- probmed:::.with_preserved_rng({
    warning("kept")
    7
  }), "kept")
  expect_identical(v, 7)
  # The generator kind is part of the stream.
  set.seed(1)
  before <- rng_stream()
  probmed:::.with_preserved_rng(set.seed(1, kind = "Wichmann-Hill"))
  expect_identical(rng_stream(), before)
}))

test_that("an unseeded plug-in does not depend on how a covariate is written (#223)", rng_guard({
  cases <- list(gaussian = list(), xm = list(xm = TRUE))
  for (nm in names(cases)) {
    random <- do.call(rng_extract, c(list(rng_term), cases[[nm]]))
    plain <- do.call(rng_extract, c(list("C"), cases[[nm]]))
    set.seed(5)
    r <- pmed(random, method = "plugin")@estimate
    set.seed(5)
    p <- pmed(plain, method = "plugin")@estimate
    expect_equal(r, p, tolerance = 1e-10, info = nm)
  }
}))

test_that("the separation check keeps the stream (#223)", rng_guard({
  ex <- rng_extract(rng_term, y = "B")
  local_mocked_bindings(.pmed_parametric_boot = function(extract, ...) {
    seen <<- rng_stream()
    stop("reached")
  })
  seen <- NULL
  set.seed(5)
  before <- rng_stream()
  expect_error(pmed(ex, method = "parametric_bootstrap", n_boot = 5), "reached")
  expect_identical(seen, before)
}))

test_that("single-mediator MBCO keeps the stream (#223)", rng_guard({
  skip_if_not_installed("nloptr")
  plain <- rng_extract("C")
  expect_stream_kept(pmed(plain, method = "mbco"))
  ex <- rng_extract(rng_term)
  expect_stream_kept(pmed(ex, method = "mbco"))
  exx <- rng_extract(rng_term, xm = TRUE)
  expect_stream_kept(pmed(exx, method = "mbco"))
}))

test_that("the stream is kept when the check stops (#223)", rng_guard({
  bad <- rng_extract(rng_term, weights = rep(c(0.2, 3), 100))
  expect_stream_kept(expect_error(pmed(bad, method = "plugin"), "does not reproduce it"))
  badx <- rng_extract(rng_term, xm = TRUE, weights = rep(c(0.2, 3), 100))
  expect_stream_kept(expect_error(pmed(badx, method = "plugin"), "does not support weighted fits"))
}))

rng_parallel <- function(term, d = rng_data(), weights = NULL) {
  d$w <- if (is.null(weights)) 1 else weights
  fits <- lapply(list(M = c("X", term), M2 = "X", Y = c("X", "M", "M2", term)), identity)
  fit <- function(resp) {
    f <- stats::reformulate(fits[[resp]], response = resp)
    environment(f) <- environment()
    if (is.null(weights)) stats::lm(f, d) else stats::lm(f, d, weights = w)
  }
  extract_unrecorded(fit("M"), model_y = fit("Y"), treatment = "X",
                            mediator = c("M", "M2"), mediator_models = list(fit("M2")),
                            structure = "parallel", data = d)
}

test_that("a parallel plug-in and MBCO keep the stream for the whole call (#223)", {
  rng_guard({
    for (term in c("C", rng_term)) {
      ex <- rng_parallel(term)
      expect_stream_kept(pmed(ex, method = "plugin"))
    }
    ex <- rng_parallel(rng_term)
    expect_stream_kept(suppressWarnings(pmed(ex, method = "mbco")))
  })
})

test_that("the parallel checks keep the stream the bootstrap sees (#223)", {
  rng_guard({
    ex <- rng_parallel(rng_term)
    seen <- NULL
    stop_here <- function(extract, ...) {
      seen <<- rng_stream()
      stop("reached")
    }
    local_mocked_bindings(.pmed_parallel_parametric_boot = stop_here,
                          .pmed_parallel_nonparametric_boot = stop_here)
    for (m in c("parametric_bootstrap", "nonparametric_bootstrap")) {
      seen <- NULL
      set.seed(5)
      before <- rng_stream()
      expect_error(pmed(ex, method = m, n_boot = 5), "reached")
      expect_identical(seen, before, info = m)
    }
  })
})

test_that("a stopped parallel check keeps the stream (#223)", {
  rng_guard({
    bad <- rng_parallel(rng_term, weights = rep(c(0.2, 3), 100))
    expect_stream_kept(expect_error(pmed(bad, method = "plugin"), "does not reproduce it"))
    expect_stream_kept(expect_error(pmed(bad, method = "mbco"), "does not reproduce"))
  })
})

test_that("the sensitivity function keeps the stream (#223)", {
  rng_guard({
    ex <- rng_extract(rng_term)
    expect_stream_kept(pmed_probability_sensitivity(ex))
    bad <- rng_extract(rng_term, weights = rep(c(0.2, 3), 100))
    expect_stream_kept(expect_error(pmed_probability_sensitivity(bad), "unweighted fits only"))
  })
})

test_that("the parallel MBCO starts are fixed and keep the stream (#223)", {
  rng_guard({
    expect_stream_kept(.mbco_parallel_starts(c(0, 1), n_extra = 2L))
    set.seed(1)
    first <- .mbco_parallel_starts(c(0, 1), n_extra = 2L)
    set.seed(2)
    expect_identical(.mbco_parallel_starts(c(0, 1), n_extra = 2L), first)
    expect_length(unique(first), 3L)
  })
})

test_that("the computation itself still advances the stream (#223)", {
  rng_guard({
    exs <- list(single = rng_extract("C"), parallel = rng_parallel("C"))
    for (nm in names(exs)) {
      ms <- c("plugin", "parametric_bootstrap", "nonparametric_bootstrap",
              if (nm == "single") "model_bootstrap")
      for (m in ms) {
        set.seed(5)
        before <- rng_stream()
        suppressWarnings(pmed(exs[[nm]], method = m, n_boot = 5))
        # A plug-in from a formula draws nothing.
        expect_identical(identical(rng_stream(), before), m == "plugin", info = paste(nm, m))
        if (nm == "single" && m == "plugin") {
          suppressWarnings(pmed(exs[[nm]], method = m, evaluator = "simulate"))
          expect_false(identical(rng_stream(), before), info = paste(nm, m, "simulate"))
        }
      }
    }
  })
})

test_that("the natural indirect effect does not move the stream", rng_guard({
  # Its design is rebuilt from the data, which draws random numbers here.
  ex <- rng_extract(rng_term, y = "B")
  after <- function() {
    set.seed(5)
    pmed(ex, method = method, n_boot = 3L, n_sim = 20)
    rng_stream()
  }
  for (method in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "model_bootstrap")) {
    without <- with_mocked_bindings(after(), .nie_fit = function(...) 0, .package = "probmed")
    expect_identical(after(), without)
  }
}))
