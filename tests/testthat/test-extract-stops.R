# Models that pmed() would compute wrongly stop (#247; spec tasks/SPEC-0.7.6-2026-12-25.md, part A).
# A1 factor covariate not coded by level indicators; A2 stored product X * M inside a term; A3 transformed
# mediator response; A4 factor treatment with other contrasts; A5 a coefficient for every arm.

es_methods <- c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco", "model_bootstrap")

es_data <- function(n = 400L) {
  set.seed(247)
  d <- data.frame(X = rep(0:1, n / 2), C = stats::rnorm(n), G = factor(sample(1:3, n, TRUE)))
  d$arm <- factor(ifelse(d$X == 1, "trt", "ctl"))
  d$num <- factor(d$X + 1) # levels 1 and 2, so that sum contrasts give the name of a level
  d$chr <- as.character(d$arm)
  d$L <- d$X == 1
  d$site <- factor(sample(c("a", "b"), n, TRUE))
  d$M <- 1 + 0.5 * d$X + 0.3 * d$C + stats::rnorm(n)
  d$M2 <- 2 + 0.3 * d$X + stats::rnorm(n)
  d$XM <- d$X * d$M
  d$XM2 <- d$X * d$M2
  d$P <- exp(d$M / 2)
  d$Y <- 0.4 * d$M + 0.3 * d$XM + 0.3 * d$M2 + 0.2 * d$C + stats::rnorm(n)
  d$Yb <- stats::rbinom(n, 1, stats::plogis(d$M - 1 + c(-2, 0, 2)[d$G]))
  d$Mb <- stats::rbinom(n, 1, stats::plogis(-0.5 + d$X + c(-1, 0, 1)[d$G]))
  d
}

# medfit's record as the attribute that probmed reads under every medfit version.
es_record <- function(ex, fits, keep = TRUE) {
  if (S7::prop_exists(ex, "equations")) ex@equations <- NULL
  if (!keep) return(ex)
  one <- function(f) list(terms = stats::terms(f), contrasts = f$contrasts, xlevels = f$xlevels,
                          weighted = FALSE, weights = NULL, has_offset = FALSE, offset = NULL)
  k <- length(fits) - 1L
  names(fits) <- c(if (k > 1L) paste0("m", seq_len(k)) else "m", "y")
  attr(ex, "probmed_equations") <- lapply(fits, one)
  ex
}

es_single <- function(fm, fy, data, record = TRUE, treatment = "X", mediator = "M") {
  ex <- medfit::extract_mediation(fm, model_y = fy, treatment = treatment, mediator = mediator, data = data)
  es_record(ex, list(fm, fy), record)
}

es_parallel <- function(rhs, treatment, data, record = TRUE, rhs2 = rhs, rhs_y = sub("^0 [+] ", "", rhs),
                        resp = "M", contrasts = NULL, covariates = NULL) {
  f <- function(y, x) {
    form <- stats::as.formula(paste(y, "~", x))
    fit <- stats::lm(form, data, contrasts = contrasts)
    fit
  }
  fits <- list(f(resp, rhs), f("M2", rhs2), f("Y", paste(c(rhs_y, "M", "M2", covariates), collapse = " + ")))
  ex <- medfit::extract_mediation(fits[[1]], model_y = fits[[3]], treatment = treatment, mediator = c("M", "M2"),
                                  mediator_models = fits[2], structure = "parallel", data = data)
  es_record(ex, fits, record)
}

es_plug <- function(ex, ...) suppressWarnings(pmed(ex, method = "plugin", seed = 1, ...))@estimate

# P_med without the residual correlation, which pmed() cannot measure for every coding of a factor.
es_independent <- function(ex) {
  r <- suppressWarnings(pmed(ex, method = "plugin"))
  r@diagnostics$parallel$estimate_independent_residuals %||% r@estimate
}

es_message <- function(expr) {
  suppressWarnings(tryCatch({ force(expr); "no error" }, error = conditionMessage))
}

# Every method stops, before the random-number stream is set.
expect_all_stop <- function(ex, pattern, info = NULL) {
  methods <- if (S7::S7_inherits(ex, medfit::ParallelMediationData)) es_methods[1:4] else es_methods
  for (method in methods) {
    set.seed(9)
    before <- .Random.seed
    expect_match(es_message(pmed(ex, method = method, n_boot = 10, seed = 1)), pattern, fixed = TRUE,
                 info = paste(info, method))
    expect_identical(.Random.seed, before, info = paste(info, method))
  }
}

a1 <- "is not coded by level indicators"
a2 <- "of the outcome model uses `XM`"
a3 <- "a transformed mediator is not supported"
a4 <- "is not the difference between an active and a reference level"
a5 <- "has no intercept and a coefficient for every level of the treatment"

# ---- A1 ----------------------------------------------------------------------

test_that("A1: a sum-coded covariate stops when P_med is standardized over it", {
  d <- es_data()
  s <- d
  stats::contrasts(s$G) <- stats::contr.sum(3)
  by_name <- d
  stats::contrasts(by_name$G) <- "contr.sum"
  for (record in c(TRUE, FALSE)) {
    for (data in list(s, by_name)) {
      fm <- stats::lm(M ~ X + C, data)
      gm <- stats::lm(M ~ X + G, data)
      yb <- stats::glm(Yb ~ X + M + G, stats::binomial(), data)
      expect_all_stop(es_single(stats::glm(M ~ X + C, data = data), yb, data, record), a1, paste("outcome", record))
      expect_all_stop(es_single(stats::glm(M ~ X + G, data = data),
                                stats::glm(Yb ~ X + M + C, stats::binomial(), data), data, record),
                      a1, paste("mediator", record))
    }
    # A binary mediator with a Gaussian outcome: only the mediator model matters.
    both <- es_single(stats::glm(Mb ~ X + G, stats::binomial(), s), stats::glm(Y ~ X + Mb + G, data = s), s, record,
                      mediator = "Mb")
    expect_match(es_message(es_plug(both)), "the mediator model is not coded", fixed = TRUE)
    # Within a covariate interaction, too.
    inter <- es_single(stats::glm(M ~ X + C, data = s), stats::glm(Yb ~ X + M + C * G, stats::binomial(), s), s, record)
    expect_match(es_message(es_plug(inter)), a1, fixed = TRUE)
    inter <- es_single(stats::glm(M ~ X + C, data = s), stats::glm(Yb ~ X + M + C + C:G, stats::binomial(), s), s,
                       record)
    expect_match(es_message(es_plug(inter)), a1, fixed = TRUE)
  }
  msg <- es_message(es_plug(es_single(stats::glm(M ~ X, data = s),
                                      stats::glm(Yb ~ X + M + G, stats::binomial(), s), s)))
  for (part in c("`G` in the outcome model", "`G1`", "contr.treatment", "formula interface")) {
    expect_match(msg, part, fixed = TRUE)
  }
})

test_that("A1: contrasts passed to the fit or set as an option are found with the record only", {
  d <- es_data()
  fm <- stats::glm(M ~ X, data = d)
  own <- stats::glm(Yb ~ X + M + G, stats::binomial(), d, contrasts = list(G = "contr.sum"))
  opt <- withr::with_options(list(contrasts = c("contr.sum", "contr.poly")),
                             stats::glm(Yb ~ X + M + G + poly(C, 2), stats::binomial(), d))
  expect_all_stop(es_single(fm, own, d), a1)
  expect_all_stop(es_single(fm, opt, d), a1)
  # The record outranks the attribute of the data, in both directions.
  s <- d
  stats::contrasts(s$G) <- stats::contr.sum(3)
  t <- d
  stats::contrasts(t$G) <- stats::contr.treatment(3)
  expect_match(es_message(es_plug(es_single(fm, own, t))), a1, fixed = TRUE)
  plain <- es_single(fm, stats::glm(Yb ~ X + M + G, stats::binomial(), d), d)
  expected <- es_plug(plain)
  plain@data <- s
  expect_equal(es_plug(plain), expected)
})

test_that("A1: level names are compared by position, not by the row names of the matrix", {
  d <- es_data()
  d$G <- factor(d$G, levels = c("2", "3", "1"))
  stats::contrasts(d$G) <- stats::contr.treatment(3) # column "2" marks the second level, "3"
  for (record in c(TRUE, FALSE)) {
    ex <- es_single(stats::glm(M ~ X, data = d), stats::glm(Yb ~ X + M + G, stats::binomial(), d), d, record)
    expect_match(es_message(es_plug(ex)), a1, fixed = TRUE)
  }
  # Also when the recorded matrix keeps the row names of contr.treatment(3).
  ex <- es_single(stats::glm(M ~ X, data = d), stats::glm(Yb ~ X + M + G, stats::binomial(), d), d)
  attr(ex, "probmed_equations")$y$contrasts$G <- stats::contr.treatment(3)
  expect_match(es_message(es_plug(ex)), a1, fixed = TRUE)
})

test_that("A1: indicators under any name, and models that do not standardize over the factor, run", {
  d <- es_data()
  yb <- function(data, f = Yb ~ X + M + G) stats::glm(f, stats::binomial(), data)
  gm <- function(data, f = M ~ X + G) stats::glm(f, data = data)
  codings <- list(stats::contr.treatment(3), stats::contr.treatment(3, base = 2), stats::contr.SAS(3),
                  "contr.treatment", "contr.SAS")
  for (record in c(TRUE, FALSE)) {
    expected <- es_plug(es_single(gm(d), yb(d), d, record))
    for (k in codings) {
      s <- d
      stats::contrasts(s$G) <- k
      expect_equal(es_plug(es_single(gm(s), yb(s), s, record)), expected, tolerance = 1e-6)
    }
    s <- d
    stats::contrasts(s$G) <- stats::contr.sum(3)
    # One indicator for every level, whatever the contrasts say.
    every <- es_single(gm(s, M ~ 0 + G + X), yb(s, Yb ~ 0 + G + X + M), s, record)
    if ("G1" %in% every@outcome_predictors) {
      expect_equal(es_plug(every), expected, tolerance = 1e-6)
    } else {
      # medfit before 0.24.2 leaves the first column out, so the rebuilt design would be wrong.
      expect_match(es_message(es_plug(every)), a1, fixed = TRUE)
    }
    # Gaussian models, and a Gaussian outcome model: the covariate cancels.
    expect_equal(es_plug(es_single(stats::lm(M ~ X + G, s), stats::lm(Y ~ X + M + G, s), s, record)),
                 es_plug(es_single(stats::lm(M ~ X + G, d), stats::lm(Y ~ X + M + G, d), d, record)))
    mb <- function(data) {
      es_single(stats::glm(Mb ~ X + C, stats::binomial(), data), stats::glm(Y ~ X + Mb + C + G, data = data), data,
                record, mediator = "Mb")
    }
    expect_equal(es_plug(mb(s)), es_plug(mb(d)))
    # A factor that the models do not use, and one whose dummy names belong to numeric columns.
    expect_equal(es_plug(es_single(gm(s, M ~ X + C), yb(s, Yb ~ X + M + C), s, record)),
                 es_plug(es_single(gm(d, M ~ X + C), yb(d, Yb ~ X + M + C), d, record)))
    # An unobserved level: lm() drops the contrasts of the factor and uses the default.
    u <- d
    u$G <- factor(u$G, levels = 1:4)
    stats::contrasts(u$G) <- stats::contr.sum(4)
    ex <- suppressWarnings(es_single(gm(u), yb(u), u, record))
    expect_equal(es_plug(ex), expected)
  }
  # Without `C` itself, `C:G` has a column for every level (contrasts passed to the fit; see the record).
  slopes <- function(...) {
    es_single(stats::glm(M ~ X, data = d), stats::glm(Yb ~ X + M + C:G, stats::binomial(), d, ...), d)
  }
  expect_equal(es_plug(slopes(contrasts = list(G = "contr.sum"))), es_plug(slopes()), tolerance = 1e-6)
  # The formula interface computes with the fitted design, so any coding is right.
  s <- d
  stats::contrasts(s$G) <- stats::contr.sum(3)
  fit <- function(data) {
    pmed(Yb ~ X + M + G, formula_m = M ~ X + G, data = data, treatment = "X", mediator = "M",
         family_y = stats::binomial(), method = "plugin", seed = 1)@estimate
  }
  expect_equal(fit(s), fit(d), tolerance = 1e-6)
})

test_that("A1: a numeric column named like a dummy of an unused factor is not that dummy", {
  d <- es_data()
  d$H1 <- d$C
  d$H <- factor(sample(1:3, nrow(d), TRUE))
  stats::contrasts(d$H) <- stats::contr.sum(3)
  fm <- stats::glm(M ~ X, data = d)
  fy <- stats::glm(Yb ~ X + M + H1, stats::binomial(), d)
  for (record in c(TRUE, FALSE)) {
    # 0.7.5 stops here, because it cannot tell the two readings apart.
    expect_match(es_message(es_plug(es_single(fm, fy, d, record))), "cannot tell whether the model column `H1`",
                 fixed = TRUE)
  }
})

test_that("A1: a numeric variable inside an interaction is not a level of another factor", {
  d <- es_data()
  d$H1 <- d$C
  d$H <- factor(sample(1:3, nrow(d), TRUE))
  # The record holds both names: `H1` is numeric, and `H2` is a contrast of `H`.
  ex <- es_single(stats::glm(M ~ X, data = d), stats::glm(Yb ~ X + M + G:H1, stats::binomial(), d), d)
  attr(ex, "probmed_equations")$y$contrasts$H <- "contr.sum"
  attr(ex, "probmed_equations")$y$xlevels$H <- c("1", "2", "3")
  expect_no_match(es_message(es_plug(ex)), a1, fixed = TRUE)
})

# ---- A2 ----------------------------------------------------------------------

test_that("A2: a stored product inside another outcome term stops in every method", {
  d <- es_data()
  fm <- stats::lm(M ~ X + C, d)
  terms <- c("poly(XM, 2)", "I(XM^2)", "C:XM", "splines::ns(XM, df = 3)", "I(XM/2)", "XM:G")
  for (record in c(TRUE, FALSE)) {
    for (term in terms) {
      fy <- stats::lm(stats::as.formula(paste("Y ~ X + M + C +", term)), d)
      ex <- es_single(fm, fy, d, record)
      if (term == "poly(XM, 2)") expect_all_stop(ex, a2, paste(term, record))
      expect_match(es_message(es_plug(ex)), a2, fixed = TRUE, info = paste(term, record))
      expect_match(es_message(pmed_probability_sensitivity(ex)), a2, fixed = TRUE, info = paste(term, record))
      par <- es_parallel("X + C", "X", d, record, covariates = term)
      expect_match(es_message(es_plug(par)), a2, fixed = TRUE, info = paste(term, record))
    }
    # The second mediator, a rescaled product, a binary outcome.
    expect_match(es_message(es_plug(es_parallel("X", "X", d, record, covariates = "poly(XM2, 2)"))),
                 "uses `XM2`", fixed = TRUE)
    r <- transform(d, XM = 3 - 2 * XM + 0.5 * M)
    expect_match(es_message(es_plug(es_single(fm, stats::lm(Y ~ X + M + C + I(XM^2), r), r, record))), a2,
                 fixed = TRUE)
    bin <- es_single(stats::glm(M ~ X + C, data = d),
                     stats::glm(Yb ~ X + M + C + I(XM^2), stats::binomial(), d), d, record)
    expect_all_stop(bin, a2)
  }
})

test_that("A2: the message names an alternative that exists", {
  d <- es_data()
  fm <- stats::lm(M ~ X + C, d)
  ex <- es_single(fm, stats::lm(Y ~ X + M + C + poly(XM, 2), d), d)
  expect_match(es_message(es_plug(ex)), "put `X * M` in the outcome formula", fixed = TRUE)
  expect_match(es_message(es_plug(ex)), "`poly(XM, 2)`", fixed = TRUE)
  sens <- es_message(pmed_probability_sensitivity(ex))
  expect_match(sens, "pmed_probability_sensitivity() cannot use this model", fixed = TRUE)
  expect_no_match(sens, "put `X * M`", fixed = TRUE)
  par <- es_message(es_plug(es_parallel("X", "X", d, covariates = "poly(XM, 2)")))
  expect_no_match(par, "put `X * M`", fixed = TRUE)
  expect_match(par, "not supported", fixed = TRUE)
})

test_that("A2: the formula interface and an X:M model stop too", {
  d <- es_data()
  for (f in list(Y ~ X + M + C + poly(XM, 2), Y ~ X * M + C + I(XM^2))) {
    for (method in es_methods) {
      expect_match(es_message(pmed(f, formula_m = M ~ X + C, data = d, treatment = "X", mediator = "M",
                                   method = method, n_boot = 10)), a2, fixed = TRUE, info = method)
    }
  }
  bare <- medfit::extract_mediation(stats::lm(M ~ X + C, d), model_y = stats::lm(Y ~ X * M + C + I(XM^2), d),
                                    treatment = "X", mediator = "M", data = d)
  expect_match(es_message(es_plug(bare)), a2, fixed = TRUE)
  # Before the strict refit, which cannot be run here.
  bare <- medfit::extract_mediation(stats::lm(M ~ X + C, d), treatment = "X", mediator = "M", data = d,
                                    model_y = stats::lm(Y ~ X * M + I(XM^2) + poly(C, 2), d))
  expect_match(es_message(es_plug(bare)), a2, fixed = TRUE)
})

test_that("A2: a product stored as a factor stops inside an interaction", {
  d <- es_data()
  d$XMf <- factor(d$X * d$Mb)
  for (record in c(TRUE, FALSE)) {
    ex <- es_single(stats::glm(Mb ~ X, stats::binomial(), d), stats::glm(Y ~ X + Mb + C:XMf, data = d), d, record,
                    mediator = "Mb")
    expect_match(es_message(es_plug(ex)), "uses `XMf`", fixed = TRUE)
  }
})

test_that("A2: terms without a product, and names inside level text, run with the same number", {
  d <- es_data()
  fm <- stats::lm(M ~ X + C, d)
  d$K <- factor(rep_len(c("XM", "C:XM", "z"), nrow(d)))
  d$XMZ <- stats::rnorm(nrow(d))
  closed <- function(ex) .pmed_parallel_closed(ex@a_path, ex@b_path, ex@sigma_m, ex@sigma_y, 1)
  for (record in c(TRUE, FALSE)) {
    for (term in c("poly(C, 2)", "C + K", "C + factor(K)", "C + C:K", "poly(XMZ, 2)", "I(XMZ^2)", "C:XMZ")) {
      ex <- es_single(fm, stats::lm(stats::as.formula(paste("Y ~ X + M +", term)), d), d, record)
      expect_identical(es_message(es_plug(ex)), "no error", info = paste(term, record))
      expect_equal(es_plug(ex), closed(ex), tolerance = 0.05, info = paste(term, record))
    }
    # A product as its own term keeps the message of 0.7.5.
    ex <- es_single(fm, stats::lm(Y ~ X + M + C + XM, d), d, record)
    expect_match(es_message(es_plug(ex)), "the covariate `XM` equals the product", fixed = TRUE)
    expect_no_match(es_message(es_plug(ex)), a2, fixed = TRUE)
    # Used in the mediator model of another variable only, or not at all.
    expect_identical(es_message(es_plug(es_single(fm, stats::lm(Y ~ X + M + C, d), d, record))), "no error")
  }
})

test_that("A2: what the extract cannot show keeps the behavior of 0.7.5", {
  d <- es_data()
  fm <- stats::lm(M ~ X + C, d)
  d$H <- d$XM + d$C
  sum_term <- es_single(fm, stats::lm(Y ~ X + M + poly(H, 2), d), d)
  expect_identical(es_message(es_plug(sum_term)), "no error")
  no_data <- es_single(fm, stats::lm(Y ~ X + M + C + poly(XM, 2), d), d)
  no_data@data <- NULL
  expect_identical(es_message(es_plug(no_data)), "no error")
})

test_that("A2: a matrix covariate is unknown and keeps the behavior of 0.7.5", {
  d <- es_data()
  d$Z <- cbind(Z1 = d$C, r = d$XM)
  fm <- stats::lm(M ~ X + C, d)
  one <- function(term, record) es_single(fm, stats::lm(stats::as.formula(paste("Y ~ X + M +", term)), d), d, record)
  for (record in c(TRUE, FALSE)) {
    for (term in c("I(Z[, 1]^2)", "poly(Z[, 1], 2)", "poly(Z[, \"Z1\"], 2)")) {
      expect_equal(es_plug(one(term, record)), es_plug(one(sub("Z\\[[^]]*\\]", "C", term), record)), info = paste(term, record))
    }
    expect_identical(es_message(es_plug(one("I(Z[, 2]^2)", record))), "no error")
  }
})

test_that("A2: a logical product and a treatment made in the formula are tested", {
  d <- es_data()
  d$XL <- d$X == 1 & d$Mb == 1
  fm <- stats::glm(Mb ~ X, stats::binomial(), d)
  for (record in c(TRUE, FALSE)) {
    ex <- es_single(fm, stats::glm(Y ~ X + Mb + C + C:XL, data = d), d, record, mediator = "Mb")
    expect_match(es_message(.extract_stops(ex)), "uses `XL`", fixed = TRUE)
  }
  h <- d
  stats::contrasts(h$num) <- matrix(c(-0.5, 0.5), 2)
  for (record in c(TRUE, FALSE)) {
    for (arm in list(c("factor(X)", "factor(X)1"), c("as.factor(X)", "as.factor(X)1"),
                     c("ifelse(X == 1, \"b\", \"a\")", "ifelse(X == 1, \"b\", \"a\")b"), c("num", "num1"))) {
      for (term in c("poly(XM, 2)", "C:XM")) {
        ex <- es_parallel(arm[1], arm[2], h, record, covariates = term)
        expect_match(es_message(es_plug(ex)), a2, fixed = TRUE, info = paste(arm[1], term, record))
      }
      ex <- es_parallel(arm[1], arm[2], h, record, covariates = "XM")
      expect_match(es_message(es_plug(ex)), "the covariate `XM` equals the product", fixed = TRUE)
      expect_identical(es_message(es_plug(es_parallel(arm[1], arm[2], h, record, covariates = "poly(C, 2)"))), "no error")
    }
  }
  # An unrelated factor whose name starts the label does not hide the treatment.
  h$a <- factor(rep_len(c(1, 1, 2, 2), nrow(h)))
  expect_match(es_message(es_plug(es_parallel("num", "num1", transform(h, n = a), covariates = "poly(XM, 2)"))), a2, fixed = TRUE)
  expect_match(es_message(es_plug(es_parallel("num", "num1", transform(h, n = a), covariates = "XM"))),
               "the covariate `XM` equals the product", fixed = TRUE)
  expect_null(.two_arms("factor(G)2", d))
  expect_null(.two_arms("X", d))
})

# ---- A3 ----------------------------------------------------------------------

test_that("A3: a mediator model for a transformed mediator stops when the record shows it", {
  d <- es_data()
  d$M <- exp(d$M / 2)
  fy <- stats::lm(Y ~ X + M + C, d)
  if (medfit_stops_first()) {
    expect_error(es_single(stats::lm(log(M) ~ X + C, d), fy, d), medfit_response_stop)
    expect_error(es_parallel("X + poly(C, 2)", "X", d, resp = "log(M)"), medfit_response_stop)
    skip("this medfit stops first; an extract saved by an earlier one still needs the stop of pmed()")
  }
  for (rhs in c("X + C", "X + poly(C, 2)")) {
    ex <- es_single(stats::lm(stats::as.formula(paste("log(M) ~", rhs)), d), fy, d)
    expect_all_stop(ex, a3, rhs)
    expect_match(es_message(pmed_probability_sensitivity(ex)), a3, fixed = TRUE)
  }
  expect_match(es_message(es_plug(ex)), "fitted for `log(M)`, not for `M`", fixed = TRUE)
  # Unknown without the record.
  ex <- es_single(stats::lm(log(M) ~ X + poly(C, 2), d), fy, d, record = FALSE)
  expect_identical(es_message(es_plug(ex)), "no error")
  # Each parallel mediator; the first, then the second.
  expect_all_stop(es_parallel("X + poly(C, 2)", "X", d, resp = "log(M)"), a3)
  fits <- list(stats::lm(M ~ X, d), stats::lm(I(M2^2) ~ X + poly(C, 2), d), stats::lm(Y ~ X + M + M2, d))
  second <- es_record(medfit::extract_mediation(
    fits[[1]], model_y = fits[[3]], treatment = "X", mediator = c("M", "M2"), mediator_models = fits[2],
    structure = "parallel", data = d
  ), fits)
  expect_match(es_message(es_plug(second)), "the model of mediator `M2` was fitted for `M2^2`", fixed = TRUE)
})

test_that("A3: another spelling of the mediator runs when the refit gives the extract", {
  d <- es_data()
  fy <- stats::glm(Y ~ X + Mb, data = d)
  expected <- es_plug(es_single(stats::glm(Mb ~ X, stats::binomial(), d), fy, d, mediator = "Mb"))
  for (resp in c("factor(Mb)", "Mb == 1", "as.integer(Mb)", "d$Mb")) {
    fm <- stats::glm(stats::as.formula(paste(resp, "~ X")), stats::binomial(), d)
    expect_equal(es_plug(es_single(fm, fy, d, mediator = "Mb")), expected, info = resp)
  }
  # The other outcome is another mediator.
  fm <- stats::glm(1 - Mb ~ X, stats::binomial(), d)
  expect_match(es_message(es_plug(es_single(fm, fy, d, mediator = "Mb"))),
               if (medfit_stops_first()) medfit_response_stop else a3, fixed = TRUE)
  # A refit that cannot run shows nothing, so the model stops.
  fm <- stats::glm(factor(Mb) ~ X + poly(C, 2), stats::binomial(), d)
  expect_match(es_message(es_plug(es_single(fm, fy, d, mediator = "Mb"))),
               "Write the name of the mediator alone as the response", fixed = TRUE)
  par <- es_parallel("X", "X", d)
  same <- par
  attr(same, "probmed_equations")$m2$terms <- stats::terms(d$M2 ~ X)
  expect_equal(es_plug(same), es_plug(par))
})

test_that("A3: brackets, I() and as.numeric() are not transformations", {
  d <- es_data()
  fy <- stats::lm(Y ~ X + M + poly(C, 2), d)
  for (record in c(TRUE, FALSE)) {
    expected <- es_plug(es_single(stats::lm(M ~ X + poly(C, 2), d), fy, d, record))
    for (resp in c("I(M)", "(M)", "as.numeric(M)", "I((as.numeric(M)))")) {
      ex <- es_single(stats::lm(stats::as.formula(paste(resp, "~ X + poly(C, 2)")), d), fy, d, record)
      expect_equal(es_plug(ex), expected, info = resp)
    }
    # Both models use log(P), and the extract says so.
    d$logP <- log(d$P)
    logs <- es_single(stats::lm(log(P) ~ X + poly(C, 2), d), stats::lm(Y ~ X + log(P) + poly(C, 2), d), d, record,
                      mediator = "log(P)")
    named <- es_single(stats::lm(logP ~ X + poly(C, 2), d), stats::lm(Y ~ X + logP + poly(C, 2), d), d, record,
                       mediator = "logP")
    expect_equal(es_plug(logs), es_plug(named), info = record)
    # A transformed outcome is accepted.
    out <- es_single(stats::lm(M ~ X + poly(C, 2), d), stats::lm(exp(Y) ~ X + M + poly(C, 2), d), d, record)
    expect_identical(es_message(es_plug(out)), "no error")
    # A name that is not R syntax.
    d$`my m` <- d$M
    odd <- es_single(stats::lm(`my m` ~ X + poly(C, 2), d), stats::lm(Y ~ X + `my m` + poly(C, 2), d), d, record,
                     mediator = "`my m`")
    expect_no_match(es_message(es_plug(odd)), a3, fixed = TRUE)
  }
})

# ---- A4 ----------------------------------------------------------------------

test_that("A4: a factor treatment with other contrasts stops in every method", {
  d <- es_data()
  s <- d
  stats::contrasts(s$num) <- stats::contr.sum(2)
  by_name <- d
  stats::contrasts(by_name$num) <- "contr.sum"
  for (record in c(TRUE, FALSE)) {
    for (rhs in c("num + C", "num + poly(C, 2)")) {
      expect_all_stop(es_parallel(rhs, "num1", s, record), a4, paste(rhs, record))
    }
    expect_match(es_message(es_plug(es_parallel("num + C", "num1", by_name, record))), a4, fixed = TRUE)
    h <- d
    # The reversed and the stretched difference.
    for (k in list(c(0.5, -0.5), c(-1, 1), c(0, 2))) {
      stats::contrasts(h$num) <- matrix(k, 2, dimnames = list(NULL, "1"))
      expect_match(es_message(es_plug(es_parallel("num", "num1", h, record))), a4, fixed = TRUE)
    }
    # Three arms: an indicator column, but every other level differs from the active one in the other column too.
    k <- matrix(c(0, 1, 0, 0, 1, 2), 3, dimnames = list(NULL, c("p", "q")))
    stats::contrasts(h$G) <- k
    expect_match(es_message(es_plug(es_parallel("G", "Gp", h, record))), a4, fixed = TRUE)
    # No reference row: the levels add up to the intercept.
    stats::contrasts(h$G) <- matrix(c(1, 0, 0, 0, 1, -1), 3, dimnames = list(NULL, c("p", "q")))
    expect_match(es_message(es_plug(es_parallel("G", "Gp", h, record))), a4, fixed = TRUE)
  }
  msg <- es_message(es_plug(es_parallel("num + C", "num1", s)))
  for (part in c("`num1`", "the model of mediator `M`", "contr.treatment")) expect_match(msg, part, fixed = TRUE)
})

test_that("A4: contrasts passed to the fits or set as an option are found with the record only", {
  d <- es_data()
  own <- function(record) es_parallel("num + poly(C, 2)", "num1", d, record, contrasts = list(num = "contr.sum"))
  opt <- function(record) {
    withr::with_options(list(contrasts = c("contr.sum", "contr.poly")),
                        es_parallel("num + poly(C, 2)", "num1", d, record))
  }
  expect_all_stop(own(TRUE), a4)
  expect_all_stop(opt(TRUE), a4)
  expect_match(es_message(es_plug(es_parallel("factor(X) + poly(C, 2)", "factor(X)1", d,
                                              contrasts = list(`factor(X)` = "contr.sum")))), a4, fixed = TRUE)
  expect_identical(es_message(es_plug(own(FALSE))), "no error")
  expect_identical(es_message(es_plug(opt(FALSE))), "no error")
  # One mediator model among several.
  one <- es_parallel("num + poly(C, 2)", "num2", d)
  attr(one, "probmed_equations")$m2$contrasts <- list(num = matrix(c(1, -1), 2, dimnames = list(NULL, "2")))
  expect_match(es_message(es_plug(one)), "the model of mediator `M2`", fixed = TRUE)
})

test_that("A4: a coefficient that is active minus reference runs with the same number", {
  d <- es_data()
  for (record in c(TRUE, FALSE)) {
    expected <- es_independent(es_parallel("num + C", "num2", d, record))
    expect_equal(expected, es_independent(es_parallel("X + C", "X", d, record)))
    h <- d
    for (k in list(c(-0.5, 0.5), c(0, 1), c(-1 / 3, 2 / 3))) {
      stats::contrasts(h$num) <- matrix(k, 2, dimnames = list(NULL, "2"))
      expect_equal(es_independent(es_parallel("num + C", "num2", h, record)), expected)
    }
    for (k in list(stats::contr.treatment(2), "contr.treatment")) {
      stats::contrasts(h$num) <- k
      expect_equal(es_independent(es_parallel("num + C", "num2", h, record)), expected)
    }
    # contr.SAS: level 1 against level 2, the contrast in the other direction.
    for (k in list(stats::contr.SAS(2), "contr.SAS")) {
      stats::contrasts(h$num) <- k
      expect_equal(es_independent(es_parallel("num + C", "num1", h, record)), 1 - expected)
    }
    # Three arms against any base; the contrasts of the outcome model do not matter.
    three <- es_independent(es_parallel("G", "G3", d, record))
    stats::contrasts(h$G) <- stats::contr.treatment(3, base = 1)
    expect_equal(es_independent(es_parallel("G", "G3", h, record)), three)
    # A sum-coded covariate.
    cov <- es_independent(es_parallel("arm + G", "armtrt", d, record))
    stats::contrasts(h$G) <- stats::contr.sum(3)
    expect_equal(es_independent(es_parallel("arm + G", "armtrt", h, record)), cov)
    # A numeric treatment named like a column of an unused factor.
    h <- d
    h$num1 <- h$X
    stats::contrasts(h$num) <- stats::contr.sum(2)
    expect_equal(es_independent(es_parallel("num1 + C", "num1", h, record)), expected)
  }
})

test_that("A4: a treatment factor made in the formula runs, and an ordered treatment stops with the record", {
  d <- es_data()
  d$o <- factor(d$arm, ordered = TRUE)
  expected <- es_independent(es_parallel("arm", "armtrt", d))
  for (record in c(TRUE, FALSE)) {
    for (v in c("factor(arm)", "C(arm)", "stats::relevel(arm, \"ctl\")", "as.character(arm)", "chr",
                "droplevels(arm)")) {
      expect_equal(es_independent(es_parallel(v, paste0(v, "trt"), d, record)), expected, info = paste(v, record))
    }
    expect_equal(es_independent(es_parallel("I(arm == \"trt\")", "I(arm == \"trt\")TRUE", d, record)), expected)
  }
  # `o.L` differs by 1.41 between the arms.
  expect_match(es_message(es_plug(es_parallel("o", "o.L", d))), a4, fixed = TRUE)
  expect_identical(es_message(es_plug(es_parallel("o", "o.L", d, record = FALSE))), "no error")
})

test_that("A4: every coding that gives a difference between two arms runs with the same number", {
  d <- es_data()
  expected <- es_independent(es_parallel("G", "G2", d))
  codings <- list(
    centered = stats::contr.treatment(3) - 1 / 3,
    successive = matrix(c(-2, 1, 1, -1, -1, 2) / 3, 3, dimnames = list(NULL, c("2", "s"))), # MASS::contr.sdif(3)
    shifted = matrix(c(0, 1, 0, 1, 1, 2), 3, dimnames = list(NULL, c("2", "3")))
  )
  for (name in names(codings)) {
    h <- d
    stats::contrasts(h$G) <- codings[[name]]
    for (record in c(TRUE, FALSE)) {
      expect_equal(es_independent(es_parallel("G", "G2", h, record)), expected, info = paste(name, record))
    }
  }
  expect_identical(.level_difference(stats::contr.treatment(3, base = 3), 1L), c(1L, 3L))
  for (k in list(stats::contr.sum(3), stats::contr.helmert(3), stats::contr.poly(3))) {
    expect_null(.level_difference(k, 1L))
  }
})

test_that("A1 and A4: a contrast function that is not from stats is unknown, whatever its columns are called", {
  d <- es_data()
  arms <- es_parallel("arm", "armtrt", d)
  for (j in c("m1", "m2")) attr(arms, "probmed_equations")[[j]]$contrasts <- list(arm = "contr.ref")
  expect_equal(es_plug(arms), es_plug(es_parallel("arm", "armtrt", d)))
  binary <- es_single(stats::lm(M ~ X, d), stats::glm(Yb ~ X + M + G, stats::binomial(), d), d)
  attr(binary, "probmed_equations")$y$contrasts <- list(G = "contr.ref")
  expect_identical(es_message(.extract_stops(binary)), "no error")
  attr(binary, "probmed_equations")$y$contrasts <- list(G = "contr.sum")
  expect_match(es_message(.extract_stops(binary)), a1, fixed = TRUE)
})

test_that("A4: a named contrast function with its own column names is unknown", {
  skip_if_not_installed("MASS")
  d <- es_data()
  h <- d
  stats::contrasts(h$G) <- MASS::contr.sdif(3)
  ex <- es_parallel("G", "G2-1", h)
  for (j in c("m1", "m2")) attr(ex, "probmed_equations")[[j]]$contrasts <- list(G = "contr.sdif")
  expect_equal(es_independent(ex), es_independent(es_parallel("G", "G2", d)))
})

test_that("A4: the message for an ordered treatment does not advise the defaults, which gave the problem", {
  d <- es_data()
  d$o <- factor(d$arm, ordered = TRUE)
  expect_match(es_message(es_plug(es_parallel("o", "o.L", d))), "Use factor(o, ordered = FALSE)", fixed = TRUE)
})

# ---- A5 ----------------------------------------------------------------------

test_that("A5: a coefficient for every arm stops: factor, character and logical arms, and factor(X)1", {
  d <- es_data()
  arms <- list(c("arm", "armtrt"), c("chr", "chrtrt"), c("L", "LTRUE"), c("factor(X)", "factor(X)1"),
               c("factor(X, labels = c(\"a\", \"b\"))", "factor(X, labels = c(\"a\", \"b\"))b"),
               c("I(arm == \"trt\")", "I(arm == \"trt\")TRUE"), c("G", "G2"))
  for (record in c(TRUE, FALSE)) {
    for (a in arms) {
      ex <- es_parallel(paste("0 +", a[1], "+ C"), a[2], d, record)
      expect_all_stop(ex, a5, paste(a[2], record))
      # One affected model among several.
      ex <- es_parallel(a[1], a[2], d, record, rhs2 = paste("0 +", a[1]))
      expect_match(es_message(es_plug(ex)), "cannot use this model: the model of mediator `M2`", fixed = TRUE,
                   info = paste(a[2], record))
    }
    expect_match(es_message(es_plug(es_parallel("0 + arm + site", "armtrt", d, record))), a5, fixed = TRUE)
    # A level that no row has.
    u <- d
    u$arm <- factor(u$arm, levels = c("ctl", "trt", "new"))
    expect_match(es_message(es_plug(es_parallel("0 + arm", "armtrt", u, record))), a5, fixed = TRUE)
  }
  expect_match(es_message(es_plug(es_parallel("0 + arm", "armtrt", d))), "not supported", fixed = TRUE)
  # The record holds the levels when the data are gone.
  ex <- es_parallel("0 + arm", "armtrt", d)
  ex@data <- NULL
  expect_match(es_message(es_plug(ex)), a5, fixed = TRUE)
})

test_that("A5: a numeric column that repeats the indicator does not hide the arms", {
  d <- es_data()
  d$armtrt <- as.numeric(d$arm == "trt")
  expect_match(es_message(es_plug(es_parallel("0 + arm", "armtrt", d, record = FALSE))), a5, fixed = TRUE)
  # Another numeric variable of that name is the treatment itself.
  d$armtrt <- d$C
  expect_identical(es_message(es_plug(es_parallel("0 + armtrt", "armtrt", d, record = FALSE))), "no error")
})

test_that("A5: no intercept but a difference between arms runs with the same number", {
  d <- es_data()
  for (record in c(TRUE, FALSE)) {
    # `0 + site + arm` is the model `site + arm` in other coordinates.
    for (a in list(c("arm", "armtrt"), c("factor(X)", "factor(X)1"), c("L", "LTRUE"),
                   c("I(arm == \"trt\")", "I(arm == \"trt\")TRUE"))) {
      expect_equal(es_plug(es_parallel(paste("0 + site +", a[1]), a[2], d, record)),
                   es_plug(es_parallel(paste("site +", a[1]), a[2], d, record)), info = paste(a[1], record))
    }
    expect_equal(es_plug(es_parallel("0 + site + X", "X", d, record)),
                 es_plug(es_parallel("site + X", "X", d, record)))
    expect_identical(es_message(es_plug(es_parallel("0 + X", "X", d, record))), "no error")
    # A constant column replaces the intercept, so one arm is not estimated.
    d$one <- 1
    ref <- es_parallel("0 + one + X", "X", d, record)
    expect_equal(es_plug(ref), es_plug(es_parallel("X", "X", d, record)))
    ref <- suppressWarnings(es_parallel("0 + one + arm", "armctl", d, record, rhs_y = "arm"))
    expect_true(is.na(ref@estimates[["m1_armtrt"]]))
    expect_equal(es_independent(ref), 1 - es_independent(es_parallel("arm", "armtrt", d, record)))
    # With an intercept, the count of names that start with `factor(X)` says nothing.
    expect_match(es_message(es_plug(es_parallel("factor(X) * C", "factor(X)1", d, record))),
                 "does not support these terms")
    # Two numeric indicators are not found (named in NEWS), also when an unused factor has these dummy names.
    d$k1 <- 1 - d$X
    d$k2 <- d$X
    d$k <- factor(rep_len(c(1, 1, 2, 2), nrow(d)))
    expect_identical(es_message(es_plug(es_parallel("0 + k1 + k2", "k2", d, record))), "no error")
  }
})

# ---- order, text and both medfit versions -------------------------------------

test_that("no label or level text is evaluated", {
  d <- es_data()
  # Forward slashes: the path goes into R code, where the backslashes of Windows are escapes.
  hit <- gsub("\\", "/", tempfile(), fixed = TRUE)
  bad <- sprintf("I(file.create(\"%s\"))", hit)
  d$E <- factor(rep_len(c(bad, "b", "c"), nrow(d)))
  d$num <- factor(d$X, labels = c("ctl", bad))
  stats::contrasts(d$E) <- stats::contr.sum(3)
  for (record in c(TRUE, FALSE)) {
    ex <- es_parallel("0 + num", paste0("num", bad), d, record)
    expect_match(es_message(es_plug(ex)), a5, fixed = TRUE)
    ex <- es_single(stats::lm(M ~ X, d), stats::lm(Y ~ X + M + E + C:E + poly(XM, 2), d), d, record)
    expect_match(es_message(es_plug(ex)), a2, fixed = TRUE)
    # A name that is a call, put into the extract by hand.
    ex@estimates <- stats::setNames(ex@estimates, sub("y_poly(XM, 2)1", paste0("y_", bad), names(ex@estimates),
                                                      fixed = TRUE))
    es_message(.extract_stops(ex))
    trt <- es_parallel("X", "X", d, record)
    trt@treatment <- bad
    es_message(.extract_stops(trt))
    # A recorded response is compared, not evaluated.
    trt <- es_parallel("X + poly(C, 2)", "X", d)
    attr(trt, "probmed_equations")$m1$terms <- stats::terms(stats::as.formula(paste(bad, "~ X")))
    expect_match(es_message(.extract_stops(trt)), a3, fixed = TRUE)
  }
  expect_false(file.exists(hit))
})

test_that("labels are read without evaluating them, and two readings are unknown", {
  d <- es_data()
  part <- .label_parts("poly(C, 2)1", d, evaluate = FALSE)
  expect_length(part, 1L)
  expect_identical(part[[1L]]$vars, "C")
  expect_null(.label_parts("log(abs(C))", d, evaluate = FALSE)[[1L]]$value)
  expect_length(.label_parts("log(abs(C))", d)[[1L]]$value, nrow(d))
  unknown <- .equation_record(es_parallel("X", "X", d, record = FALSE))$m1
  expect_identical(.coded_column("num1", unknown, d)$names[1L], "num")
  d$nu <- factor(rep_len(c("m1", "x"), nrow(d)))
  expect_null(.coded_column("num1", unknown, d))
})

test_that("the order of the checks: arguments, recorded weights, these stops, product column, refit", {
  d <- es_data()
  fm <- stats::lm(M ~ X + C, d)
  ex <- es_single(fm, stats::lm(Y ~ X + M + C + XM + poly(XM, 3)[, 2:3], d), d)
  expect_match(es_message(es_plug(ex)), a2, fixed = TRUE)
  expect_match(es_message(es_plug(ex, hold_at = "x_ref")), "was renamed")
  # An edited coefficient would fail the refit check.
  ex <- es_single(fm, stats::lm(Y ~ X + M + C + I(XM^2), d), d, record = FALSE)
  ex@estimates["y_C"] <- 9
  expect_match(es_message(es_plug(ex)), a2, fixed = TRUE)
  expect_match(es_message(pmed_probability_sensitivity(ex)), a2, fixed = TRUE)
  attr(ex, "probmed_equations") <- list(y = list(weighted = TRUE, weights = c(1, 2)))
  expect_match(es_message(es_plug(ex)), "fitted with weights")
  expect_match(es_message(pmed_probability_sensitivity(ex)), "fitted with weights")
  par <- es_parallel("0 + arm", "armtrt", d, covariates = "XM")
  expect_match(es_message(es_plug(par)), a5, fixed = TRUE)
  attr(par, "probmed_equations")$y$weighted <- TRUE
  expect_match(es_message(es_plug(par)), "fitted with weights")
})

test_that("the record of the installed medfit is read in the same way", {
  skip_if_not("equations" %in% names(medfit::MediationData@properties),
              "this medfit does not record how each model was fitted")
  d <- es_data()
  single <- function(fm, fy) {
    medfit::extract_mediation(fm, model_y = fy, treatment = "X", mediator = "M", data = d)
  }
  par <- function(rhs, treatment, resp = "M", ...) {
    f <- function(y, x) stats::lm(stats::as.formula(paste(y, "~", x)), d, ...)
    medfit::extract_mediation(f(resp, rhs), model_y = stats::lm(stats::as.formula(paste("Y ~ M + M2 +",
                                sub("^0 [+] ", "", rhs))), d, ...),
                              treatment = treatment, mediator = c("M", "M2"), mediator_models = list(f("M2", rhs)),
                              structure = "parallel", data = d)
  }
  expect_match(es_message(es_plug(single(
    stats::glm(M ~ X, data = d),
    stats::glm(Yb ~ X + M + G, stats::binomial(), d, contrasts = list(G = "contr.sum"))
  ))), a1, fixed = TRUE)
  expect_match(es_message(es_plug(single(stats::lm(M ~ X, d), stats::lm(Y ~ X + M + poly(XM, 2), d)))), a2,
               fixed = TRUE)
  expect_match(es_message(es_plug(single(stats::lm(exp(M) ~ X + poly(C, 2), d), stats::lm(Y ~ X + M, d)))),
               if (medfit_stops_first()) medfit_response_stop else a3, fixed = TRUE)
  expect_match(es_message(es_plug(par("X + poly(C, 2)", "X", "exp(M)"))),
               if (medfit_stops_first()) medfit_response_stop else a3, fixed = TRUE)
  for (k in list("contr.sum", stats::contr.sum)) {
    expect_match(es_message(es_plug(par("num + poly(C, 2)", "num1", contrasts = list(num = k)))), a4, fixed = TRUE)
  }
  for (a in list(c("arm", "armtrt"), c("L", "LTRUE"), c("factor(X)", "factor(X)1"))) {
    expect_match(es_message(es_plug(par(paste("0 +", a[1]), a[2]))), a5, fixed = TRUE)
    expect_identical(es_message(es_plug(par(paste("0 + site +", a[1]), a[2]))), "no error")
  }
})

test_that("mediator models that compare the treatment with different arms stop", {
  set.seed(3)
  arm <- factor(rep(c("A", "B", "C"), 40))
  M1 <- (arm == "B") + stats::rnorm(120)
  M2 <- (arm == "B") + 4 * (arm == "C") + stats::rnorm(120)
  d <- data.frame(arm, M1, M2, Y = M1 + M2 + stats::rnorm(120))
  extract <- function(one, two) {
    medfit::extract_mediation(stats::lm(M1 ~ arm, d, contrasts = list(arm = one)), model_y = stats::lm(Y ~ arm + M1 + M2, d),
                              treatment = "armB", mediator = c("M1", "M2"), structure = "parallel", data = d,
                              mediator_models = list(stats::lm(M2 ~ arm, d, contrasts = list(arm = two))))
  }
  base_c <- stats::contr.treatment(c("A", "B", "C"), base = 3)
  skip_if(is.null(.coded_column("armB", .equation_record(extract("contr.treatment", "contr.treatment"))$m1, d)$coding),
          "this medfit does not record contrasts")
  for (two in list("contr.SAS", base_c)) for (m in c("plugin", "parametric_bootstrap")) {
    expect_error(suppressWarnings(pmed(extract("contr.treatment", two), method = m, n_boot = 5)), "different reference")
  }
  # The same pair in both, in any notation.
  for (pair in list(list("contr.treatment", stats::contr.treatment(c("A", "B", "C"))), list("contr.SAS", base_c))) {
    expect_no_error(suppressWarnings(pmed(extract(pair[[1]], pair[[2]]), method = "plugin")))
  }
})
