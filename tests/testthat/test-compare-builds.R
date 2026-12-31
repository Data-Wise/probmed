# Pure pieces of scripts/compare-builds.R (plan task P1b). The script needs two installed builds and is run by hand.

script <- testthat::test_path("..", "..", "scripts", "compare-builds.R")
skip_if_not(file.exists(script), "scripts/ is not available (installed or built package)")
source(script, local = TRUE)

cb_one <- function(...) list(case = c(list("<outcome>" = "result"), list(...)))

test_that("equal results give no difference", {
  x <- cb_one(estimate = 0.5, diagnostics = list(status = "ok", n = NULL, empty = list()))
  expect_identical(nrow(cb_compare(x, x)), 0L)
})

test_that("changed values, types, names and missing positions are found", {
  old <- cb_one(v = c(a = 1, b = NA))
  for (v in list(c(a = 1 + 1e-15, b = NA), c(1, NA), c(a = 1L, b = NA), c(a = NA, b = 1), c(a = 1, b = NaN))) {
    d <- cb_compare(old, cb_one(v = v))
    expect_identical(d$what, "changed")
    expect_identical(d$path, "v")
  }
})

test_that("only allowed additions pass", {
  old <- cb_one(estimate = 0.5, diagnostics = list(a = 1))
  new <- cb_one(estimate = 0.5, diagnostics = list(a = 1, evaluator = "simulate"), nie = list(x = 1), nie2 = 1)
  expect_setequal(cb_compare(old, new)$path, c("diagnostics$evaluator", "nie$x", "nie2"))
  expect_identical(cb_compare(old, new, c("diagnostics$evaluator", "nie"))$path, "nie2")
  # An allowed path may be new; it may not change or disappear.
  expect_identical(cb_compare(new, old, c("diagnostics$evaluator", "nie", "nie2"))$what, rep("lost", 3))
  changed <- cb_one(estimate = 0.6, diagnostics = list(a = 1))
  expect_identical(cb_compare(old, changed, "estimate")$what, "changed")
})

test_that("a call that stops in one build is one difference", {
  stop <- list(case = list("<outcome>" = "error", message = "no", class = "simpleError"))
  d <- cb_compare(cb_one(estimate = 0.5, ci_lower = 0.4), stop)
  expect_identical(d$path, "<outcome>")
  expect_match(d$new, "error: no", fixed = TRUE)
  expect_identical(cb_compare(stop, stop[0])$what, "case missing")
  stop2 <- stop
  stop2$case$message <- "other text"
  expect_identical(cb_compare(stop, stop2)$path, "message")
})

test_that("models are compared by content, without environments", {
  f <- function() {
    d <- data.frame(X = 1:4, M = c(1, 3, 2, 5))
    list(formula = M ~ X, terms = stats::terms(M ~ X), data = d, g = factor(c("a", "b")), link = stats::binomial())
  }
  expect_false(identical(f(), f()))
  expect_identical(cb_plain(f()), cb_plain(f()))
  a <- b <- f()
  levels(b$g) <- c("a", "z")
  expect_identical(cb_compare(cb_one(m = cb_plain(a)), cb_one(m = cb_plain(b)))$path, "m$g$<attributes>$levels")
})

test_that("a result is copied without its call, and a used random number is seen", {
  saved <- readRDS(testthat::test_path("fixtures", "results-probmed-0.7.6.rds"))$results$binary
  expect_false(is.null(saved@call))
  run <- function(k) {
    cb_run(function() {
      stats::runif(k)
      saved
    })
  }
  a <- run(1)
  b <- run(2)
  expect_false("call" %in% names(a$result))
  expect_identical(a$result$estimate, saved@estimate)
  expect_identical(a$result, b$result)
  expect_false(identical(a$other$next_draws, b$other$next_draws))
  e <- cb_run(function() stop("no"))
  expect_identical(e$result$message, "no")
})

test_that("--simulate reaches the calls that can simulate P_med, and no others", {
  expect_true(cb_simulates(FALSE, "plugin"))
  expect_false(cb_simulates(FALSE, "mbco"))
  expect_false(cb_simulates(TRUE, "plugin"))
  f <- cb_simulating(function(object, ...) list(...))
  one <- medfit::extract_mediation(stats::lm(M ~ X, d <- data.frame(X = 1:9, M = (1:9)^2, Y = sin(1:9))),
                                   model_y = stats::lm(Y ~ X + M, d), treatment = "X", mediator = "M")
  expect_identical(f(one, n_boot = 3), list(n_boot = 3, method = "parametric_bootstrap", evaluator = "simulate"))
  expect_identical(f(Y ~ X, method = "plugin")$evaluator, "simulate")
  expect_identical(f(one, method = "mbco"), list(method = "mbco"))
  par <- extract_parallel(generate_parallel_data(n = 60, seed = 8))
  expect_identical(f(par, method = "plugin"), list(method = "plugin"))
})

test_that("a named value may change in the named calls only, and then it must", {
  two <- function(p, q) list("gg / boot" = list("<outcome>" = "result", ci = p), "bb / boot" = list("<outcome>" = "result", ci = q))
  rule <- list(cb_change_rule("^gg::ci,nie"))
  expect_identical(nrow(cb_compare(two(1, 1), two(2, 1), change = rule)), 0L)
  expect_identical(cb_compare(two(1, 1), two(2, 2), change = rule)$case, "bb / boot")
  expect_identical(cb_compare(two(1, 1), two(1, 1), change = rule)$what, "no expected change")
  expect_error(cb_change_rule("gg"), "CALLS")
  # Other random numbers alone are not the expected change of a result.
  moved <- function(n) list("gg / boot" = list("<outcome>" = "result", ci = 1, rng = n, next_draws = n))
  rule <- list(cb_change_rule("^gg::ci,rng,next_draws"))
  expect_identical(cb_compare(moved(1), moved(2), change = rule)$what, "no expected change")
})

test_that("each call keeps its own arguments", {
  made <- NULL
  pmed <- function(...) made <<- list(...)
  environment(cb_cases) <- environment()
  medfit_free <- cb_cases(data.frame(X = 0:1))
  arguments <- function(name) {
    f <- medfit_free[[name]]
    get("args", environment(f))
  }
  expect_identical(arguments("gg / plugin / 0 to 1")$seed, 5)
  expect_null(arguments("gg / plugin / unseeded")$seed)
  expect_null(arguments("xm / plugin / 1 to 0")$outcome_treatment)
  expect_identical(arguments("xm / plugin / 1 to 0 / x_ref")$outcome_treatment, "x_ref")
})
