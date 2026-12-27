# Non-additive terms whose coefficient names do not parse as R code (GitHub #233).
# Spec: tasks/SPEC-233-nonadditive-extract-terms-2026-12-23.md
# A stop test matches both "Unsupported term(s)" and the label: "cannot rebuild the model column",
# an earlier stop of some methods, names the label too.

nt_data <- function(n = 600) {
  set.seed(4)
  lev <- function(l) factor(sample(l, n, TRUE), levels = l)
  d <- data.frame(X = rep(0:1, n / 2), C = stats::rnorm(n), N = sample(0:2, n, TRUE),
                  dose = stats::runif(n, 1, 3), L = sample(c(TRUE, FALSE), n, TRUE))
  d$G <- lev(c("a", "b", "c"))
  d$K <- lev(c("p", ":X", "1:M"))
  d$K2 <- factor(d$K, labels = c("p", "u", "v"))
  d$J <- lev(c("a:X", "a"))
  d$J2 <- lev(c("a", "a:X"))
  d$H <- lev(c("z", "X", "M"))
  d$P <- lev(c("p", "a(b"))
  d$Q <- lev(c("a(b", "c(d"))
  d$arm <- lev(c("p", "B", "C"))
  d$armB <- as.numeric(d$arm == "B")
  d$armC <- as.numeric(d$arm == "C")
  d$hy <- lev(c("lo", "hi-dose"))
  d$o <- factor(d$N, ordered = TRUE)
  d$dose.L <- d$X
  d$M <- 0.5 * d$X + 0.3 * d$C + stats::rnorm(n)
  d$Y <- 0.5 * d$M + 0.2 * d$X + stats::rnorm(n)
  d$M1 <- exp(d$M / 3)
  d$B <- stats::rbinom(n, 1, stats::plogis(d$Y))
  d$R <- nt_rec(d$N)
  d
}

# Factors made by the user's own function: probmed cannot rebuild them.
nt_rec <- function(z) factor(ifelse(z == 1, "q:X", "p"), levels = c("p", "q:X"))
nt_mk <- function(p) factor(as.character(p), levels = c("p", "a(b"))
nt_q <- function(z) factor(ifelse(z > 0, "c(d", "a(b"))

nt_fm <- M ~ X + C
nt_fy <- Y ~ X + M + C

nt_ex <- function(fm = nt_fm, fy = nt_fy, tx = "X", med = "M", drop_data = FALSE, binary = FALSE) {
  d <- nt_data()
  fit_y <- if (binary) stats::glm(stats::update(fy, B ~ .), stats::binomial(), d) else stats::lm(fy, d)
  ex <- medfit::extract_mediation(stats::lm(fm, d), model_y = fit_y, treatment = tx, mediator = med,
                                  data = d)
  if (drop_data) ex@data <- NULL
  ex
}

nt_run <- function(ex, method = "plugin", seed = 1) {
  suppressWarnings(pmed(ex, method = method, n_boot = 20, seed = seed))
}

nt_formula <- function(fm = nt_fm, fy = nt_fy, tx = "X", method = "plugin", data = nt_data()) {
  suppressWarnings(pmed(fy, formula_m = fm, data = data, treatment = tx, mediator = "M",
                        method = method, n_boot = 20, seed = 1))
}

nt_message <- function(expr) {
  tryCatch({
    expr
    "no error"
  }, error = function(e) conditionMessage(e))
}

expect_unsupported <- function(expr, label, info = NULL) {
  msg <- nt_message(expr)
  expect_match(msg, "Unsupported term(s)", fixed = TRUE, info = info)
  expect_match(msg, paste0("`", label, "`"), fixed = TRUE, info = info)
}

expect_runs <- function(expr, info = NULL) expect_identical(nt_message(expr), "no error", info = info)

nt_methods <- c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco", "model_bootstrap")

nt_cases <- list(
  list(M ~ X * poly(C, 2), nt_fy, "X:poly(C, 2)1"),
  list(M ~ X * factor(G), nt_fy, "X:factor(G)b"),
  list(nt_fm, Y ~ X + M * poly(C, 2), "M:poly(C, 2)1"),
  list(nt_fm, Y ~ X + M * factor(G), "M:factor(G)b"),
  list(nt_fm, Y ~ X + M + I(M > 0), "I(M > 0)TRUE"),
  list(nt_fm, Y ~ X * factor(G) + M, "X:factor(G)b")
)

# ---- A. Stops that were missing ----------------------------------------------------------------

test_that("a non-additive term stops under every method, for a Gaussian and a binary outcome", {
  for (case in nt_cases) for (binary in c(FALSE, TRUE)) {
    ex <- nt_ex(case[[1L]], case[[2L]], binary = binary)
    for (method in nt_methods) {
      expect_unsupported(nt_run(ex, method), case[[3L]], info = paste(case[[3L]], binary, method))
    }
  }
})

test_that("pmed_probability_sensitivity() stops on the same terms", {
  for (case in nt_cases) {
    expect_unsupported(suppressWarnings(pmed_probability_sensitivity(nt_ex(case[[1L]], case[[2L]]))),
                       case[[3L]], info = case[[3L]])
  }
})

test_that("other transformed covariates, a reversed and a three-way interaction stop", {
  cases <- list(
    list(M ~ X * cut(C, 3, labels = c("lo", "mid", "hi")),
         "X:cut(C, 3, labels = c(\"lo\", \"mid\", \"hi\"))mid"),
    list(M ~ X * splines::ns(C, 3), "X:splines::ns(C, 3)1"),
    list(M ~ X * stats::poly(C, 2), "X:stats::poly(C, 2)1"),
    list(M ~ X * base::factor(G), "X:base::factor(G)b"),
    list(M ~ X * I(C > 0), "X:I(C > 0)TRUE"),
    list(M ~ factor(G) * X, "factor(G)b:X"),
    list(M ~ X * C * factor(G), "X:C:factor(G)b")
  )
  for (case in cases) expect_unsupported(nt_run(nt_ex(case[[1L]])), case[[2L]], info = case[[2L]])
})

test_that("a second term beside `X:M` stops with the message of the interaction path", {
  wording <- "exactly one treatment-by-mediator term"
  outcome <- nt_ex(nt_fm, Y ~ X * M + X:poly(C, 2) + poly(C, 2))
  expect_unsupported(nt_run(outcome), "X:poly(C, 2)1")
  expect_match(nt_message(nt_run(outcome)), wording, fixed = TRUE)
  mediator <- nt_ex(M ~ X * poly(C, 2), Y ~ X * M + C)
  expect_unsupported(nt_run(mediator), "X:poly(C, 2)1")
  expect_match(nt_message(nt_run(mediator)), wording, fixed = TRUE)
  expect_runs(nt_run(nt_ex(nt_fm, Y ~ X * M + C)))
  expect_runs(nt_run(nt_ex(nt_fm, Y ~ X + M + M:X + C)))
})

test_that("a level that holds `:X` or `:M` is not an interaction", {
  for (fm in list(M ~ X + K, M ~ X + K * C, M ~ X + K * L)) {
    expect_runs(nt_run(nt_ex(fm)), info = deparse(fm))
  }
  expect_runs(nt_run(nt_ex(nt_fm, Y ~ X + M + K)))
  expect_runs(nt_formula(M ~ X + K, Y ~ X + M + K))
  expect_runs(nt_formula(M ~ X + K * C, Y ~ X + M + K * C))
})

test_that("both messages say what is allowed and how to fix a factor level", {
  advice <- c("Covariates may be transformed or interact with each other",
              "If a listed term is only a factor level, rename the level")
  for (ex in list(nt_ex(M ~ X * factor(G)), nt_ex(M ~ X * factor(G), Y ~ X * M + C))) {
    for (text in advice) expect_match(nt_message(nt_run(ex)), text, fixed = TRUE)
  }
})

# ---- B. How labels are read ---------------------------------------------------------------------

test_that("two readings of one label stop, and a level that cannot be a term does not", {
  # `Ja:X` is the level `a:X`, or the level `a` in an interaction with `X`.
  expect_unsupported(nt_run(nt_ex(M ~ J * X)), "Ja:X")
  expect_runs(nt_run(nt_ex(M ~ X + J)))
  expect_unsupported(nt_run(nt_ex(M ~ X + J2)), "J2a:X")
  expect_runs(nt_run(nt_ex(M ~ X + H, Y ~ X + M + H)))
})

test_that("a term of the treatment's factor stops, but its other levels do not", {
  armB <- function(...) nt_ex(..., tx = "armB")
  # Without the dummy column `armB` in the data the treatment is known by its level only.
  expect_unsupported(nt_run(armB(M ~ arm * factor(N), Y ~ arm + M + C)), "armB:factor(N)1")
  expect_unsupported(nt_run(armB(M ~ arm * factor(N), Y ~ arm + M + C)), "armC:factor(N)1")
  expect_runs(nt_run(armB(M ~ arm + C, Y ~ arm + M + C, drop_data = TRUE)))
  expect_runs(nt_run(nt_ex(M ~ factor(arm) + C, Y ~ factor(arm) + M + C, tx = "factor(arm)B",
                           drop_data = TRUE)))
})

test_that("the formula interface stops on a term of the treatment's factor", {
  expect_unsupported(nt_formula(M ~ arm * C, Y ~ arm + M + C, "armB"), "armC:C")
  expect_unsupported(nt_formula(M ~ arm * factor(N), Y ~ arm + M + C, "armB"), "armC:factor(N)1")
  # medfit 0.29.0 stops first here, because the M model has a column with the treatment's name
  expect_match(nt_message(nt_formula(M ~ arm * C, Y ~ armB + M + C, "armB")),
               "Unsupported term\\(s\\).*`armC:C`|covariate column named `armB`")
  expect_runs(nt_formula(M ~ arm + C, Y ~ arm + M + C, "armB"))
})

test_that("a copied saved design does not hide a term", {
  ex <- nt_ex(M ~ X * factor(G))
  attr(ex, "probmed_design") <- attr(nt_formula()@source_extract, "probmed_design", exact = TRUE)
  ex@data <- NULL
  expect_unsupported(nt_run(ex), "X:factor(G)b")
})

test_that("the variable behind a transformed treatment or mediator counts", {
  dose <- function(...) nt_ex(..., tx = "log(dose)")
  expect_unsupported(nt_run(dose(M ~ log(dose) * C, Y ~ log(dose) + M + C)), "log(dose):C")
  expect_unsupported(nt_run(dose(M ~ log(dose) + dose, Y ~ log(dose) + M)), "dose")
  for (drop_data in c(FALSE, TRUE)) {
    expect_unsupported(nt_run(nt_ex(log(M1) ~ X + C, Y ~ X + log(M1) + M1 + C, med = "log(M1)",
                                    drop_data = drop_data)), "M1", info = paste("no data:", drop_data))
  }
  expect_runs(nt_run(nt_ex(log(M1) ~ X + C, Y ~ X + log(M1) + C, med = "log(M1)", drop_data = TRUE)))
})

test_that("labels are read from their text when the extract stores no data", {
  bare <- function(...) nt_run(nt_ex(..., drop_data = TRUE))
  expect_unsupported(bare(M ~ hy * C, Y ~ hy + M + C, tx = "hyhi-dose"), "hyhi-dose:C")
  expect_unsupported(bare(M ~ C + C:hy + hy, Y ~ hy + M + C, tx = "hyhi-dose"), "C:hyhi-dose")
  expect_unsupported(bare(M ~ o + C, Y ~ o + M + C, tx = "o.L"), "o.Q")
  expect_unsupported(bare(M ~ dose.L + dose, Y ~ dose.L + M, tx = "dose.L"), "dose")
  expect_runs(nt_run(nt_ex(M ~ dose.L + dose, Y ~ dose.L + M, tx = "dose.L")))
  # `hyhi-dose` is not R code, and only the middle of this label names the treatment.
  expect_unsupported(bare(M ~ Q + hy + C + Q:hy:C, Y ~ hy + M + C, tx = "hyhi-dose"), "Qa(b:hyhi-dose:C")
  # Only the middle of `Qc(d:M:C` names the mediator.
  expect_unsupported(bare(nt_fm, Y ~ X + Q + M + C + Q:M:C), "Qc(d:M:C")
})

test_that("a level that is not R code does not hide an interaction", {
  for (fy in list(Y ~ X + P * M + C, Y ~ X + nt_mk(P) * M + C)) for (drop_data in c(FALSE, TRUE)) {
    label <- if (grepl("nt_mk", deparse(fy))) "nt_mk(P)a(b:M" else "Pa(b:M"
    expect_unsupported(nt_run(nt_ex(nt_fm, fy, drop_data = drop_data)), label,
                       info = paste(label, drop_data))
  }
  for (drop_data in c(FALSE, TRUE)) {
    expect_runs(nt_run(nt_ex(M ~ X + P, Y ~ X + M + P, drop_data = drop_data)))
    expect_runs(nt_run(nt_ex(M ~ X + nt_mk(P), nt_fy, drop_data = drop_data)))
  }
})

test_that("an open bracket in every level does not hide a transformed treatment or mediator", {
  # No level closes its bracket, so the label is one unreadable component.
  terms <- c("I(M^2)", "exp(M)", "I(X * C)", "stats::poly(M, 2)", "base::I(M^2)",
             "I(M > 0 & C %in% 1:3)", "nt_q(C):I(M^2)")
  for (term in terms) {
    fy <- stats::as.formula(paste("Y ~ X + M + C + nt_q(N):", term))
    msg <- nt_message(nt_run(nt_ex(nt_fm, fy)))
    expect_match(msg, "Unsupported term(s): `nt_q(N)a(b:", fixed = TRUE, info = term)
  }
  stored <- Y ~ X + M + C + Q:I(M^2)
  expect_unsupported(nt_run(nt_ex(nt_fm, stored, drop_data = TRUE)), "Qa(b:I(M^2)")
  expect_unsupported(nt_run(nt_ex(nt_fm, stored)), "Qa(b:I(M^2)")
  expect_unsupported(nt_run(nt_ex(M ~ X + C + nt_q(N):I(X * C))), "nt_q(N)a(b:I(X * C)")
  additive <- list(M ~ X + nt_q(N) * C, M ~ X + nt_q(N) * poly(C, 2), M ~ X + Q * C,
                   M ~ X + Q * I(N %in% 1:3))
  for (fm in additive) {
    for (drop_data in c(FALSE, TRUE)) {
      expect_runs(nt_run(nt_ex(fm, drop_data = drop_data)), info = paste(deparse(fm), drop_data))
    }
  }
})

test_that("a column named like a level of an unrelated factor is not that level", {
  # `m1` is also how level `1` of `m` would be written, and `x2` level `2` of `x`.
  d <- nt_data()
  d$m <- factor(rep(1:3, length.out = nrow(d)))
  d$x <- as.character(d$m)
  d$m1 <- d$M
  d$x1 <- d$X
  d$m2 <- d$C
  d$x2 <- cos(seq_len(nrow(d)))
  ext <- function(fm, fy, tx) {
    medfit::extract_mediation(stats::lm(fm, d), model_y = stats::lm(fy, d), treatment = tx,
                              mediator = "m1", data = d)
  }
  run <- function(fm, fy, tx) {
    ex <- ext(fm, fy, tx)
    fml <- suppressWarnings(pmed(fy, formula_m = fm, data = d, treatment = tx, mediator = "m1",
                                 method = "plugin", seed = 1))
    expect_equal(suppressWarnings(nt_run(ex))@estimate, fml@estimate, tolerance = 1e-12)
  }
  expect_runs(run(m1 ~ X + m2, Y ~ X + m1 + m2, "X"))
  expect_runs(run(m1 ~ X + m * C, Y ~ X + m1 + m, "X"))
  expect_runs(run(m1 ~ x1 + x2 * C, Y ~ x1 + m1 + C, "x1"))
  expect_unsupported(nt_run(ext(m1 ~ X + poly(m2, 2), Y ~ X + m2 + m1 * poly(m2, 2), "X")),
                     "m1:poly(m2, 2)1")
  # A numeric variable behind a stored column always counts.
  num <- data.frame(Z = c(0, 0, 1, 1), C = 1:4)
  num[["I(Z * C)"]] <- num$Z * num$C
  expect_setequal(setdiff(.own_label_vars("I(Z * C)", num), "I(Z * C)"), c("Z", "C"))
  # The dummy column `armB` is level `B` of `arm`.
  expect_unsupported(nt_run(nt_ex(M ~ armB + C + factor(arm):C, Y ~ armB + M + C, tx = "armB")),
                     "C:factor(arm)B")
})

test_that("the accepted stops of valid models and their fixes are pinned", {
  arm_y <- Y ~ armB + M + C
  expect_unsupported(nt_run(nt_ex(M ~ armB + I(arm == "C") + C, arm_y, tx = "armB")), "I(arm == \"C\")TRUE")
  expect_unsupported(nt_run(nt_ex(M ~ armB + armC * C, arm_y, tx = "armB")), "armC:C")
  expect_runs(nt_run(nt_ex(M ~ armB + armC + C, arm_y, tx = "armB")))
  expect_unsupported(nt_run(nt_ex(M ~ X + nt_rec(N))), "nt_rec(N)q:X")
  expect_unsupported(nt_formula(M ~ X + nt_rec(N)), "nt_rec(N)q:X")
  expect_runs(nt_run(nt_ex(M ~ X + R)))
  expect_runs(nt_formula(M ~ X + R))
  expect_unsupported(nt_run(nt_ex(M ~ X + K * poly(C, 2))), "K:X:poly(C, 2)1")
  expect_runs(nt_run(nt_ex(M ~ X + K2 * poly(C, 2))))
  # The refit cannot rebuild these columns, so nothing tells the level from an interaction.
  for (fm in list(M ~ X + K * I(C / sd(C)), M ~ X + factor(K), M ~ X + K + poly(C, 2))) {
    expect_match(nt_message(nt_run(nt_ex(fm))), "could not refit the model to tell", fixed = TRUE)
    expect_runs(nt_formula(fm), info = deparse(fm))
    expect_runs(nt_run(nt_formula(fm)@source_extract), info = paste(deparse(fm), "fed back"))
  }
})

test_that("earlier stops keep their own message", {
  expect_match(nt_message(nt_run(nt_ex(M ~ X * factor(G), binary = TRUE, drop_data = TRUE))),
               "needs the source data to standardize", fixed = TRUE)
  binary <- nt_message(pmed_probability_sensitivity(nt_ex(M ~ X * factor(G), binary = TRUE)))
  expect_no_match(binary, "Unsupported term|no error")
  xm <- nt_message(pmed_probability_sensitivity(nt_ex(M ~ X * factor(G), Y ~ X * M + C)))
  expect_no_match(xm, "Unsupported term|no error")
})

# ---- C. No side effects -------------------------------------------------------------------------

test_that("additive models run as extracts, as formulas and fed back in", {
  rhs <- c("C", "poly(C, 2)", "factor(N)", "G * C", "H", "factor(H) * C", "K", "o",
           "splines::ns(C, 3)", "J")
  for (term in rhs) {
    fm <- stats::as.formula(paste("M ~ X +", term))
    fy <- stats::as.formula(paste("Y ~ X + M +", term))
    expect_runs(nt_run(nt_ex(fm, fy)), info = term)
    res <- nt_formula(fm, fy)
    expect_runs(nt_run(res@source_extract), info = paste(term, "fed back"))
  }
  res <- nt_formula(nt_fm, Y ~ X * M + factor(N))
  expect_runs(nt_run(res@source_extract))
})

test_that("the check does not change a result", {
  ex <- nt_ex(M ~ X + G + C, Y ~ X + M + G + C)
  values <- function() {
    lapply(nt_methods, function(method) {
      lapply(list(nt_run(ex, method), nt_formula(M ~ X + G + C, Y ~ X + M + G + C, method = method)),
             function(r) list(r@estimate, r@boot_estimates, r@ci_lower, r@ci_upper, r@ie_estimate))
    })
  }
  checked <- values()
  testthat::local_mocked_bindings(.offending_columns = function(extract, labels) character(0))
  expect_identical(checked, values())
})

test_that("a stop on a term that draws random numbers leaves the stream alone", {
  cases <- list(
    mediator = list(M ~ X * I(C + stats::rnorm(600)), nt_fy),
    outcome = list(nt_fm, Y ~ X + M * I(C + stats::rnorm(600))),
    level = list(M ~ X + K * I(C + stats::rnorm(600)) + poly(C, 2), nt_fy),
    xm_mediator = list(M ~ X * I(C + stats::rnorm(600)), Y ~ X * M + C),
    xm_outcome = list(nt_fm, Y ~ X * M + X:I(C + stats::rnorm(600)))
  )
  for (nm in names(cases)) {
    ex <- nt_ex(cases[[nm]][[1L]], cases[[nm]][[2L]])
    set.seed(99)
    before <- .Random.seed
    expect_match(nt_message(nt_run(ex, seed = NULL)), "Unsupported term", info = nm)
    expect_identical(.Random.seed, before, info = nm)
  }
})

test_that("a contrast column in an interaction is not read as a factor level", {
  # With `contr.sum`, `G1:X` is column `G1` times `X`, although `G` has a level `1:X`.
  d <- nt_data()
  n <- nrow(d)
  d$G <- factor(rep(c("ref", "1:X"), length.out = n)[order(d$C)], levels = c("ref", "1:X"))
  d$H <- factor(rep(c("ref", "ref", "1:M"), length.out = n), levels = c("ref", "1:M"))
  ext <- function(fm, fy, ...) {
    medfit::extract_mediation(stats::lm(fm, d, ...), model_y = stats::lm(fy, d), treatment = "X",
                              mediator = "M", data = d)
  }
  ex <- ext(M ~ G * X, Y ~ X + M, contrasts = list(G = "contr.sum"))
  expect_true(all(c("G1", "G1:X") %in% ex@mediator_predictors))
  for (method in c("plugin", "parametric_bootstrap")) {
    expect_unsupported(suppressWarnings(pmed(ex, method = method, n_boot = 20, seed = 1)), "G1:X")
  }
  ey <- medfit::extract_mediation(stats::lm(M ~ X, d), treatment = "X", mediator = "M", data = d,
                                  model_y = stats::lm(Y ~ X + H * M, d, contrasts = list(H = "contr.sum")))
  expect_unsupported(suppressWarnings(nt_run(ey)), "H1:M")
  # Without the main effect of `G` no column is named `G1`; `poly()` keeps the refit from settling it.
  gx <- stats::lm(M ~ G:X + X + poly(C, 2), d, contrasts = list(G = "contr.sum"))
  gy <- stats::lm(Y ~ G + X + M + poly(C, 2), d)
  ez <- medfit::extract_mediation(gx, model_y = gy, treatment = "X", mediator = "M", data = d)
  expect_false("G1" %in% ez@mediator_predictors)
  expect_unsupported(suppressWarnings(nt_run(ez)), "G1:X")
  expect_unsupported(suppressWarnings(pmed_probability_sensitivity(ez)), "G1:X")
  # An additive extract with that name stops too when the refit cannot run; the formula interface runs.
  add <- ext(M ~ X + G + poly(C, 2), Y ~ X + M + C)
  expect_error(suppressWarnings(nt_run(add)), "could not refit the model to tell")
  expect_runs(pmed(Y ~ X + M + C, formula_m = M ~ X + G + poly(C, 2), data = d, treatment = "X",
                   mediator = "M", method = "plugin"))
  # The same factors in additive models run.
  for (fm in list(M ~ X + G, M ~ X + G * C, M ~ X + C * G, M ~ X + G + H)) {
    expect_runs(suppressWarnings(nt_run(ext(fm, Y ~ X + M + C))))
  }
})

test_that("a logical covariate whose name starts the mediator's name is not behind it", {
  d <- nt_data()
  d$eligible <- rep(c(TRUE, TRUE, FALSE), length.out = nrow(d))
  d$eligibleTRUE <- d$M
  fy <- Y ~ X + eligibleTRUE + as.numeric(eligible)
  expect_runs(suppressWarnings(pmed(fy, formula_m = eligibleTRUE ~ X, data = d, treatment = "X",
                                    mediator = "eligibleTRUE", method = "plugin", seed = 1)))
  # A real dummy column of a logical variable still counts.
  own <- data.frame(b = c(TRUE, FALSE, TRUE, FALSE), bTRUE = c(1, 0, 1, 0))
  expect_true("b" %in% .own_label_vars("bTRUE", own))
})

test_that("a missing value in a dummy column does not separate it from its factor", {
  d <- nt_data()
  d$armB <- as.numeric(d$arm == "B")
  d$armB[2] <- NA
  run <- function(fm) {
    suppressWarnings(pmed(Y ~ arm + M + C, formula_m = fm, data = d, treatment = "armB", mediator = "M",
                          method = "plugin", seed = 1))
  }
  expect_unsupported(run(M ~ arm + C + factor(arm):C), "C:factor(arm)B")
  expect_unsupported(run(M ~ arm + C + I(arm == "B"):C), "C:I(arm == \"B\")TRUE")
  expect_runs(run(M ~ arm + C))
})
