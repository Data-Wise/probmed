# Two gaps left after #209 and #210 (spec tasks/SPEC-refit-gaps-2026-12-21.md):
# A. a present but unusable saved design (`probmed_design`) must stop, not be
#    rebuilt silently from the data;
# B. pmed_probability_sensitivity() uses the #209 agreement check, and treats a
#    formula-interface fit as verified.

rg_data <- function(n = 300, seed = 21) {
  set.seed(seed)
  d <- data.frame(X = stats::rbinom(n, 1, 0.5), C = stats::runif(n, 1, 5),
                  F = factor(sample(c("a", "b", "c"), n, TRUE)))
  d$M <- 0.5 * d$X + 0.3 * log(d$C) + stats::rnorm(n)
  d$Y <- 0.4 * d$M + 0.2 * d$X + 0.2 * log(d$C) + stats::rnorm(n)
  d
}

# A formula fit with a locally defined log(): the saved design differs from a
# rebuild with base::log(), so a silent rebuild changes the result.
rg_formula_fit <- function(d, xm = FALSE, method = "plugin") {
  log <- function(x) x^2 / 10
  fy <- if (xm) Y ~ X + M + X:M + log(C) else Y ~ X + M + log(C)
  pmed(fy, formula_m = M ~ X + log(C), data = d, treatment = "X", mediator = "M",
       method = method, n_boot = 10, seed = 1)
}

rg_edit_design <- function(ex, fn) {
  a <- attr(ex, "probmed_design", exact = TRUE)
  attr(ex, "probmed_design") <- fn(a)
  ex
}

rg_refit_methods <- c("nonparametric_bootstrap", "mbco", "model_bootstrap")
rg_msg <- "saved design of this extract does not match"

test_that("A: a dropped saved matrix stops every design-rebuilding method", {
  ex <- rg_formula_fit(rg_data())@source_extract
  for (eq in c("m", "y")) {
    bad <- rg_edit_design(ex, function(a) { a[[eq]] <- NULL; a })
    for (m in rg_refit_methods) {
      expect_error(pmed(bad, method = m, n_boot = 10, seed = 1), rg_msg,
                   info = paste(eq, m))
    }
  }
})

test_that("A: a truncated saved matrix or a dropped column stops", {
  ex <- rg_formula_fit(rg_data())@source_extract
  short <- rg_edit_design(ex, function(a) { a$y <- a$y[-1, , drop = FALSE]; a })
  expect_error(pmed(short, method = "nonparametric_bootstrap", n_boot = 10, seed = 1), rg_msg)
  nocol <- rg_edit_design(ex, function(a) {
    a$m <- a$m[, colnames(a$m) != "log(C)", drop = FALSE]; a
  })
  expect_error(pmed(nocol, method = "nonparametric_bootstrap", n_boot = 10, seed = 1), rg_msg)
})

test_that("A: an X:M formula extract with a dropped saved matrix stops", {
  ex <- rg_formula_fit(rg_data(), xm = TRUE)@source_extract
  bad <- rg_edit_design(ex, function(a) { a$y <- NULL; a })
  for (m in rg_refit_methods) {
    expect_error(pmed(bad, method = m, n_boot = 10, seed = 1), rg_msg, info = m)
  }
})

test_that("A control: the untouched formula extract reproduces the formula result", {
  d <- rg_data()
  for (m in rg_refit_methods) {
    r <- rg_formula_fit(d, method = m)
    again <- pmed(r@source_extract, method = m, n_boot = 10, seed = 1)
    expect_identical(again@estimate, r@estimate, info = m)
    expect_identical(again@ci_lower, r@ci_lower, info = m)
  }
})

test_that("B: a formula fit with a locally defined function is eligible and verified", {
  r <- rg_formula_fit(rg_data())
  s <- pmed_probability_sensitivity(r)
  expect_true(s@diagnostics$unweighted_verified)
})

test_that("B: a weighted bare extract with a factor covariate is rejected", {
  d <- rg_data()
  w <- stats::runif(nrow(d), 0.5, 2)
  ex <- medfit::extract_mediation(
    stats::lm(M ~ X + F, d, weights = w), treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M + F, d), data = d)
  msg <- tryCatch(pmed_probability_sensitivity(ex), error = conditionMessage)
  expect_match(msg, "supports unweighted fits only")
  expect_match(msg, "refitted coefficients differ")
})

test_that("B control: the unweighted bare extract with a factor covariate is verified", {
  d <- rg_data()
  ex <- medfit::extract_mediation(
    stats::lm(M ~ X + F, d), treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M + F, d), data = d)
  expect_true(pmed_probability_sensitivity(ex)@diagnostics$unweighted_verified)
})

test_that("B: a design attribute copied onto a weighted extract does not verify it", {
  d <- rg_data()
  w <- stats::runif(nrow(d), 0.5, 2)
  good <- pmed(Y ~ X + M + C, formula_m = M ~ X + C, data = d, treatment = "X",
               mediator = "M", method = "plugin")@source_extract
  bad <- medfit::extract_mediation(
    stats::lm(M ~ X + C, d, weights = w), treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M + C, d), data = d)
  attr(bad, "probmed_design") <- attr(good, "probmed_design", exact = TRUE)
  expect_error(pmed_probability_sensitivity(bad), "supports unweighted fits only")
  for (m in c("plugin", "parametric_bootstrap", rg_refit_methods)) {
    expect_error(pmed(bad, method = m, n_boot = 10, seed = 1),
                 "refitted coefficients differ", info = m)
  }
})

test_that("A: a non-list design attribute stops with the saved-design message", {
  ex <- rg_formula_fit(rg_data())@source_extract
  attr(ex, "probmed_design") <- 1
  expect_error(pmed(ex, method = "nonparametric_bootstrap", n_boot = 10, seed = 1), rg_msg)
})

test_that("A: the formula method stops when a term drops rows from a fit", {
  d <- rg_data()
  # medfit warns about the different row sets first; the stop is probmed's.
  suppressWarnings(expect_error(
    pmed(Y ~ X + M + I(ifelse(C < 1.5, NA, C)), formula_m = M ~ X + C, data = d,
         treatment = "X", mediator = "M", method = "plugin"),
    "not both fitted to every row"))
  # The same term in both formulas drops the same rows from both fits.
  suppressWarnings(expect_error(
    pmed(Y ~ X + M + I(ifelse(C < 1.5, NA, C)), formula_m = M ~ X + I(ifelse(C < 1.5, NA, C)),
         data = d, treatment = "X", mediator = "M", method = "plugin"),
    "not both fitted to every row"))
})

test_that("A: changed data still stop with the changed-data message", {
  ex <- rg_formula_fit(rg_data())@source_extract
  changed <- ex@data[rev(seq_len(nrow(ex@data))), , drop = FALSE]
  rownames(changed) <- rownames(ex@data)
  ex@data <- changed
  expect_error(pmed(ex, method = "plugin"), "data have changed")
})

test_that("formula results record a verified refit", {
  r <- rg_formula_fit(rg_data(), method = "nonparametric_bootstrap")
  expect_true(isTRUE(r@diagnostics$refit_verified))
})

test_that("a binary formula fit near separation records the refit without a refit warning", {
  set.seed(1)
  n <- 300
  d <- data.frame(X = stats::rbinom(n, 1, 0.5), C = stats::rnorm(n))
  d$Mb <- stats::rbinom(n, 1, stats::plogis(-1 + d$X + 10 * d$C))
  # Premise: the binary refit warns about fitted probabilities of 0 or 1.
  expect_warning(stats::glm.fit(cbind(1, d$X, d$C), d$Mb, family = stats::binomial()),
                 "fitted probabilities")
  d$Y <- 0.5 * d$Mb + 0.2 * d$X + 0.3 * d$C + stats::rnorm(n)
  w <- character(0)
  r <- withCallingHandlers(
    pmed(Y ~ X + Mb + C, formula_m = Mb ~ X + C, family_m = stats::binomial(),
         data = d, treatment = "X", mediator = "Mb", method = "plugin"),
    warning = function(x) { w <<- c(w, conditionMessage(x)); invokeRestart("muffleWarning") })
  expect_false(any(grepl("could not check this extract", w)))
  expect_true(isTRUE(r@diagnostics$refit_verified))
})

# C. A logical covariate beside a column named like its coefficient (#223).

rg_pair_fit <- function(kind = c("numeric", "logical"), int = TRUE, xm = FALSE,
                        source = "L", decoy = TRUE, weights = NULL) {
  kind <- match.arg(kind)
  d <- rg_data()
  set.seed(31)
  d$L <- stats::runif(nrow(d)) < 0.5
  d$M <- d$M + 0.8 * d$L
  d$Y <- d$Y + 0.8 * d$L
  d$M2 <- 0.3 * d$X + stats::rnorm(nrow(d))
  other <- stats::rnorm(nrow(d))
  col <- if (kind == "numeric") other else other > 0
  # Without an intercept `L` has the coefficients LFALSE and LTRUE; medfit leaves the
  # first column of such a model out of the predictors, so put `C` there.
  if (decoy) d[[if (int) "LTRUE" else "LFALSE"]] <- col
  rhs <- function(x) stats::reformulate(c(if (!int) "C", x, source), intercept = int)
  f <- function(resp, x) {
    fo <- stats::update(rhs(x), stats::as.formula(paste(resp, "~ .")))
    environment(fo) <- environment()
    if (is.null(weights)) stats::lm(fo, d) else stats::lm(fo, d, weights = weights)
  }
  list(d = d, m = f("M", "X"), m2 = f("M2", "X"),
       y = f("Y", c("X", "M", if (xm) "X:M")), y2 = f("Y", c("X", "M", "M2")))
}

rg_pair_single <- function(p) {
  medfit::extract_mediation(p$m, model_y = p$y, treatment = "X", mediator = "M", data = p$d)
}

rg_pair_parallel <- function(p) {
  medfit::extract_mediation(p$m, model_y = p$y2, treatment = "X", mediator = c("M", "M2"),
                            mediator_models = list(p$m2), structure = "parallel", data = p$d)
}

rg_all_methods <- c("plugin", "parametric_bootstrap", rg_refit_methods)
rg_stop_text <- function(expr) tryCatch({ force(expr); "no error" }, error = conditionMessage)

test_that("C: the stop names a logical column and the column its coefficient resolves to", {
  for (kind in c("numeric", "logical")) {
    ex <- rg_pair_single(rg_pair_fit(kind))
    for (m in rg_all_methods) {
      msg <- rg_stop_text(pmed(ex, method = m, n_boot = 10, seed = 1))
      expect_match(msg, "does not reproduce it", info = paste(kind, m))
      expect_match(msg, "`LTRUE` may be the cause", info = paste(kind, m))
      expect_match(msg, "logical column `L`", info = paste(kind, m))
      expect_match(msg, "formula interface", info = paste(kind, m))
    }
  }
})

test_that("C: a fit without an intercept names `LFALSE`", {
  msg <- rg_stop_text(pmed(rg_pair_single(rg_pair_fit(int = FALSE)), method = "plugin"))
  expect_match(msg, "`LFALSE` may be the cause")
})

test_that("C: the X:M, parallel and sensitivity stops give the same hint", {
  expect_match(rg_stop_text(pmed(rg_pair_single(rg_pair_fit(xm = TRUE)), method = "plugin")),
               "weighted fits with a treatment-by-mediator.*`LTRUE` may be the cause")
  expect_match(rg_stop_text(pmed_probability_sensitivity(rg_pair_single(rg_pair_fit()))),
               "unweighted fits only.*`LTRUE` may be the cause.*formula interface")
  ex <- rg_pair_parallel(rg_pair_fit())
  for (m in c("plugin", "nonparametric_bootstrap", "mbco")) {
    msg <- rg_stop_text(pmed(ex, method = m, n_boot = 10, seed = 1))
    expect_match(msg, if (m == "plugin") "this parallel extract" else "so (MBCO|the nonparametric)", info = m)
    expect_match(msg, "`LTRUE` may be the cause", info = m)
    expect_no_match(msg, "formula interface", info = m)
  }
})

test_that("C: without such a pair the stops give no hint", {
  w <- rep(c(0.2, 3), 150)
  ex <- rg_pair_single(rg_pair_fit(decoy = FALSE, weights = w))
  msg <- rg_stop_text(pmed(ex, method = "plugin"))
  expect_match(msg, "\\(GitHub #209\\)\\.$")
  expect_no_match(rg_stop_text(pmed_probability_sensitivity(ex)), "may be the cause")
  # A numeric `LTRUE` beside a numeric, not logical, `L`.
  p <- rg_pair_fit(source = "LTRUE", weights = w)
  p$d$L <- as.numeric(p$d$L)
  expect_no_match(rg_stop_text(pmed(rg_pair_single(p), method = "plugin")), "may be the cause")
  # The pair is in the data but the models do not use it.
  p <- rg_pair_fit(source = "C", weights = w)
  expect_no_match(rg_stop_text(pmed(rg_pair_single(p), method = "plugin")), "may be the cause")
})

test_that("C: a model of the numeric `LTRUE` column still runs beside a logical `L`", {
  p <- rg_pair_fit(source = "LTRUE")
  res <- pmed(rg_pair_single(p), method = "plugin", seed = 1)
  q <- p
  q$d$L <- NULL
  expect_true(res@diagnostics$refit_verified)
  expect_identical(res@estimate, pmed(rg_pair_single(q), method = "plugin", seed = 1)@estimate)
})

test_that("C: an extract with a missing source package is unverified, not an R error", {
  d <- rg_data()
  ex <- medfit::extract_mediation(stats::lm(M ~ X, d), model_y = stats::lm(Y ~ X + M, d),
                                  treatment = "X", mediator = "M", data = d)
  ex@source_package <- NA_character_
  expect_true(is.na(.refit_agreement(ex)$status))
  expect_error(pmed_probability_sensitivity(ex), "lm/glm extracts only")
})

test_that("C: an edited extract with a saved design stops without the hint", {
  # The saved design is not rebuilt by name, so the pair cannot be the cause.
  d <- rg_pair_fit()$d
  ex <- pmed(Y ~ X + M + L, formula_m = M ~ X + L, data = d, treatment = "X", mediator = "M",
             method = "plugin", seed = 1)@source_extract
  ex@estimates["m_LTRUE"] <- ex@estimates["m_LTRUE"] + 1
  msg <- rg_stop_text(pmed(ex, method = "plugin"))
  expect_match(msg, "refitted coefficients differ")
  expect_no_match(msg, "may be the cause")
})

test_that("C: no hint when the refitted coefficients and residual SDs agree", {
  p <- rg_pair_fit(source = "LTRUE")
  ex <- rg_pair_single(p)
  ex@a_path <- ex@a_path + 1
  for (msg in c(rg_stop_text(pmed(ex, method = "plugin")),
                rg_stop_text(pmed_probability_sensitivity(ex)))) {
    expect_match(msg, "`a_path` slot differs")
    expect_no_match(msg, "may be the cause")
  }
  par <- rg_pair_parallel(p)
  par@estimates["b2"] <- par@estimates["b2"] + 1
  msg <- rg_stop_text(pmed(par, method = "plugin"))
  expect_match(msg, "`b2` estimate differs")
  expect_no_match(msg, "may be the cause")
  ix <- rg_pair_single(rg_pair_fit(source = "LTRUE", xm = TRUE))
  ix@vcov <- 2 * ix@vcov
  msg <- rg_stop_text(pmed(ix, method = "plugin"))
  expect_match(msg, "covariance differs")
  expect_no_match(msg, "may be the cause")
})

test_that("C: the hint reads interaction labels and ignores a decoy the refit cannot use", {
  p <- rg_pair_fit(source = "L:C")
  expect_match(.refit_name_hint(rg_pair_single(p)), "`LTRUE` may be the cause")
  ex <- rg_pair_single(rg_pair_fit())
  ex@data$LTRUE <- as.character(ex@data$LTRUE)
  expect_identical(.refit_name_hint(ex), "")
})
