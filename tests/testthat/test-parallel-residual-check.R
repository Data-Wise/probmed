# The correlated-residual check of parallel models must not be skipped in silence (#247). The check itself
# is the one of 0.7.4: rebuilding more models went wrong in ways the extract cannot reveal.
# Codex review data: residual correlation about -0.94.

residual_check_data <- function(n = 500) {
  set.seed(79)
  X <- stats::rbinom(n, 1, 0.5)
  G <- factor(sample(letters[1:3], n, TRUE))
  u <- stats::rnorm(n)
  C <- stats::rnorm(n)
  M1 <- 0.8 * X + u
  M2 <- 0.7 * X - 0.945 * u + 0.32 * stats::rnorm(n)
  data.frame(X, G, L = G == "b", arm = factor(X), C, M1, M2,
             Y = M1 + M2 + 0.25 * X + 0.4 * stats::rnorm(n))
}

residual_check_extract <- function(d, covariates, x = "X", treatment = x, intercept = TRUE) {
  fit <- function(y, more = NULL) {
    stats::lm(stats::reformulate(c(x, covariates, more), y, intercept = intercept), data = d)
  }
  ms <- c("M1", "M2")
  fits <- lapply(ms, fit)
  ex <- medfit::extract_mediation(fits[[1]], model_y = fit("Y", ms), treatment = treatment, mediator = ms,
                                  mediator_models = fits[2], structure = "parallel", data = d)
  list(ex = ex, r = stats::cor(stats::resid(fits[[1]]), stats::resid(fits[[2]])))
}

correlated <- "probmed_parallel_correlated_residuals"
not_checked <- "could not check whether the mediator residuals are correlated"

count_warnings <- function(expr) {
  w <- list()
  value <- withCallingHandlers(expr, warning = function(e) {
    w[[length(w) + 1L]] <<- e
    invokeRestart("muffleWarning")
  })
  list(value = value, correlated = sum(vapply(w, inherits, logical(1), what = correlated)),
       unchecked = sum(grepl(not_checked, vapply(w, conditionMessage, ""), fixed = TRUE)))
}

test_that("a check that cannot run says so once", {
  d <- residual_check_data()
  no_data <- residual_check_extract(d, "C")$ex
  no_data@data <- NULL
  cases <- list(factor = residual_check_extract(d, "G")$ex, logical = residual_check_extract(d, "L")$ex,
                treatment = residual_check_extract(d, "C", "arm", "arm1")$ex,
                poly = residual_check_extract(d, "poly(C, 2)")$ex, no_data = no_data)
  for (nm in names(cases)) {
    for (method in c("plugin", "parametric_bootstrap")) {
      res <- count_warnings(pmed(cases[[nm]], method = method, n_boot = 20, seed = 1))
      expect_equal(c(res$correlated, res$unchecked), c(0L, 1L), info = paste(nm, method))
      expect_false(res$value@diagnostics$parallel$residual_correlation_checked, info = nm)
    }
  }
})

test_that("a dummy for every treatment level stops, and no intercept with a reference arm is not compared", {
  # Without an intercept the a path can be the mean of an arm, not a difference (#247).
  d <- residual_check_data()
  extract <- function(rhs) {
    fits <- lapply(c("M1", "M2"), function(y) stats::lm(stats::as.formula(paste(y, "~", rhs)), d))
    medfit::extract_mediation(fits[[1]], model_y = stats::lm(Y ~ arm + M1 + M2, d), treatment = "arm1",
                              mediator = c("M1", "M2"), mediator_models = fits[2], structure = "parallel", data = d)
  }
  expect_error(pmed(extract("0 + arm"), method = "plugin"), "a coefficient for every level of the treatment")
  res <- count_warnings(pmed(extract("0 + G + arm"), method = "plugin"))
  expect_equal(c(res$correlated, res$unchecked), c(0L, 1L))
})

test_that("models that can be rebuilt keep the check", {
  d <- residual_check_data()
  d$D <- 2 * d$C
  d$A1 <- d$C
  d$A <- rep(factor(1:3), length.out = nrow(d)) # shares a name with A1
  scores <- matrix(stats::rnorm(7 * nrow(d)), ncol = 7, dimnames = list(NULL, paste0("q", 1:7, "yes")))
  d <- cbind(d, scores, stats::setNames(rep(list(factor(rep(c("no", "yes"), length.out = nrow(d)))), 7), paste0("q", 1:7)))
  for (cv in list("C", "I(C/sd(C))", "pnorm(C)", c("C", "D"), "A1", colnames(scores))) {
    case <- residual_check_extract(d, cv)
    res <- count_warnings(pmed(case$ex, method = "plugin"))
    expect_equal(c(res$correlated, res$unchecked), c(1L, 0L), info = cv[1L])
    expect_equal(res$value@diagnostics$parallel$max_abs_residual_correlation, -case$r, tolerance = 1e-10, info = cv[1L])
  }
  set.seed(4)
  expect_no_warning(pmed(extract_parallel(generate_parallel_data(n = 2000, seed = 4)), method = "plugin"))
})

test_that("a lavaan GLS fit keeps its correlation check", {
  skip_if_not_installed("lavaan")
  # Its residual SDs differ from the refit's by about 13%, its coefficients do not.
  set.seed(232)
  n <- 200
  X <- stats::rnorm(n)
  C <- stats::rnorm(n)
  U <- stats::rnorm(n)
  M1 <- 0.8 * X + 0.4 * C + U
  M2 <- 0.8 * X + 0.2 * C - 0.4 * U + sqrt(0.84) * stats::rnorm(n)
  d <- data.frame(X, C, M1, M2, Y = M1 + M2 + 0.3 * X + 0.3 * C + 0.5 * stats::rnorm(n))
  fit <- lavaan::sem("M1 ~ X + C\nM2 ~ X + C\nY ~ X + M1 + M2 + C", d, estimator = "GLS", meanstructure = TRUE)
  ex <- medfit::extract_mediation(fit, treatment = "X", mediator = c("M1", "M2"), outcome = "Y",
                                  structure = "parallel")
  res <- count_warnings(pmed(ex, method = "plugin"))
  expect_equal(res$correlated, 1L)
  expect_equal(res$value@diagnostics$parallel$max_abs_residual_correlation, 0.3802907, tolerance = 1e-6)
})
