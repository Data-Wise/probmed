# A Gaussian equation without a residual SD was simulated with SD 0, so P_med came out as exactly
# 0 or 1. A missingmed pooled object is such an extract: it keeps no residual SDs and no data.

sd_data <- function(n = 200) {
  withr::with_seed(74, {
    d <- data.frame(X = stats::rbinom(n, 1, 0.5))
    d$M <- 0.5 * d$X + stats::rnorm(n)
    d$Y <- 0.3 * d$M + 0.2 * d$X + stats::rnorm(n)
    d$B <- stats::rbinom(n, 1, stats::plogis(0.4 * d$M))
    d$BM <- stats::rbinom(n, 1, stats::plogis(0.4 * d$X))
    d
  })
}

# An lm()/glm() extract as a pooled object leaves it: no data, and the SDs in `drop` missing.
sd_extract <- function(drop = character(), to = NULL, m = "M", y = "Y") {
  d <- sd_data()
  fam <- function(v) if (v %in% c("B", "BM")) stats::binomial() else stats::gaussian()
  ex <- medfit::extract_mediation(
    stats::glm(stats::reformulate("X", m), family = fam(m), data = d),
    model_y = stats::glm(stats::reformulate(c("X", m), y), family = fam(y), data = d),
    treatment = "X", mediator = m
  )
  ex@data <- NULL
  for (nm in drop) S7::prop(ex, nm) <- to
  ex
}

sd_pmed <- function(ex, method = "plugin", ...) {
  suppressWarnings(pmed(ex, x_ref = 0, x_value = 1, method = method, n_boot = 20, n_sim = 500, ...))
}

test_that("a Gaussian model without a residual SD stops and is named", {
  for (method in c("plugin", "parametric_bootstrap")) {
    expect_error(sd_pmed(sd_extract("sigma_m"), method), "SD of the mediator model, .*`sigma_m`")
    expect_error(sd_pmed(sd_extract("sigma_y"), method), "SD of the outcome model, .*`sigma_y`")
    expect_error(sd_pmed(sd_extract(c("sigma_m", "sigma_y")), method),
                 "SD of the mediator and outcome models, .*`sigma_m`, `sigma_y`")
  }
})

test_that("an infinite residual SD stops", {
  expect_error(sd_pmed(sd_extract("sigma_y", Inf)), "no valid `sigma_y`")
})

test_that("extracts with their residual SDs still run, an SD of 0 included", {
  expect_gt(sd_pmed(sd_extract(), seed = 1)@estimate, 0.5)
  expect_lt(sd_pmed(sd_extract(), seed = 1)@estimate, 0.6)
  # Without mediator noise P_med is pnorm(a * b / (sqrt(2) * sigma_y)).
  ex <- sd_extract("sigma_m", 0)
  got <- suppressWarnings(pmed(ex, x_ref = 0, x_value = 1, method = "plugin", n_sim = 2e5, seed = 1))
  expect_equal(got@estimate, stats::pnorm(ex@a_path * ex@b_path / (sqrt(2) * ex@sigma_y)), tolerance = 0.01)
})

test_that("a binary equation needs no residual SD, but its Gaussian partner does", {
  both <- sd_extract(c("sigma_m", "sigma_y"), m = "BM", y = "B")
  expect_no_error(sd_pmed(both))
  expect_no_error(sd_pmed(sd_extract("sigma_y", y = "B")))
  expect_no_error(sd_pmed(sd_extract("sigma_m", m = "BM")))
  expect_error(sd_pmed(sd_extract("sigma_m", y = "B")), "SD of the mediator model")
  expect_error(sd_pmed(sd_extract("sigma_y", m = "BM")), "SD of the outcome model")
})

test_that("the stop comes before any random draw", {
  for (method in c("plugin", "parametric_bootstrap")) {
    set.seed(5)
    before <- .Random.seed
    expect_error(sd_pmed(sd_extract("sigma_y"), method, seed = 9), "`sigma_y`")
    expect_identical(.Random.seed, before)
  }
})

test_that("only methods that use the extract's residual SDs need them", {
  skip_if_not_installed("lavaan")
  fit <- lavaan::sem("M ~ X\nY ~ M + X", sd_data())
  whole <- medfit::extract_mediation(fit, treatment = "X", mediator = "M", outcome = "Y")
  bare <- whole
  bare@sigma_m <- bare@sigma_y <- NULL
  set.seed(5)
  before <- .Random.seed
  expect_error(sd_pmed(bare, "model_bootstrap", seed = 9), "SD of the mediator and outcome models")
  expect_identical(.Random.seed, before)
  expect_error(sd_pmed(bare, "mbco"), "carries no residual SD")
  # The nonparametric bootstrap takes the residual SDs from its refits.
  boot <- function(ex) sd_pmed(ex, "nonparametric_bootstrap", seed = 3)@boot_estimates
  expect_identical(boot(bare), boot(whole))
  # With too few valid draws the nonparametric bootstrap falls back on the plug-in estimate.
  local_mocked_bindings(.refit_design = function(extract) {
    design <- list(m = cbind("(Intercept)" = 1, X = sd_data()$X))
    design$y <- cbind(design$m, M = replace(sd_data()$M, -(1:3), 0))
    design$y[4:200, "M"] <- 0
    design
  })
  expect_error(sd_pmed(bare, "nonparametric_bootstrap", seed = 3), "SD of the mediator and outcome models")
})
