# A model-matrix column label such as `Gyes` holds text from the data (a factor level). pmed()
# rebuilds columns from labels, so a level that reads as R code must never be run.

label_text_run <- function(level, rhs, method, parallel, drop_data = FALSE, column = "G") {
  set.seed(11)
  n <- 120
  d <- data.frame(X = rnorm(n), C = rnorm(n))
  d$M <- 0.5 * d$X + rnorm(n)
  d$M2 <- 0.4 * d$X + rnorm(n)
  d$Y <- 0.3 * d$M + 0.2 * d$M2 + rnorm(n)
  d[[column]] <- factor(rep(c("a", level), length.out = n), levels = c("a", level))
  fm <- stats::lm(stats::as.formula(paste("M ~ X +", rhs)), d)
  args <- list(fm, treatment = "X", mediator = "M")
  if (parallel) {
    args$mediator <- c("M", "M2")
    args$mediator_models <- list(stats::lm(M2 ~ X, d))
    args$structure <- "parallel"
    args$model_y <- stats::lm(stats::as.formula(paste("Y ~ X + M + M2 +", rhs)), d)
  } else {
    args$model_y <- stats::lm(stats::as.formula(paste("Y ~ X + M +", rhs)), d)
  }
  if (!drop_data) args$data <- d
  extract <- do.call(medfit::extract_mediation, args)
  options(probmed_label_text = 0L)
  try(suppressWarnings(pmed(extract, method = method, n_boot = 20, seed = 1)), silent = TRUE)
  getOption("probmed_label_text")
}

test_that("a factor level that reads as R code is never run", {
  withr::local_options(probmed_label_text = 0L)
  code <- "options(probmed_label_text = 1)"
  levels <- c(paste0("-", code), paste0("-", code, "x"), paste0(":", code), paste0(" + ", code),
              paste0("(", code, ")"))
  for (parallel in c(TRUE, FALSE)) {
    for (method in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco")) {
      for (level in levels) {
        for (rhs in c("G", "G * C", "G:C", "C:G", "factor(G)", "factor(G):C", "factor(tolower(G)):C")) {
          expect_identical(label_text_run(level, rhs, method, parallel), 0L,
                           info = paste(parallel, method, level, rhs))
        }
      }
      # A column that shares its name with a function turns the level into that function's argument.
      expect_identical(label_text_run(paste0("(", code, ")"), "c:C", method, parallel, column = "c"),
                       0L, info = paste(parallel, method, "column c"))
      expect_identical(label_text_run(levels[1], "G:C", method, parallel, drop_data = TRUE), 0L,
                       info = paste(parallel, method, "no data"))
    }
  }
})

test_that("a level is not run whatever characters it holds or the formula changes in it", {
  withr::local_options(probmed_label_text = 0L)
  code <- "options(probmed_label_text = 1)"
  cases <- list(
    c(paste0("[", code, "]"), "G"), c(paste0("[", code, "]"), "G:C"), c(paste0("[", code, "]"), "factor(G)"),
    c(paste0("[", code, "] "), "factor(trimws(G)):C"), c(paste0(":", code, " "), "factor(trimws(G))"),
    c(paste0(":", code, " "), "factor(trimws(G)):C"), c(paste0("a:", code), "G"), c(paste0("a:", code), "G:C"),
    c(paste0("a:", code, " "), "factor(trimws(G)):C"), c(paste0("$C[", code, "]"), "factor(G)"),
    c(paste0("\n", code), "G:C"), c(paste0("(:", code), "G:C"), c(paste0("`:", code), "factor(G):C")
  )
  for (parallel in c(TRUE, FALSE)) for (method in c("plugin", "nonparametric_bootstrap", "mbco")) {
    for (case in cases) {
      expect_identical(label_text_run(case[1], case[2], method, parallel), 0L,
                       info = paste(parallel, method, case[1], case[2]))
    }
    # A column name and a level can spell a function name together.
    expect_identical(label_text_run("tions(probmed_label_text = C)", "op", method, parallel, column = "op"),
                     0L, info = paste(parallel, method, "column op"))
  }
})

test_that("a level of a factor that the stored data lack is not run", {
  withr::local_options(probmed_label_text = 0L)
  set.seed(12)
  n <- 60
  d <- data.frame(X = rnorm(n), C = rnorm(n))
  d$M <- d$X + rnorm(n)
  d$Y <- d$M + rnorm(n)
  op <- rep(c("a", "tions(probmed_label_text = C)"), n / 2)
  extract <- medfit::extract_mediation(stats::lm(M ~ X + op, d), model_y = stats::lm(Y ~ X + M, d),
                                       treatment = "X", mediator = "M", data = d)
  expect_true("options(probmed_label_text = C)" %in% extract@mediator_predictors)
  for (method in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco")) {
    try(suppressWarnings(pmed(extract, method = method, n_boot = 20, seed = 1)), silent = TRUE)
    expect_identical(getOption("probmed_label_text"), 0L, info = method)
  }
})

test_that("only a plain call of a listed function is evaluated", {
  for (text in c("log(C)", "I(C^2)", "splines::ns(C, 3)", "scale(C)", "I(C - mean(C))", "factor(trimws(G))")) {
    expect_true(.is_plain_call(text), info = text)
  }
  for (text in c("C", "C > 0", "C - log(D)", "poly(C, 2)[, 1]", "log(C)(D)", "options(a = 1)", "C(G, contr.sum)",
                 "I(options(a = 1))", "utils::head(C)", "I(base::system)", "C <- log(C)", "Gw (kg)", "`log`")) {
    expect_false(.is_plain_call(text), info = text)
  }
})

test_that("labels are rebuilt as model.matrix() built them", {
  set.seed(13)
  n <- 24
  d <- data.frame(C = stats::rexp(n), D = stats::rnorm(n), L = rep(c(TRUE, FALSE, FALSE), n / 3))
  d$G <- rep(c("a", "w (kg)", "a:options(flag = 1)", "b-1"), n / 4)
  d$H <- factor(rep(c("u", "v:C"), each = n / 2))
  d$`my G` <- d$G
  X <- stats::model.matrix(~ G * C + G:H + H:log(C) + log(C):D + C:D + `my G` + I(C^2) + scale(D) + L:D, d)
  for (label in colnames(X)[-1L]) {
    expect_equal(.design_column(label, d), unname(X[, label]), info = label)
  }
  # Two readings: the level `a:C`, or the level `a` in an interaction with C.
  d$G[1:4] <- "a:C"
  expect_error(.design_column("Ga:C", d), "cannot tell whether")
  expect_error(.design_column("Ga:C:D", d), "cannot rebuild")
  for (label in c("factor(G)a", "Ga(1)", "poly(C, 2)[, 1]", "C <- 1", "factor(G):C")) {
    expect_error(.design_column(label, d), "cannot rebuild", info = label)
  }
})

test_that(".label_formula() accepts terms and stops for levels", {
  d <- data.frame(C = 1:3, D = 4:6, G = c("a", "w (kg)", "b"))
  expect_equal(deparse1(.label_formula(character(0), "Y", d)), "Y ~ 1")
  expect_equal(deparse1(.label_formula(c("C", "log(D)", "log(C):D"), "Y", d)), "Y ~ C + log(D) + log(C):D")
  for (label in c("Gw (kg)", "Ga:C", "factor(G)b", "C - D")) {
    expect_error(.label_formula(c("C", label), "Y", d), paste0("`", label, "` cannot be rebuilt"), fixed = TRUE)
  }
  # A column whose name reads as code is not a term.
  d$`options(a = 1)` <- 1
  expect_error(.label_formula("options(a = 1)", "Y", d), "cannot be rebuilt")
})

test_that("a text column that a label does not use has no effect", {
  d <- data.frame(C = c(1, 2, 4), l = c("og(D)", "x", "y"), note = c("(C)", "abs(C)", "("))
  expect_equal(.design_column("log(C)", d), log(d$C))
  expect_equal(.design_column("log(abs(C) + 1)", d), log(d$C + 1))
  expect_no_error(.label_formula(c("exp(C)", "I(C^2)"), "Y", d))
})

test_that("text with invalid bytes does not stop a model", {
  set.seed(2)
  n <- 60
  d <- data.frame(X = rnorm(n), C = rnorm(n), site = rep(c("Bonn", "M\xfcnchen"), n / 2))
  d$M <- d$X + rnorm(n)
  d$M2 <- d$X + rnorm(n)
  d$Y <- d$M + d$M2 + rnorm(n)
  run <- function(rhs, d, method, parallel) {
    fm <- stats::lm(stats::reformulate(c("X", rhs), "M"), d)
    extract <- if (parallel) {
      medfit::extract_mediation(fm, model_y = stats::lm(Y ~ X + M + M2, d), treatment = "X",
                                mediator = c("M", "M2"), structure = "parallel",
                                mediator_models = list(stats::lm(M2 ~ X, d)), data = d)
    } else {
      medfit::extract_mediation(fm, model_y = stats::lm(Y ~ X + M, d), treatment = "X", mediator = "M", data = d)
    }
    suppressWarnings(pmed(extract, method = method, n_boot = 20, seed = 1))@estimate
  }
  clean <- d
  clean$site <- iconv(d$site, "latin1", "UTF-8")
  for (parallel in c(TRUE, FALSE)) {
    for (method in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco")) {
      # An unused column.
      expect_equal(run("C", d, method, parallel), run("C", clean, method, parallel), info = method)
    }
    # A covariate.
    for (method in c("plugin", "parametric_bootstrap")) {
      expect_equal(run("site", d, method, parallel), run("site", clean, method, parallel), info = method)
    }
  }
  # The interaction is still found.
  expect_true("X" %in% .coef_label_vars("siteM\xfcnchen:X", d))
  expect_true("X" %in% .coef_label_vars("siteM\xfcnchen:X"))
})

test_that("the name of the outcome column is not run as code", {
  withr::local_options(probmed_label_text = 0L)
  set.seed(14)
  n <- 80
  d <- data.frame(X = rnorm(n))
  d$M <- d$X + rnorm(n)
  d$M2 <- 0.5 * d$X + rnorm(n)
  d$Y <- d$M + d$M2 + rnorm(n)
  run <- function(outcome, method) {
    d[[outcome]] <- d$Y
    fy <- stats::lm(stats::reformulate(c("X", "M", "M2"), as.name(outcome)), d)
    ex <- medfit::extract_mediation(stats::lm(M ~ X, d), model_y = fy, treatment = "X", mediator = c("M", "M2"),
                                    mediator_models = list(stats::lm(M2 ~ X, d)), structure = "parallel", data = d)
    pmed(ex, method = method, n_boot = 20, seed = 1)@estimate
  }
  for (method in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco")) {
    for (outcome in c("if (is.list(options(probmed_label_text = 1))) Y", "Weight (kg)", "log(Y)")) {
      expect_equal(run(outcome, method), run("Y", method), info = paste(method, outcome))
    }
    expect_identical(getOption("probmed_label_text"), 0L, info = method)
  }
})

test_that("a transformed outcome is still rebuilt, and other text is not", {
  d <- data.frame(C = 1:3, Y = 4:6)
  expect_equal(deparse1(.label_formula("C", "log(Y)", d)), "log(Y) ~ C")
  expect_true(is.name(.label_formula("C", "options(a = 1)", d)[[2L]]))
})

test_that("a date is a numeric term", {
  d <- data.frame(C = c(1, 2, 4), t = as.Date("2020-01-01") + c(0, 5, 9))
  d$p <- as.POSIXct(d$t)
  d$s <- d$t - d$t[1]
  X <- stats::model.matrix(~ t:C + p:C + s:C, d)
  for (label in colnames(X)[-1L]) {
    expect_equal(.design_column(label, d), unname(X[, label]), info = label)
    expect_no_error(.label_formula(label, "Y", d))
  }
})

test_that("a level is not rebuilt as an indicator under other session contrasts", {
  d <- data.frame(C = c(1, 2, 4), g = factor(1:3))
  expect_equal(.design_column("C:g1", d), c(1, 0, 0))
  withr::local_options(contrasts = c("contr.sum", "contr.poly"))
  expect_error(.design_column("C:g1", d), "cannot rebuild")
})
