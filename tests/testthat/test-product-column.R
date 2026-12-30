# A hand-built X*M column entered as a covariate (#219): probmed would hold it fixed
# while M varies, so every path stops instead of returning a wrong P_med.

# Data of the issue; `extra` columns are the product under different forms.
pc_data <- function(n = 400L, seed = 11L) {
  set.seed(seed)
  d <- data.frame(X = stats::rbinom(n, 1, 0.5), C = stats::rnorm(n))
  d$M <- 0.5 * d$X + 0.3 * d$C + stats::rnorm(n)
  d$Y <- 0.2 * d$X + 0.4 * d$M + 0.3 * d$X * d$M + 0.2 * d$C + stats::rnorm(n)
  d$M2 <- 0.4 * d$X + stats::rnorm(n)
  d$YB <- stats::rbinom(n, 1, stats::plogis(0.5 * d$M + 0.2 * d$X))
  d$XM <- d$X * d$M
  d$XM2 <- d$X * d$M2
  d$AFF <- 2 * d$XM + 3
  d$CEN <- (d$X - mean(d$X)) * (d$M - mean(d$M))
  d$XC <- d$X * d$C
  d
}

pc_single <- function(d, covs, resp = "Y") {
  fy <- stats::reformulate(c("X", "M", covs), resp)
  environment(fy) <- environment()
  my <- if (resp == "Y") stats::lm(fy, d) else stats::glm(fy, stats::binomial(), d)
  medfit::extract_mediation(stats::lm(M ~ X + C, d), model_y = my, treatment = "X",
                            mediator = "M", data = d)
}

pc_parallel <- function(d, covs) {
  fy <- stats::reformulate(c("X", "M", "M2", covs), "Y")
  environment(fy) <- environment()
  medfit::extract_mediation(stats::lm(M ~ X + C, d), model_y = stats::lm(fy, d), treatment = "X",
                            mediator = c("M", "M2"), mediator_models = list(stats::lm(M2 ~ X, d)),
                            structure = "parallel", data = d)
}

pc_formula <- function(d, covs, method = "plugin", ...) {
  pmed(stats::reformulate(c("X", "M", covs), "Y"), formula_m = M ~ X + C, data = d,
       treatment = "X", mediator = "M", method = method, ...)
}

pc_text <- function(expr) {
  suppressWarnings(tryCatch({ force(expr); "no error" }, error = conditionMessage))
}

pc_methods <- c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco", "model_bootstrap")

# ---- the detector ------------------------------------------------------------

test_that("the detector flags the product, a rescaled product and a centered product", {
  d <- pc_data()
  for (col in c("XM", "AFF", "CEN")) {
    expect_identical(.product_column(pc_single(d, c("C", col))),
                     list(mediator = "M", column = col), info = col)
  }
  d$G <- factor(sample(c("a", "b", "c"), nrow(d), TRUE))
  expect_identical(.product_column(pc_single(d, c("G", "CEN")))$column, "CEN")
  d$S7 <- signif(d$XM, 7)
  expect_identical(.product_column(pc_single(d, "S7"))$column, "S7")
})

test_that("the detector ignores columns that are not the product", {
  d <- pc_data()
  set.seed(5)
  d$R3 <- round(d$XM, 3)
  d$NOISY <- d$XM + stats::rnorm(nrow(d), 0, 0.1)
  d$NEAR <- d$X + d$M + 1e-3 * stats::rnorm(nrow(d))
  d$MC <- d$M * d$C
  d$XMC <- d$X * (d$M - d$C)
  for (col in list("C", c("C", "XC"), "R3", "NOISY", "NEAR", c("C", "MC"), c("C", "XMC"))) {
    expect_null(.product_column(pc_single(d, col)), info = paste(col, collapse = "+"))
  }
  expect_null(.product_column(pc_single(d, NULL)))
})

test_that("a large mediator offset does not hide the product", {
  d <- pc_data()
  for (off in c(1e6, 1e7)) {
    ex <- pc_single(d, c("C", "XM"))
    ex@data$M <- d$M + off
    ex@data$XM <- d$X * ex@data$M
    expect_identical(.product_column(ex)$column, "XM", info = off)
    ex@data$XM <- d$XC
    expect_null(.product_column(ex), info = off)
  }
})

test_that("row order, column order and the coding of the treatment do not matter", {
  d <- pc_data()
  set.seed(8)
  expect_identical(.product_column(pc_single(d[sample(nrow(d)), ], c("XM", "C")))$column, "XM")
  for (x in list(2 * d$X - 1, stats::rnorm(nrow(d)))) {
    e <- d
    e$X <- x
    e$XM <- x * d$M
    e$XC <- x * d$C
    expect_identical(.product_column(pc_single(e, c("C", "XM")))$column, "XM")
    expect_null(.product_column(pc_single(e, c("C", "XC"))))
  }
})

test_that("the detector passes over what it cannot check, without an error", {
  d <- pc_data()
  ex <- pc_single(d, c("C", "XM"))
  no_data <- ex
  no_data@data <- NULL
  expect_null(.product_column(no_data))
  for (gone in c("X", "M")) {
    miss <- ex
    miss@data[[gone]] <- NULL
    expect_null(.product_column(miss), info = gone)
  }
  # A covariate that cannot be rebuilt is passed over; the others are still checked.
  expect_null(.product_column(pc_single(d, "stats::poly(C, 2)")))
  expect_identical(.product_column(pc_single(d, c("poly(C, 2)", "XM")))$column, "XM")
  # A mediator that is constant in one arm: the product is a function of X and M.
  arm <- d
  arm$M[arm$X == 0] <- 1
  arm$XM <- arm$X * arm$M
  ex@data <- arm
  expect_null(.product_column(ex))
  # A constant column, and too few rows.
  flat <- ex
  flat@data <- d
  flat@data$XM <- 1
  expect_null(.product_column(flat))
  # Four rows leave one residual dimension, where every covariate matches the product.
  few <- ex
  four <- c(which(d$X == 0)[1:2], which(d$X == 1)[1:2])
  S7::props(few) <- list(data = d[four, ], n_obs = 4L)
  expect_null(.product_column(few))
  # A constant mediator: the product is exactly zero.
  one <- pc_single(d, "C")
  one@data$M <- 1
  expect_null(.product_column(one))
  # A saved design that no longer fits its data is left to the refit check, even when the
  # changed column would be the product.
  res <- pc_formula(d, "C")
  stale <- res@source_extract
  stale@data$C <- d$XM
  expect_null(.product_column(stale))
  expect_match(pc_text(pmed(stale, method = "plugin")), "data have changed", fixed = TRUE)
})

test_that("the formula interface reads every column from its saved design", {
  # `trt1` is ambiguous when it is rebuilt from the data, beside the factor `trt`.
  d <- pc_data()
  d$trt1 <- d$X
  d$trt <- factor(d$X)
  fit <- function(fy, ...) {
    pmed(fy, formula_m = M ~ trt1 + C, data = d, treatment = "trt1", mediator = "M", ...)
  }
  for (m in pc_methods) {
    expect_match(pc_text(fit(Y ~ trt1 + M + XM + C, method = m, n_boot = 10, seed = 1)),
                 "`XM` equals the product of `trt1` and `M`", fixed = TRUE, info = m)
  }
  # A function that only the formula's environment knows. (`local_f(XM)` stops earlier; see #247.)
  local_f <- function(v) 2 * d$XM + 0 * v
  expect_match(pc_text(fit(Y ~ trt1 + M + local_f(C), method = "plugin")),
               "`local_f(C)` equals", fixed = TRUE)
})

test_that("a formula without an intercept stops, or gives the right estimate when medfit keeps the treatment", {
  # Before 0.24.2 medfit drops the first column, here the treatment, from the saved outcome design.
  d <- pc_data()
  fit_m <- stats::lm(M ~ X + C, d)
  fit_y <- stats::lm(Y ~ 0 + X + M + C, d)
  saved <- medfit::extract_mediation(fit_m, model_y = fit_y, treatment = "X", mediator = "M", data = d)
  complete <- "X" %in% saved@outcome_predictors
  run <- function(fy, method = "plugin") {
    pmed(fy, formula_m = M ~ X + C, data = d, treatment = "X", mediator = "M", method = method,
         n_boot = 20, seed = 1)
  }
  plain <- Y ~ 0 + X + M + C
  hidden_product <- Y ~ X + M + C + XM - 1
  if (complete) {
    b <- stats::coef(fit_y)[["M"]]
    want <- stats::pnorm(stats::coef(fit_m)[["X"]] * b /
                           sqrt(2 * (b^2 * stats::sigma(fit_m)^2 + stats::sigma(fit_y)^2)))
    # The estimate is simulated; a 1% error in a path would exceed this tolerance.
    expect_equal(suppressWarnings(run(plain, "model_bootstrap"))@estimate, want, tolerance = 5e-4)
    # MBCO profiles an intercept, so it refuses the model.
    expect_match(pc_text(run(plain, "mbco")), "which the extract has no coefficient for", fixed = TRUE)
    expect_match(pc_text(run(hidden_product)), "`XM` equals the product of `X` and `M`", fixed = TRUE)
  } else {
    for (fy in list(plain, hidden_product)) {
      expect_match(pc_text(run(fy)), "refitted coefficients differ", fixed = TRUE, info = deparse(fy))
    }
  }
})

test_that("an ambiguous treatment or mediator name does not switch the check off in an extract", {
  # `trt1` and `med1` could also be the dummies of the factors `trt` and `med`.
  d <- pc_data()
  d$trt1 <- d$X
  d$trt <- factor(d$X)
  d$med1 <- d$M
  d$med <- factor(d$X)
  get <- function(fm, fy, trt, med) {
    medfit::extract_mediation(stats::lm(fm, d), model_y = stats::lm(fy, d), treatment = trt,
                              mediator = med, data = d)
  }
  expect_identical(.product_column(get(M ~ trt1 + C, Y ~ trt1 + M + C + XM, "trt1", "M"))$column, "XM")
  expect_null(.product_column(get(M ~ trt1 + C, Y ~ trt1 + M + C + XC, "trt1", "M")))
  expect_identical(.product_column(get(med1 ~ X + C, Y ~ X + med1 + C + XM, "X", "med1"))$column, "XM")
  # An ambiguous covariate may be the dummy, so it is passed over.
  d$G1 <- d$XM
  d$G <- factor(d$X)
  expect_null(.product_column(get(M ~ X + C, Y ~ X + M + C + G1, "X", "M")))
  # Only a numeric column can stand in for a mediator.
  text <- pc_single(d, c("C", "XM"))
  text@data$M <- as.character(text@data$M)
  expect_null(.product_column(text))
})

test_that("the advice does not repeat the outcome and quotes unusual names", {
  # The extract stores `YP` for `log(YP)`, so a formula with `YP` would name another model.
  d <- pc_data()
  d$YP <- exp(d$Y / 3)
  d$`my m` <- d$M
  ex <- medfit::extract_mediation(stats::lm(M ~ X + C, d),
                                  model_y = stats::lm(log(YP) ~ X + M + XM + C, d),
                                  treatment = "X", mediator = "M", data = d)
  msg <- pc_text(pmed(ex, method = "plugin"))
  expect_match(msg, "equals the product", fixed = TRUE)
  expect_no_match(msg, "YP", fixed = TRUE)
  expect_match(.product_column_advice("X", "my m", "XM"), "X * `my m`", fixed = TRUE)
})

test_that("the scale of the variables does not matter", {
  d <- pc_data()
  ex <- pc_single(d, c("C", "XM"))
  for (k in c(1e-9, 1e9)) {
    ex@data$X <- d$X / k
    ex@data$M <- d$M * k
    ex@data$XM <- ex@data$X * ex@data$M
    expect_identical(.product_column(ex)$column, "XM", info = k)
    ex@data$XM <- d$XC
    expect_null(.product_column(ex), info = k)
  }
  # Squares and products beyond the double range give neither an error nor a miss.
  for (k in c(1e160, 1e-170)) {
    ex@data$X <- d$X * k
    ex@data$M <- d$M * k
    ex@data$XM <- d$XM
    expect_identical(.product_column(ex)$column, "XM", info = k)
    ex@data$XM <- d$XC * k
    expect_null(.product_column(ex), info = k)
  }
  # A mediator that is nearly the treatment still counts as its own column.
  set.seed(2)
  ex@data$X <- stats::rnorm(nrow(d))
  ex@data$M <- ex@data$X + 1e-9 * stats::rnorm(nrow(d))
  ex@data$XM <- ex@data$X * ex@data$M + 1e5 * ex@data$M
  expect_identical(.product_column(ex)$column, "XM")
})

test_that("rows with missing values are left out of the comparison", {
  d <- pc_data()
  ex <- pc_single(d, c("C", "XM"))
  ex@data$C[1:5] <- NA
  ex@data$M[6:9] <- NA
  ex@data$XM[3] <- NA
  expect_identical(.product_column(ex)$column, "XM")
  ex@data$XM <- ex@data$XC
  expect_null(.product_column(ex))
})

test_that("missing values in one covariate do not affect the test of another", {
  # Two covariates that are never observed together do not hide the product.
  d <- pc_data()
  d$C2 <- rev(d$C)
  ex <- pc_single(d, c("C", "C2", "XM"))
  ex@data$C[1:200] <- NA
  ex@data$C2[201:400] <- NA
  expect_identical(.product_column(ex)$column, "XM")
  # A covariate that matches the product only where another one is observed is not the product.
  ex@data$C2 <- d$C2
  ex@data$C[11:400] <- NA
  ex@data$XM[11:400] <- d$C2[11:400]
  expect_null(.product_column(ex))
})

test_that("a covariate that singles out a row of a two-row treatment group is a match", {
  d <- pc_data()
  d$X <- as.numeric(seq_len(nrow(d)) <= 2)
  d$rare <- as.numeric(seq_len(nrow(d)) == 1)
  msg <- pc_text(pmed(pc_single(d, c("C", "rare")), method = "plugin"))
  expect_match(msg, "`rare` equals the product", fixed = TRUE)
  expect_match(msg, "when the sample or a treatment group is very small", fixed = TRUE)
})

test_that("few additive models with small discrete data are flagged", {
  # Here a covariate happens to equal the product. Rates in the spec: 2.7% and 0.
  rate <- function(n, k, reps) {
    set.seed(1)
    d <- pc_data(n = 40L)
    ex <- pc_single(d, NULL)
    ex@outcome_predictors <- c("X", "M", paste0("V", seq_len(k)))
    mean(vapply(seq_len(reps), function(i) {
      e <- data.frame(X = rep(0:1, each = n / 2), M = stats::rbinom(n, 1, 0.5),
                      matrix(stats::rbinom(n * k, 1, 0.5), n, k))
      names(e) <- c("X", "M", paste0("V", seq_len(k)))
      S7::props(ex) <- list(data = e, n_obs = as.integer(n))
      !is.null(.product_column(ex))
    }, logical(1)))
  }
  small <- rate(10L, 3L, 1000L)
  expect_gt(small, 0.01)
  expect_lt(small, 0.05)
  expect_identical(rate(20L, 15L, 300L), 0)
})

test_that("the detector checks every mediator of a parallel model", {
  d <- pc_data()
  expect_identical(.product_column(pc_parallel(d, c("C", "XM"))), list(mediator = "M", column = "XM"))
  expect_identical(.product_column(pc_parallel(d, c("C", "XM2"))), list(mediator = "M2", column = "XM2"))
  expect_null(.product_column(pc_parallel(d, c("C", "XC"))))
})

# ---- the stops ---------------------------------------------------------------

test_that("a product column stops single-mediator calls under every method", {
  d <- pc_data()
  for (col in c("XM", "AFF", "CEN")) {
    ex <- pc_single(d, c("C", col))
    for (m in pc_methods) {
      msg <- pc_text(pmed(ex, method = m, n_boot = 10, seed = 1))
      expect_match(msg, paste0("`", col, "` equals the product of `X` and `M`"), fixed = TRUE,
                   info = paste(col, m))
      expect_match(msg, "put `X * M` in the outcome formula of the formula interface", fixed = TRUE, info = paste(col, m))
      expect_match(pc_text(pc_formula(d, c("C", col), method = m, n_boot = 10, seed = 1)),
                   paste0("`", col, "` equals the product"), fixed = TRUE, info = paste("formula", col, m))
    }
  }
})

test_that("a product column stops a binary-outcome model, with its own advice", {
  ex <- pc_single(pc_data(), c("C", "XM"), "YB")
  for (m in setdiff(pc_methods, "mbco")) {
    msg <- pc_text(pmed(ex, method = m, n_boot = 10, seed = 1))
    expect_match(msg, "`XM` equals the product of `X` and `M`", fixed = TRUE, info = m)
    expect_match(msg, "interaction is not supported for this model", info = m)
    expect_no_match(msg, "X * M", fixed = TRUE, info = m)
  }
})

test_that("the advice does not name a model that pmed() refuses", {
  # The formula interface refuses X:M when the mediator or the outcome has two values.
  d <- pc_data()
  d$MB <- as.numeric(d$M > 0.2)
  d$XMB <- d$X * d$MB
  advice <- function(fm, my, med) {
    ex <- medfit::extract_mediation(fm, model_y = my, treatment = "X", mediator = med, data = d)
    pc_text(pmed(ex, method = "plugin", seed = 1))
  }
  my <- stats::glm(Y ~ X + MB + XMB, stats::gaussian(), d)
  for (msg in list(advice(stats::glm(MB ~ X, stats::binomial(), d), my, "MB"),
                   advice(stats::lm(MB ~ X, d), stats::lm(Y ~ X + MB + XMB, d), "MB"),
                   advice(stats::lm(M ~ X, d), stats::lm(YB ~ X + M + XM, d), "M"))) {
    expect_match(msg, "equals the product", fixed = TRUE)
    expect_match(msg, "interaction is not supported for this model")
    expect_no_match(msg, "X * M", fixed = TRUE)
  }
})

test_that("a product with either mediator stops a parallel model", {
  d <- pc_data()
  for (i in 1:2) {
    ex <- pc_parallel(d, c("C", c("XM", "XM2")[i]))
    for (m in pc_methods[1:4]) {
      msg <- pc_text(pmed(ex, method = m, n_boot = 10, seed = 1))
      expect_match(msg, paste0("equals the product of `X` and `", c("M", "M2")[i], "`"),
                   fixed = TRUE, info = m)
      expect_match(msg, "interaction is not supported for this model", info = m)
    }
  }
})

test_that("a product column stops pmed_probability_sensitivity()", {
  msg <- pc_text(pmed_probability_sensitivity(pc_single(pc_data(), c("C", "XM"))))
  expect_match(msg, "`XM` equals the product of `X` and `M`", fixed = TRUE)
  expect_match(msg, "Treatment-by-mediator interactions are not supported in V1", fixed = TRUE)
})

test_that("the product message comes before the refit check, and lavaan gets no generic warning", {
  d <- pc_data()
  ex <- pc_single(d, c("C", "XM"))
  ex@estimates["y_XM"] <- ex@estimates["y_XM"] + 1
  expect_match(pc_text(pmed(ex, method = "plugin")), "equals the product", fixed = TRUE)
  par <- pc_parallel(d, c("C", "XM"))
  par@estimates["b2"] <- par@estimates["b2"] + 1
  for (m in c("plugin", "mbco")) {
    expect_match(pc_text(pmed(par, method = m)), "equals the product", fixed = TRUE, info = m)
  }
  skip_if_not_installed("lavaan")
  fit <- lavaan::sem("M ~ X + C\nY ~ X + M + XM + C", data = d)
  ex <- medfit::extract_mediation(fit, treatment = "X", mediator = "M")
  expect_no_warning(expect_error(pmed(ex, method = "plugin"), "`XM` equals the product", fixed = TRUE))
})

test_that("a parallel lavaan FIML extract with missing rows runs, and stops with a product column", {
  skip_if_not_installed("lavaan")
  d <- pc_data()
  d$C[1:5] <- NA
  d$M2[6:9] <- NA
  fiml <- function(col) {
    mod <- paste0("M ~ X + C\nM2 ~ X\nY ~ X + M + M2 + C", col, "\nM ~~ M2")
    fit <- suppressWarnings(lavaan::sem(mod, data = d, missing = "fiml", fixed.x = FALSE))
    medfit::extract_mediation(fit, treatment = "X", mediator = c("M", "M2"), structure = "parallel")
  }
  ex <- fiml("")
  expect_true(anyNA(ex@data))
  run <- function() suppressWarnings(pmed(ex, method = "plugin", seed = 1))@estimate
  est <- run()
  local({
    local_mocked_bindings(.product_column = function(extract) NULL)
    expect_identical(est, run())
  })
  expect_match(pc_text(pmed(fiml(" + XM2"), method = "plugin")), "`XM2` equals the product", fixed = TRUE)
})

test_that("models without a product column keep their estimate", {
  d <- pc_data()
  run <- function() {
    c(pmed(pc_single(d, c("C", "XC")), method = "plugin", seed = 1)@estimate,
      pc_formula(d, c("C", "XC"), seed = 1)@estimate,
      pmed(pc_single(d, "C", "YB"), method = "plugin", seed = 1)@estimate,
      pmed(pc_parallel(d, "C"), method = "plugin", seed = 1)@estimate)
  }
  est <- run()
  local_mocked_bindings(.product_column = function(extract) NULL)
  expect_identical(est, run())
})

test_that("`X * M` still runs through the formula interface and `X * C` still stops", {
  d <- pc_data()
  res <- pc_formula(d, c("X:M", "C"), seed = 1)
  fm <- stats::lm(M ~ X + C, d)
  fy <- stats::lm(Y ~ X * M + C, d)
  b <- stats::coef(fy)[["M"]] + stats::coef(fy)[["X:M"]]
  truth <- stats::pnorm(stats::coef(fm)[["X"]] * b /
                          sqrt(2 * (b^2 * stats::sigma(fm)^2 + stats::sigma(fy)^2)))
  expect_equal(truth, 0.5917, tolerance = 1e-4)
  expect_lt(abs(res@estimate - truth), 4 * 0.005)
  expect_match(pc_text(pc_formula(d, "X:C")), "X:C", fixed = TRUE)
})

test_that("the product check leaves the random-number stream alone", {
  d <- pc_data()
  ex <- pc_single(d, c("I(C + 0 * stats::rnorm(length(C)))", "XM"))
  par <- pc_parallel(d, c("I(C + 0 * stats::rnorm(length(C)))", "XM"))
  set.seed(4)
  before <- .Random.seed
  expect_match(pc_text(pmed(ex, method = "plugin")), "equals the product", fixed = TRUE)
  expect_match(pc_text(pmed_probability_sensitivity(ex)), "equals the product", fixed = TRUE)
  expect_match(pc_text(pmed(par, method = "plugin")), "equals the product", fixed = TRUE)
  expect_identical(.Random.seed, before)
})

# ---- lavaan X:M ----------------------------------------------------------------

test_that("a lavaan X:M extract says that it is not supported and what to use", {
  skip_if_not_installed("lavaan")
  fit <- lavaan::sem("M ~ X + C\nY ~ X + M + X:M + C", data = pc_data(), meanstructure = TRUE)
  ex <- medfit::extract_mediation(fit, treatment = "X", mediator = "M")
  msg <- pc_text(pmed(ex, method = "plugin"))
  expect_match(msg, "lavaan extracts with a treatment-by-mediator interaction are not supported")
  expect_match(msg, "for a continuous mediator and outcome, use the formula interface", fixed = TRUE)
  expect_match(msg, "pmed(Y ~ X * M + ..., formula_m = ...)", fixed = TRUE)
  # Another source whose coefficients cannot be read keeps the general message.
  other <- xm_extract()
  names(other@estimates)[names(other@estimates) == "m_X"] <- "zz"
  expect_match(pc_text(pmed(other, method = "plugin")), "could not read the model coefficients")
})

# ---- a product spread over several covariates (0.11.1) -----------------------

pc_spread <- function(n = 400L) {
  d <- pc_data(n)
  d$C2 <- as.numeric(seq_len(n) %% 3L == 0L)
  d$H <- d$XM + d$C
  d$H2 <- 2 * d$XM - 0.5 * d$C + 3 * d$C2 + 7
  d$LO <- d$XM * (d$C2 == 0)
  d$HI <- d$XM * (d$C2 == 1)
  d$XMC <- d$X * (d$M - d$C)
  d$HM2 <- d$XM2 + d$C
  d
}

test_that("covariates that contain the product only together are found and named", {
  d <- pc_spread()
  d$G <- stats::rnorm(nrow(d))
  cases <- list(c("H", "C"), c("C", "C2", "H2"), c("LO", "HI"), c("XC", "XMC"))
  for (covs in cases) {
    found <- .product_column(pc_single(d, c("G", covs)))
    expect_identical(found$mediator, "M", info = paste(covs, collapse = "+"))
    expect_setequal(found$column, covs)
  }
  found <- .product_column(pc_parallel(d, c("C", "HM2")))
  expect_identical(found$mediator, "M2")
  expect_setequal(found$column, c("C", "HM2"))
  # A name that is also an argument of cbind().
  d$deparse.level <- d$H
  expect_setequal(.product_column(pc_single(d, c("C", "deparse.level")))$column, c("C", "deparse.level"))
  # A large offset has cost digits of the column.
  for (off in c(1e8, 1e10)) {
    d$BIG <- d$H + off
    expect_setequal(.product_column(pc_single(d, c("C", "BIG")))$column, c("C", "BIG"))
    d$BIG <- d$XC + off
    expect_null(.product_column(pc_single(d, c("C", "BIG"))))
  }
  # A mediator far from 0: the product is nearly a multiple of the treatment.
  far <- pc_data()
  far$M <- far$M + 1e8
  far$H <- far$X * far$M + far$C
  expect_setequal(.product_column(pc_single(far, c("C", "H")))$column, c("C", "H"))
  # The scale of the columns does not matter.
  d$C <- 1e6 * d$C + 1e8
  d$H <- 1e-4 * (d$XM + d$C)
  expect_setequal(.product_column(pc_single(d, c("H", "C")))$column, c("H", "C"))
})

test_that("covariates that do not contain the product are accepted", {
  d <- pc_spread()
  set.seed(9)
  z <- stats::rnorm(nrow(d), 0, 0.02)
  d$NEAR <- d$XM + d$C + z
  expect_gt(stats::cor(d$NEAR - d$C, d$XM), 0.999)
  d$MC <- d$M * d$C
  for (covs in list(c("C", "NEAR"), c("C", "C2"), c("C", "XC", "MC"), "H", c("C2", "H"))) {
    expect_null(.product_column(pc_single(d, covs)), info = paste(covs, collapse = "+"))
  }
})

test_that("an offset does not turn a near match into a product", {
  d <- pc_spread()
  set.seed(33)
  for (case in list(c(1e10, 1e-5), c(1e12, 5e-4), c(0, 1e-5))) {
    d$BIG <- d$XM + d$C + stats::rnorm(nrow(d), 0, case[2]) + case[1]
    expect_null(.product_together(as.matrix(d[c("C", "BIG")]), as.matrix(d[c("X", "M")])), info = case[1])
  }
})

test_that("a few distinct rows are not enough to find a spread product", {
  d <- pc_spread()
  few <- c(which(d$X == 0)[1:7], which(d$X == 1)[1:7])
  # 14 rows and 5 coefficients leave 9 spare rows; 15 rows leave 10.
  expect_null(.product_column(pc_single(d[few, ], c("H", "C"))))
  few <- c(few, which(d$X == 1)[8])
  expect_setequal(.product_column(pc_single(d[few, ], c("H", "C")))$column, c("H", "C"))
  # Repeated rows add nothing.
  expect_null(.product_column(pc_single(d[rep(few[1:14], 10), ], c("H", "C"))))
})

test_that("random additive models with discrete columns are not stopped by the joint check", {
  set.seed(31)
  stopped <- 0L
  checked <- 0L
  for (i in 1:300) {
    n <- sample(c(12L, 20L, 40L), 1L)
    d <- data.frame(X = stats::rbinom(n, 1, 0.5), A = stats::rbinom(n, 1, 0.4), B = stats::rbinom(n, 1, 0.5),
                    F = sample(3, n, TRUE))
    d$F2 <- as.numeric(d$F == 2)
    d$F3 <- as.numeric(d$F == 3)
    d$M <- if (i %% 2L) stats::rbinom(n, 1, 0.5) else pmin(5, pmax(1, round(3 + d$X + stats::rnorm(n))))
    covs <- as.matrix(d[c("A", "B", "F2", "F3")])
    main <- as.matrix(d[c("X", "M")])
    if (qr(cbind(1, main, covs))$rank < 7L) next
    checked <- checked + 1L
    stopped <- stopped + !is.null(.product_together(covs, main))
  }
  expect_gt(checked, 150L)
  expect_identical(stopped, 0L)
})

test_that("a spread product stops every method and interface, and the message says what to write", {
  d <- pc_spread()
  for (method in pc_methods) {
    text <- pc_text(pmed(pc_single(d, c("C", "H")), method = method, n_boot = 20, seed = 1))
    expect_match(text, "the covariates `C` and `H` together contain the product of `X` and `M`", fixed = TRUE, info = method)
    expect_match(pc_text(pc_formula(d, c("C", "H"), method, n_boot = 20, seed = 1)), "together contain the product",
                 fixed = TRUE, info = method)
  }
  expect_match(text, "leave it out and put `X * M` in the outcome formula of the formula interface.", fixed = TRUE)
  expect_match(pc_text(pc_formula(d, c("C", "C2", "H2"))), "the covariates `C`, `C2` and `H2` together", fixed = TRUE)
  expect_match(pc_text(pmed(pc_parallel(d, c("C", "HM2")), method = "plugin")),
               "`C` and `HM2` together contain the product of `X` and `M2`.*not supported for this model")
  expect_match(pc_text(pmed(pc_single(d, c("C", "H"), "YB"), method = "plugin")), "together contain the product", fixed = TRUE)
  expect_match(pc_text(pmed_probability_sensitivity(pc_single(d, c("C", "H")))), "together contain the product", fixed = TRUE)
  skip_if_not_installed("lavaan")
  ex <- suppressWarnings(medfit::extract_mediation(
    lavaan::sem("M ~ X + C\nY ~ X + M + C + H", d, meanstructure = TRUE), treatment = "X", mediator = "M"
  ))
  expect_match(pc_text(pmed(ex, method = "plugin")), "together contain the product", fixed = TRUE)
})
