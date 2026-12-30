# confint() and as.data.frame() for PmedResult (#195). Spec: tasks/SPEC-191-195-nie-and-methods-2026-12-22.md, part B.
# Called with their packages, so that the registered methods are tested and not a copy inside the namespace.

ci_of <- function(...) stats::confint(...)
df_of <- function(...) base::as.data.frame(...)

rm_data <- function(n = 100, seed = 195) {
  set.seed(seed)
  d <- data.frame(X = rep(0:1, n / 2))
  d$M <- 0.6 * d$X + stats::rnorm(n)
  d$Y <- 0.5 * d$M + 0.2 * d$X + stats::rnorm(n)
  d$Yb <- stats::rbinom(n, 1, stats::plogis(0.8 * d$M))
  d
}
rm_fit <- function(method = "parametric_bootstrap", y = Y ~ X + M, ..., n_boot = 40L) {
  pmed(y, formula_m = M ~ X, data = rm_data(), treatment = "X", mediator = "M", method = method, n_boot = n_boot, seed = 1, ...)
}
rm_old <- function(case, version = "0.7.6") {
  readRDS(test_path("fixtures", paste0("results-probmed-", version, ".rds")))$results[[case]]
}
rm_with <- function(x, ...) {
  S7::props(x) <- list(...)
  x
}

test_that("as.data.frame() gives one row for each effect", {
  for (r in list(rm_fit(), rm_fit(y = Yb ~ X + M, family_y = stats::binomial(), ci_level = 0.8), rm_fit("plugin"))) {
    d <- expect_no_warning(df_of(r))
    expect_identical(d, data.frame(
      effect = c("p_med", "nie"), estimate = c(r@estimate, r@nie_estimate), ci_lower = unname(c(r@ci_lower, r@nie_ci_lower)),
      ci_upper = unname(c(r@ci_upper, r@nie_ci_upper)), ci_level = r@ci_level, method = r@method, n_boot = r@n_boot
    ))
    expect_identical(df_of(r, row.names = c("a", "b"), optional = TRUE), d)
  }
})

test_that("as.data.frame() works for results of older versions, with no NIE", {
  for (version in c("0.7.1", "0.7.6")) {
    for (case in c("plugin", "parametric", "nonparametric", "binary", "interaction")) {
      r <- rm_old(case, version)
      d <- expect_no_warning(df_of(r))
      expect_identical(d$estimate, c(r@estimate, NA))
      expect_identical(d$ci_lower, c(unname(r@ci_lower), NA))
    }
  }
})

test_that("results of 0.8.0 give their stored intervals", {
  for (case in c("parametric", "nonparametric", "binary", "interaction")) {
    r <- rm_old(case, "0.8.0")
    want <- unname(c(r@ci_lower, r@nie_ci_lower, r@ci_upper, r@nie_ci_upper))
    expect_true(all(is.finite(want)))
    expect_identical(c(unname(expect_no_warning(ci_of(r)))), want)
    d <- expect_no_warning(df_of(r))
    expect_identical(d$estimate, c(r@estimate, r@nie_estimate))
    expect_identical(c(d$ci_lower, d$ci_upper), want)
  }
})

test_that("confint() returns the stored limits at the stored level", {
  for (level in c(0.95, 0.8)) {
    r <- rm_fit(ci_level = level)
    ci <- expect_no_warning(ci_of(r))
    a <- (1 - level) / 2
    expect_identical(ci, matrix(unname(c(r@ci_lower, r@nie_ci_lower, r@ci_upper, r@nie_ci_upper)), 2,
                                dimnames = list(c("p_med", "nie"), paste(c(100 * a, 100 * (1 - a)), "%"))))
    expect_identical(ci_of(r, level = level + 5e-9), ci)
  }
  # As stats::confint() names them.
  d <- rm_data()
  expect_identical(colnames(ci_of(rm_fit())), colnames(ci_of(stats::lm(Y ~ X, d))))
  for (level in c(0.999, 0.12345)) {
    expect_identical(colnames(ci_of(rm_fit(), level = level)), colnames(ci_of(stats::lm(Y ~ X, d), level = level)))
  }
})

test_that("parm selects effects by name or number, in its order", {
  r <- rm_fit()
  ci <- ci_of(r)
  expect_identical(ci_of(r, "nie"), ci["nie", , drop = FALSE])
  expect_identical(ci_of(r, 1), ci["p_med", , drop = FALSE])
  expect_identical(ci_of(r, c("nie", "p_med")), ci[2:1, ])
  expect_identical(ci_of(r, 2:1), ci[2:1, ])
  for (bad in list("ie", c("nie", "nie"), character(0), NA_character_, NA_real_, 0, 3, 1.5, c(1, 1), -1, TRUE, NULL, list(1), Inf)) {
    expect_error(ci_of(r, bad), "`parm`", fixed = TRUE)
  }
})

test_that("another level uses the draws of the requested effects", {
  for (r in list(rm_fit(), rm_fit("nonparametric_bootstrap"), rm_fit("model_bootstrap", y = Yb ~ X + M, family_y = stats::binomial()))) {
    ci <- expect_no_warning(ci_of(r, level = 0.5))
    q <- function(v) stats::quantile(v, c(0.25, 0.75), names = FALSE)
    expect_equal(unname(ci), rbind(q(r@boot_estimates), q(r@nie_boot_estimates)), tolerance = 1e-14)
    expect_identical(dimnames(ci), list(c("p_med", "nie"), c("25 %", "75 %")))
  }
})

test_that("a level close to the stored one is another level", {
  r <- rm_fit()
  ci <- ci_of(r, level = 0.949)
  expect_equal(unname(ci["p_med", ]), stats::quantile(r@boot_estimates, c(0.0255, 0.9745), names = FALSE), tolerance = 1e-14)
  expect_false(any(ci == ci_of(r)))
  skip_if_not_installed("nloptr")
  expect_error(ci_of(rm_fit("mbco"), level = 0.95 + 1e-7), "MBCO limits exist only for the level")
})

test_that("another level stops when a requested effect lacks a draw", {
  r <- rm_fit()
  one <- rm_with(r, nie_boot_estimates = replace(r@nie_boot_estimates, 3, NA))
  expect_error(ci_of(one, level = 0.5), "draw")
  expect_error(ci_of(one, "nie", level = 0.5), "draw")
  expect_equal(ci_of(one, "p_med", level = 0.5), ci_of(r, "p_med", level = 0.5))
  expect_error(ci_of(rm_with(r, boot_estimates = r@boot_estimates[-1]), level = 0.5), "draw")
  expect_error(ci_of(rm_with(r, boot_estimates = numeric(0)), level = 0.5), "draw")
  expect_error(ci_of(rm_with(r, boot_estimates = replace(r@boot_estimates, 1, Inf)), level = 0.5), "draw")
  # The stored level does not need the draws.
  expect_no_error(ci_of(one))
  old <- rm_old("parametric")
  expect_error(ci_of(old, "nie", level = 0.5), "0.8.0", fixed = TRUE)
  expect_error(ci_of(old, level = 0.5), "0.8.0", fixed = TRUE)
  expect_equal(unname(ci_of(old, "p_med", level = 0.5)[1, ]), stats::quantile(old@boot_estimates, c(0.25, 0.75), names = FALSE))
  expect_identical(unname(ci_of(old, "nie")[1, ]), c(NA_real_, NA_real_))
})

test_that("confint() checks parm, then the plug-in, then level", {
  plug <- rm_fit("plugin")
  expect_error(ci_of(plug, "ie", level = 2), "`parm`", fixed = TRUE)
  expect_error(ci_of(plug, level = 2), "plugin", fixed = TRUE)
  expect_error(ci_of(plug), "plugin", fixed = TRUE)
  for (bad in list(0, 1, -1, 2, NA_real_, NaN, Inf, c(0.9, 0.95), numeric(0), "0.95", NULL, TRUE)) {
    expect_error(ci_of(rm_fit(), level = bad), "`level`", fixed = TRUE)
  }
})

test_that("MBCO: stored level only, silent when both limits were verified", {
  skip_if_not_installed("nloptr")
  r <- rm_fit("mbco")
  expect_identical(unname(expect_no_warning(ci_of(r))[, 1]), c(r@ci_lower, r@nie_ci_lower))
  expect_no_warning(df_of(r))
  expect_error(ci_of(r, level = 0.9), "MBCO limits exist only for the level.*ci_level = 0.9")
  expect_no_warning(df_of(rm_old("mbco")))
})

# Runs `expr` and returns its warnings.
warned <- function(expr) {
  out <- character(0)
  withCallingHandlers(expr, warning = function(w) {
    out <<- c(out, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  out
}

test_that("a requested MBCO limit that was not verified gives one warning", {
  skip_if_not_installed("nloptr")
  r <- rm_fit("mbco")
  dg <- r@diagnostics
  dg$pmed$verified <- FALSE
  dg$pmed$status <- "truncated"
  p <- rm_with(r, diagnostics = dg)
  for (w in list(warned(ci_of(p)), warned(ci_of(p, "p_med")), warned(df_of(p)))) {
    expect_length(w, 1L)
    expect_match(w, "P_med.*not verified.*truncated")
  }
  expect_length(warned(ci_of(p, "nie")), 0L)
  dg <- r@diagnostics
  dg$nie <- list(status = "failed", reason = "why")
  n <- rm_with(r, diagnostics = dg, nie_ci_lower = NA_real_, nie_ci_upper = NA_real_)
  for (w in list(warned(ci_of(n)), warned(ci_of(n, "nie")), warned(df_of(n)))) {
    expect_length(w, 1L)
    expect_match(w, "natural indirect effect.*why")
  }
  expect_length(warned(ci_of(n, "p_med")), 0L)
  expect_match(warned(ci_of(n, "nie")), "is not reported")
  # Finite limits that were not verified.
  expect_match(warned(ci_of(rm_with(r, diagnostics = dg), "nie")), "was not verified")
  both <- rm_with(p, diagnostics = utils::modifyList(p@diagnostics, list(nie = dg$nie)))
  expect_length(warned(ci_of(both)), 1L)
  expect_match(warned(ci_of(both)), "P_med.*natural indirect effect")
})

test_that("P_med limits of parallel MBCO warn when an older version made them, and only then", {
  skip_if_not_installed("nloptr")
  for (version in c("0.7.1", "0.7.6", "0.8.0", "0.11.1")) {
    x <- rm_old("parallel_mbco", version)
    for (w in list(warned(ci_of(x)), warned(ci_of(x, "p_med")), warned(df_of(x)))) {
      expect_length(w, 1L)
      expect_match(w, "too narrow.*#248")
    }
    expect_no_match(warned(df_of(x)), "natural indirect effect")
  }
  for (version in c("0.8.0", "0.11.1")) {
    x <- rm_old("parallel_mbco", version)
    expect_match(warned(ci_of(x, "nie")), "natural indirect effect.*can be too narrow, GitHub #248")
    expect_length(warned(ci_of(x, "nie")), 1L)
  }
  ex <- extract_parallel(generate_parallel_data(n = 100, seed = 8))
  r <- pmed(ex, method = "mbco")
  expect_true(r@diagnostics$pmed$verified && r@diagnostics$ie$verified)
  expect_identical(c(unname(expect_no_warning(ci_of(r)))), c(r@ci_lower, r@nie_ci_lower, r@ci_upper, r@nie_ci_upper))
  expect_no_warning(df_of(r))
  expect_no_warning(ci_of(pmed(ex, method = "parametric_bootstrap", n_boot = 20L, seed = 1)))
})

test_that("confint() warns with the reason for a bootstrap NIE interval that is withheld", {
  r <- rm_fit()
  dg <- r@diagnostics
  dg$nie <- list(status = "nonfinite", reason = "the NIE of a draw is not finite")
  x <- rm_with(r, diagnostics = dg, nie_ci_lower = NA_real_, nie_ci_upper = NA_real_)
  expect_match(warned(ci_of(x)), "the NIE of a draw is not finite")
  expect_length(warned(ci_of(x, "p_med")), 0L)
  expect_no_warning(df_of(x))
})

test_that("confint() says why the P_med interval of an incomplete bootstrap is missing", {
  i <- 0
  real <- probmed:::.pmed_exact
  r <- with_mocked_bindings(rm_fit("nonparametric_bootstrap"), .pmed_exact = function(...) {
    i <<- i + 1
    if (i == 2) c(pmed = NA_real_, nie = NA_real_) else real(...)
  }, .package = "probmed")
  expect_identical(r@diagnostics$interval_status, "bootstrap_incomplete")
  why <- "is not reported: fewer than 99% valid draws."
  p_med <- paste("The P_med interval", why)
  nie <- paste("The interval of the natural indirect effect", why)
  expect_identical(warned(ci <- ci_of(r)), paste(p_med, nie))
  expect_true(all(is.na(ci)))
  expect_identical(warned(ci_of(r, "p_med")), p_med)
  expect_identical(warned(ci_of(r, "nie")), nie)
  # In a table the NA itself shows it.
  expect_no_warning(df_of(r))
})
