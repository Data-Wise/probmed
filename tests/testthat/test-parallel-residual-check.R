# The correlated-residual check of parallel models must not be skipped in silence (#247).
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

test_that("a factor, a logical covariate and a factor treatment do not switch the check off (#247)", {
  d <- residual_check_data()
  cases <- list(factor = residual_check_extract(d, "G"),
                logical = residual_check_extract(d, "L"),
                treatment = residual_check_extract(d, "C", "arm", "arm1"))
  for (nm in names(cases)) {
    res <- count_warnings(pmed(cases[[nm]]$ex, method = "plugin"))
    dg <- res$value@diagnostics$parallel
    expect_equal(res$correlated, 1L, info = nm)
    expect_equal(res$unchecked, 0L, info = nm)
    expect_true(dg$residual_correlation_checked, info = nm)
    expect_equal(dg$max_abs_residual_correlation, abs(cases[[nm]]$r), tolerance = 1e-10, info = nm)
  }
})

test_that("a model without an intercept is checked without one", {
  set.seed(79)
  n <- 500
  q <- qr.Q(qr(cbind(1, matrix(stats::rnorm(n * 5), n))))[, -1] * sqrt(n)
  # The two means of 3 and -3 stay in the residuals of the fitted equations.
  d <- data.frame(X = q[, 1], C = 1 + q[, 2])
  d$M1 <- d$X + 3 + q[, 3]
  d$M2 <- d$X - 3 + q[, 4]
  d$Y <- d$M1 + d$M2 + 0.25 * d$X + 0.5 * q[, 5]
  case <- residual_check_extract(d, "C", intercept = FALSE)
  expect_equal(case$r, -0.6923077, tolerance = 1e-6)
  res <- count_warnings(pmed(case$ex, method = "plugin"))
  expect_equal(res$correlated, 1L)
  expect_equal(res$value@diagnostics$parallel$max_abs_residual_correlation, -case$r, tolerance = 1e-10)
})

test_that("a check that cannot run says so once", {
  d <- residual_check_data()
  res <- count_warnings(pmed(residual_check_extract(d, "poly(C, 2)")$ex, method = "plugin"))
  expect_equal(c(res$correlated, res$unchecked), c(0L, 1L))
  expect_false(res$value@diagnostics$parallel$residual_correlation_checked)
  ex <- residual_check_extract(d, "C")$ex
  ex@data <- NULL
  res <- count_warnings(pmed(ex, method = "plugin"))
  expect_equal(c(res$correlated, res$unchecked), c(0L, 1L))
})

test_that("a nearly collinear covariate keeps the rank of the fitted model", {
  set.seed(5)
  d <- residual_check_data()
  d$D <- d$C + 1e-8 * stats::rnorm(nrow(d))
  fit <- function(y, more = NULL) {
    stats::lm(stats::reformulate(c("X", "L", "C", "D", more), y), data = d, tol = 1e-11)
  }
  ms <- c("M1", "M2")
  fits <- lapply(ms, fit)
  expect_identical(fits[[1]]$rank, 5L)
  ex <- medfit::extract_mediation(fits[[1]], model_y = fit("Y", ms), treatment = "X", mediator = ms,
                                  mediator_models = fits[2], structure = "parallel", data = d)
  res <- count_warnings(pmed(ex, method = "plugin"))
  expect_equal(res$value@diagnostics$parallel$max_abs_residual_correlation,
               abs(stats::cor(stats::resid(fits[[1]]), stats::resid(fits[[2]]))), tolerance = 1e-6)
})

test_that("independent residuals and a factor covariate give no warning", {
  d <- generate_parallel_data(n = 2000, seed = 4)
  set.seed(4)
  d$G <- factor(sample(letters[1:3], nrow(d), TRUE))
  expect_no_warning(pmed(extract_parallel(d, covariates = "G"), method = "plugin"))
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

test_that("a covariate with other contrasts is not rebuilt as dummies", {
  # Balanced, so the dummy design has the same a paths; only the residuals differ.
  set.seed(19)
  n <- 300
  X <- rep(0:1, n / 2)
  G <- factor(rep(1:3, n / 3))
  stats::contrasts(G, 1) <- c(-1, 0, 1)
  u <- stats::rnorm(n)
  g <- as.numeric(G) - 2
  M1 <- 0.8 * X + 2 * g + u
  M2 <- 0.7 * X + 2 * g - 0.9 * u + 0.35 * stats::rnorm(n)
  case <- residual_check_extract(data.frame(X, G, M1, M2, Y = M1 + M2 + 0.25 * X + 0.4 * stats::rnorm(n)), "G")
  expect_lt(case$r, -0.9)
  res <- count_warnings(pmed(case$ex, method = "plugin"))
  expect_equal(c(res$correlated, res$unchecked), c(0L, 1L))
  expect_false(res$value@diagnostics$parallel$residual_correlation_checked)
})

test_that("transformed and redundant covariates keep the check they had in 0.7.4", {
  d <- residual_check_data()
  d$D <- 2 * d$C
  for (cv in list("I(C/sd(C))", "pnorm(C)", c("C", "D"))) {
    case <- residual_check_extract(d, cv)
    res <- count_warnings(pmed(case$ex, method = "plugin"))
    expect_equal(c(res$correlated, res$unchecked), c(1L, 0L), info = cv[1L])
    expect_equal(res$value@diagnostics$parallel$max_abs_residual_correlation, -case$r, tolerance = 1e-10, info = cv[1L])
  }
})

test_that("a rebuild with the same a path and residual SD but other coefficients is refused", {
  # Dummies in place of the dose contrast turn the residual correlation from -0.58 to +0.58.
  set.seed(89)
  G <- factor(rep(1:3, times = c(40, 80, 120)))
  stats::contrasts(G, 1) <- c(-1, 0, 1)
  n <- length(G)
  X <- rep(0:1, n / 2)
  M1 <- X + c(0, 2, 0)[G] + 0.5 * rep(c(-1, 1, 1, -1), n / 4)
  M2 <- X + c(4, 1, 0)[G] + 0.5 * rep(rep(c(-1, 1), each = 4), n / 8)
  case <- residual_check_extract(data.frame(X, G, M1, M2, Y = M1 + M2 + 0.3 * X + 0.4 * stats::rnorm(n)), "G")
  dummy <- lapply(list(M1, M2), function(y) stats::lm(y ~ X + (G == 1)))
  expect_equal(vapply(dummy, stats::sigma, 1), case$ex@sigma_mediators, tolerance = 1e-10, ignore_attr = TRUE)
  expect_equal(c(case$r, stats::cor(stats::resid(dummy[[1]]), stats::resid(dummy[[2]]))), c(-1, 1) * 0.5819144,
               tolerance = 1e-6)
  res <- count_warnings(pmed(case$ex, method = "plugin"))
  expect_equal(c(res$correlated, res$unchecked), c(0L, 1L))
})

test_that("models without an intercept are rebuilt without one on both routes", {
  # Centered columns, with a transformation that only the formula route can rebuild.
  d <- residual_check_data()
  d[c("X", "C", "M1", "M2", "Y")] <- scale(d[c("X", "C", "M1", "M2", "Y")], scale = FALSE)
  case <- residual_check_extract(d, "I(C/sd(C))", intercept = FALSE)
  res <- count_warnings(pmed(case$ex, method = "plugin"))
  expect_equal(c(res$correlated, res$unchecked), c(1L, 0L))
  expect_equal(res$value@diagnostics$parallel$max_abs_residual_correlation, -case$r, tolerance = 1e-10)
  # An added intercept leaves the a path and the residual SD of M1 unchanged here.
  X <- rep(c(-1, 1), 4)
  C <- rep(0:1, each = 4)
  d <- data.frame(X, C, M1 = 2 * X + (1 - C) + c(-2, -2, 2, 2, -1, -1, 1, 1),
                  M2 = 2 * X + 2 * C + c(-1, 1, 1, -1, 1, -1, -1, 1))
  d$Y <- d$M1 + d$M2 + 0.5 * X + c(1, 1, -1, -1, -2, -2, 2, 2)
  fits <- list(stats::lm(M1 ~ 0 + X + C, d), stats::lm(M2 ~ X, d))
  expect_equal(stats::sigma(fits[[1]]), stats::sigma(stats::lm(M1 ~ X + C, d)))
  ex <- medfit::extract_mediation(fits[[1]], model_y = stats::lm(Y ~ X + M1 + M2, d), treatment = "X",
                                  mediator = c("M1", "M2"), mediator_models = fits[2], structure = "parallel", data = d)
  res <- count_warnings(pmed(ex, method = "plugin"))
  expect_equal(res$correlated, 1L)
  expect_equal(res$value@diagnostics$parallel$max_abs_residual_correlation, 0.2132007, tolerance = 1e-6)
})

test_that("an offset that changes only the residual SD leaves the correlation unchecked", {
  d <- residual_check_data()
  d$o <- stats::resid(stats::lm(stats::rnorm(nrow(d)) ~ X + C, d))
  fit <- function(y, more = NULL, ...) {
    stats::lm(stats::reformulate(c("X", "I(C/sd(C))", more), y), data = d, ...)
  }
  ms <- c("M1", "M2")
  fits <- list(fit("M1", offset = d$o), fit("M2"))
  expect_equal(stats::coef(fits[[1]]), stats::coef(fit("M1")))
  ex <- medfit::extract_mediation(fits[[1]], model_y = fit("Y", ms), treatment = "X", mediator = ms,
                                  mediator_models = fits[2], structure = "parallel", data = d)
  res <- count_warnings(pmed(ex, method = "plugin"))
  expect_equal(c(res$correlated, res$unchecked), c(0L, 1L))
})

test_that("one dummy of a three-level factor, or a dummy that is also another column, is refused", {
  # The first two dose groups swap, so every coefficient and the residual SD agree and the
  # residual correlation changes its sign.
  n <- 240
  X <- rep(0:1, n / 2)
  G <- factor(rep(1:3, each = n / 3))
  e <- rep(c(-1, -1, 1, 1), n / 4)
  M1 <- 0.5 + 0.5 * X + c(0.5, 0.5, 0)[G] + 0.3 * e
  M2 <- 0.5 + 0.5 * X + c(0.6, -0.6, 0)[G] + 0.3 * e
  set.seed(1)
  d <- data.frame(X, G, M1, M2, Y = M1 + M2 + 0.2 * X + 0.4 * stats::rnorm(n))
  one <- list(G = matrix(c(0, 1, 0), 3, 1))
  ms <- c("M1", "M2")
  run <- function(first, d) {
    ex <- medfit::extract_mediation(first, model_y = stats::lm(Y ~ X + M1 + M2, d), treatment = "X", mediator = ms,
                                    mediator_models = list(stats::lm(M2 ~ X, d)), structure = "parallel", data = d)
    res <- count_warnings(pmed(ex, method = "plugin"))
    expect_equal(c(res$correlated, res$unchecked), c(0L, 1L))
  }
  coded <- stats::lm(M1 ~ X + G, d, contrasts = one)
  expect_equal(unname(stats::coef(coded)), unname(stats::coef(stats::lm(M1 ~ X + I(G == 1), d))))
  run(coded, d)
  # With the levels 0, 1 and 2 the name G1 is also one of the two default dummies.
  d0 <- transform(d, G = factor(as.integer(G) %% 3L))
  other <- stats::lm(M1 ~ X + G, d0, contrasts = list(G = matrix(c(0, 0, 1), 3, 1)))
  expect_equal(unname(stats::coef(other)), unname(stats::coef(coded)))
  run(other, d0)
  d$L <- G == 2
  d$LTRUE <- as.numeric(G == 1)
  run(stats::lm(M1 ~ X + L, d), d)
})

test_that("a scaled covariate keeps its check when a row was dropped", {
  # The model scaled C with the dropped row, the rebuild without it: another coefficient of C,
  # the same residuals.
  d <- residual_check_data()
  d$M1 <- d$M1 + 0.5 * d$C
  d$X[7] <- NA
  d$C[7] <- 5
  case <- residual_check_extract(d, "I(C/sd(C))")
  res <- count_warnings(pmed(case$ex, method = "plugin"))
  expect_equal(c(res$correlated, res$unchecked), c(1L, 0L))
  expect_equal(res$value@diagnostics$parallel$max_abs_residual_correlation, -case$r, tolerance = 1e-10)
})

test_that("a complete set of dummy names gives the right correlation under other contrasts", {
  # contr.sum names its columns G1 and G2, as the default dummies of the levels 0, 1 and 2.
  d <- residual_check_data()
  d$G <- factor(d$G, labels = 0:2)
  stats::contrasts(d$G) <- stats::contr.sum(3)
  d$M1 <- d$M1 + as.numeric(d$G)
  case <- residual_check_extract(d, "G")
  expect_true(all(c("m1_G1", "m1_G2") %in% names(case$ex@estimates)))
  res <- count_warnings(pmed(case$ex, method = "plugin"))
  expect_equal(c(res$correlated, res$unchecked), c(1L, 0L))
  expect_equal(res$value@diagnostics$parallel$max_abs_residual_correlation, -case$r, tolerance = 1e-10)
})

test_that("a factor that shares a column's name does not switch a valid check off", {
  # A1 is a score; the unused factor A has a level 1.
  d <- residual_check_data()
  names(d)[names(d) == "C"] <- "A1"
  d$M1 <- d$M1 + 0.5 * d$A1
  d$A <- rep(factor(1:3), length.out = nrow(d))
  d$site <- factor(1 + (d$G == "b"))
  d$site2 <- as.numeric(d$G == "b") - mean(d$G == "b") # another coding of the same column
  for (cv in c("A1", "site2")) {
    case <- residual_check_extract(d, cv)
    res <- count_warnings(pmed(case$ex, method = "plugin"))
    expect_equal(c(res$correlated, res$unchecked), c(1L, 0L), info = cv)
    expect_equal(res$value@diagnostics$parallel$max_abs_residual_correlation, -case$r, tolerance = 1e-10, info = cv)
  }
})

test_that("a dummy for every treatment level gives no comparison of correlated residuals", {
  # Without an intercept the a path is the mean of an arm, not a difference.
  d <- residual_check_data()
  fits <- list(stats::lm(M1 ~ 0 + arm, d), stats::lm(M2 ~ 0 + arm, d))
  ex <- medfit::extract_mediation(fits[[1]], model_y = stats::lm(Y ~ arm + M1 + M2, d), treatment = "arm1",
                                  mediator = c("M1", "M2"), mediator_models = fits[2], structure = "parallel", data = d)
  res <- count_warnings(pmed(ex, method = "plugin"))
  expect_equal(c(res$correlated, res$unchecked), c(0L, 1L))
  expect_match(res$value@diagnostics$parallel$reason, "every level of the treatment")
})

test_that("a saved treatment indicator does not hide that an a path is a group mean", {
  d <- residual_check_data()
  d$arm1 <- as.numeric(d$arm == "1")
  fits <- list(stats::lm(M1 ~ 0 + arm, d), stats::lm(M2 ~ 0 + arm, d))
  ex <- medfit::extract_mediation(fits[[1]], model_y = stats::lm(Y ~ arm + M1 + M2, d), treatment = "arm1",
                                  mediator = c("M1", "M2"), mediator_models = fits[2], structure = "parallel", data = d)
  res <- count_warnings(pmed(ex, method = "plugin"))
  expect_equal(c(res$correlated, res$unchecked), c(0L, 1L))
  expect_match(res$value@diagnostics$parallel$reason, "every level of the treatment")
})

test_that("many columns that share a factor's name keep the check", {
  d <- residual_check_data()
  set.seed(6)
  d$site <- factor(sample(1:6, nrow(d), TRUE))
  dummies <- stats::model.matrix(~site, d)[, -1]
  scores <- matrix(stats::rnorm(5 * nrow(d)), ncol = 5, dimnames = list(NULL, paste0("visit", 1:5)))
  d <- cbind(d, dummies, scores, visit = factor(sample(1:5, nrow(d), TRUE)))
  d$M1 <- d$M1 + 0.4 * d$visit1 + 0.5 * (d$site == "3")
  for (cv in list("site", colnames(dummies), colnames(scores))) {
    case <- residual_check_extract(d, cv)
    res <- count_warnings(pmed(case$ex, method = "plugin"))
    expect_equal(c(res$correlated, res$unchecked), c(1L, 0L), info = cv[1L])
    expect_equal(res$value@diagnostics$parallel$max_abs_residual_correlation, -case$r, tolerance = 1e-10, info = cv[1L])
  }
})
