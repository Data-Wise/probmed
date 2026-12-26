# A base function masked when the model was fitted (GitHub #210). The design
# rebuilt from the stored data uses base R, so it differs from the fitted one;
# every path that rebuilds the design must stop rather than resample a
# different model. The refit checks of #209 (single mediator, X:M) and of the
# parallel path do this.

mf_data <- function(n = 300, seed = 210) {
  set.seed(seed)
  d <- data.frame(X = stats::rbinom(n, 1, 0.5), C = stats::runif(n, 1, 5))
  d$M <- 0.5 * d$X + 0.3 * log(d$C) + stats::rnorm(n)
  d$M2 <- 0.4 * d$X + stats::rnorm(n)
  d$Y <- 0.4 * d$M + 0.3 * d$M2 + 0.2 * d$X + 0.2 * log(d$C) + stats::rnorm(n)
  d$Mb <- stats::rbinom(n, 1, stats::plogis(0.6 * d$X + 0.3 * log(d$C)))
  d$Yb <- stats::rbinom(n, 1, stats::plogis(0.5 * d$M + 0.2 * d$X + 0.3 * log(d$C)))
  d
}

# Fit inside an environment where `log` is not base::log.
mf_fit_masked <- function(expr) {
  env <- new.env(parent = parent.frame())
  env$log <- function(x) x^2 / 10
  eval(substitute(expr), env)
}

mf_run <- function(ex, method) {
  pmed(ex, method = method, n_boot = 10, n_sim = 200, seed = 1)
}

test_that("the masked function changes the rebuilt column (the #210 premise)", {
  d <- mf_data()
  fit <- mf_fit_masked(stats::lm(M ~ X + log(C), d))
  expect_false(isTRUE(all.equal(stats::model.matrix(fit)[, "log(C)"],
                                .design_column("log(C)", d))))
})

test_that("a single-mediator extract fitted with a masked function stops on every method", {
  d <- mf_data()
  ex <- mf_fit_masked(medfit::extract_mediation(
    stats::lm(M ~ X + log(C), d), treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M + log(C), d), data = d))
  for (m in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap",
              "mbco", "model_bootstrap")) {
    msg <- tryCatch(mf_run(ex, m), error = conditionMessage)
    expect_match(msg, "refitted coefficients differ", info = m)
    expect_match(msg, "redefined when the model was fitted", info = m)
  }
  exb <- mf_fit_masked(medfit::extract_mediation(
    stats::glm(Mb ~ X + log(C), stats::binomial(), d), treatment = "X", mediator = "Mb",
    model_y = stats::glm(Y ~ X + Mb + log(C), stats::gaussian(), d), data = d))
  for (m in c("nonparametric_bootstrap", "model_bootstrap")) {
    expect_error(mf_run(exb, m), "refitted coefficients differ", info = m)
  }
  exy <- mf_fit_masked(medfit::extract_mediation(
    stats::lm(M ~ X + log(C), d), treatment = "X", mediator = "M",
    model_y = stats::glm(Yb ~ X + M + log(C), stats::binomial(), d), data = d))
  for (m in c("nonparametric_bootstrap", "model_bootstrap")) {
    expect_error(mf_run(exy, m), "refitted coefficients differ", info = m)
  }
})

test_that("the same extract fitted with base log() runs", {
  d <- mf_data()
  ex <- medfit::extract_mediation(
    stats::lm(M ~ X + log(C), d), treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M + log(C), d), data = d)
  expect_no_error(res <- mf_run(ex, "nonparametric_bootstrap"))
  expect_true(isTRUE(res@diagnostics$refit_verified))
})

test_that("an X:M extract fitted with a masked function stops", {
  d <- mf_data()
  ex <- mf_fit_masked(medfit::extract_mediation(
    stats::lm(M ~ X + log(C), d), treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M + X:M + log(C), d), data = d))
  for (m in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap",
              "mbco", "model_bootstrap")) {
    msg <- tryCatch(mf_run(ex, m), error = conditionMessage)
    expect_match(msg, "refitted coefficients differ", info = m)
    expect_match(msg, "redefined when the model was fitted", info = m)
  }
  # Control: the same X:M fit with base log() runs.
  ok <- medfit::extract_mediation(
    stats::lm(M ~ X + log(C), d), treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M + X:M + log(C), d), data = d)
  expect_no_error(mf_run(ok, "nonparametric_bootstrap"))
})

test_that("a parallel extract fitted with a masked function stops on every method", {
  d <- mf_data()
  ex <- mf_fit_masked(medfit::extract_mediation(
    object = stats::lm(M ~ X + log(C), d),
    model_y = stats::lm(Y ~ X + M + M2 + log(C), d),
    treatment = "X", mediator = c("M", "M2"),
    mediator_models = list(stats::lm(M2 ~ X + log(C), d)),
    structure = "parallel", data = d))
  for (m in c("nonparametric_bootstrap", "mbco")) {
    expect_error(mf_run(ex, m), "does not reproduce the supplied a and b paths", info = m)
    expect_error(mf_run(ex, m), "redefined when the model was fitted", info = m)
  }
  # The plug-in and parametric bootstrap read only the stored coefficients; the
  # refit check stops them too (#218).
  for (m in c("plugin", "parametric_bootstrap")) {
    expect_error(mf_run(ex, m), "redefined when the model was fitted", info = m)
  }
  # The residual-correlation diagnostic must not use the rebuilt (different)
  # mediator models.
  expect_warning(res <- probmed:::.pmed_parallel_residual_check(
    probmed:::.pmed_parallel_plugin(ex, 0, 1), ex, 0, 1), "could not check whether the mediator residuals")
  expect_false(res@diagnostics$parallel$residual_correlation_checked)
  expect_match(res@diagnostics$parallel$reason, "do not reproduce the extract's a paths")
  # Control: the same parallel fit with base log() passes both checks.
  ok <- medfit::extract_mediation(
    object = stats::lm(M ~ X + log(C), d),
    model_y = stats::lm(Y ~ X + M + M2 + log(C), d),
    treatment = "X", mediator = c("M", "M2"),
    mediator_models = list(stats::lm(M2 ~ X + log(C), d)),
    structure = "parallel", data = d)
  expect_no_error(res <- mf_run(ok, "nonparametric_bootstrap"))
  expect_true(res@diagnostics$parallel$residual_correlation_checked)
})
