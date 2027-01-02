# Several mediators: which residual covariance pmed() uses, and what it says (tasks/SPEC-0.14.0-2027-01-01.md).

mc_data <- function(n = 120, r = 0.5, k = 3, a = 1, b = 0.5, seed = 1) {
  set.seed(seed)
  X <- rep(0:1, length.out = n)
  C <- matrix(stats::rnorm(n * 2), n, dimnames = list(NULL, c("C1", "C2")))
  R <- matrix(r, k, k)
  diag(R) <- 1
  M <- a * X + 0.4 * C[, 1] + matrix(stats::rnorm(n * k), n) %*% chol(R)
  colnames(M) <- paste0("M", seq_len(k))
  data.frame(X, C, M, Y = b * rowSums(M) + 0.2 * X + 0.3 * C[, 2] + stats::rnorm(n))
}

# `own`: other covariates for each mediator, which least squares does not reproduce when a covariance is estimated.
mc_model <- function(k = 3, lines = NULL, own = FALSE) {
  m <- paste0("M", seq_len(k))
  rhs <- if (own) c("X + C1", "X + C1 + C2", "X + C1")[seq_len(k)] else rep("X + C1", k)
  paste(c(paste(m, "~", rhs), paste("Y ~ X + C2 +", paste(m, collapse = " + ")), lines), collapse = "\n")
}

mc_sem <- function(d, model, k = 3, ..., standardized = FALSE) {
  # lavaan prints a note for columns with an SD of 1.
  f <- suppressMessages(suppressWarnings(lavaan::sem(model, d, ...)))
  ex <- suppressWarnings(suppressMessages(medfit::extract_mediation(
    f, treatment = "X", mediator = paste0("M", seq_len(k)), outcome = "Y", structure = "parallel", standardized = standardized
  )))
  list(fit = f, ex = ex)
}

mc_skip <- function() {
  skip_if_not_installed("lavaan")
  skip_if_not("residual_cov" %in% names(medfit::ParallelMediationData@properties), "this medfit records no residual covariance")
  skip_if(is.null(mc_sem(mc_data(k = 2), mc_model(2), 2)$ex@residual_cov), "this medfit records no residual covariance of an SEM")
}

# P_med that lavaan's own estimates imply.
mc_implied <- function(f, k = 3, x = 1) {
  m <- paste0("M", seq_len(k))
  pe <- lavaan::parameterEstimates(f)
  at <- function(l, o, r) {
    v <- pe$est[pe$op == o & ((pe$lhs == l & pe$rhs == r) | (o == "~~" & pe$lhs == r & pe$rhs == l))]
    if (length(v)) v[1L] else 0
  }
  a <- vapply(m, at, 0, "~", "X")
  b <- vapply(m, function(j) at("Y", "~", j), 0)
  S <- outer(m, m, Vectorize(function(i, j) at(i, "~~", j)))
  stats::pnorm(x * sum(a * b) / sqrt(2 * (drop(b %*% S %*% b) + at("Y", "~~", "Y"))))
}

mc_warnings <- function(expr) {
  out <- list()
  withCallingHandlers(expr, warning = function(w) {
    out[[length(out) + 1L]] <<- w
    invokeRestart("muffleWarning")
  })
  out
}
mc_quiet <- function(...) suppressWarnings(pmed(...))
mc_has <- function(w, class) vapply(w, inherits, NA, class)
mc_all <- c("M1 ~~ M2", "M1 ~~ M3", "M2 ~~ M3")
mc_mix <- c("M1 ~~ 0*M2", "M1 ~~ M3", "M2 ~~ M3")

test_that("with every pair stated, P_med is that of lavaan's estimates", {
  mc_skip()
  d <- mc_data()
  miss <- d
  miss$M1[1:12] <- NA
  d4 <- mc_data(k = 4, n = 160)
  every4 <- apply(utils::combn(paste0("M", 1:4), 2L), 2L, paste, collapse = " ~~ ")
  cases <- list(
    own = list(d, mc_model(lines = mc_all, own = TRUE)),
    reversed = list(d, mc_model(lines = c("M2 ~~ M1", "M3 ~~ M1", "M3 ~~ M2"), own = TRUE)),
    labeled = list(d, mc_model(lines = c("M1 ~~ r*M2", "M1 ~~ M3", "M2 ~~ M3"), own = TRUE)),
    mixed = list(d, mc_model(lines = mc_mix)),
    fixed = list(d, mc_model(lines = c("M1 ~~ 0.3*M2", "M1 ~~ M3", "M2 ~~ M3"))),
    equal = list(d, paste(c("M1 ~ e*X + C1\nM2 ~ e*X + C1\nM3 ~ X + C1\nY ~ X + C2 + M1 + M2 + M3", mc_all), collapse = "\n")),
    fiml = list(miss, mc_model(lines = mc_all), missing = "fiml", fixed.x = FALSE),
    gls = list(d, mc_model(lines = mc_all, own = TRUE), estimator = "GLS"),
    four = list(d4, sub("Y ~", "M4 ~ X + C1\nY ~ M4 +", paste(mc_model(), paste(sub("M1 ~~ M2", "M1 ~~ 0*M2", every4), collapse = "\n"), sep = "\n")))
  )
  for (i in names(cases)) {
    case <- cases[[i]]
    k <- if (i == "four") 4 else 3
    s <- do.call(mc_sem, c(case[1:2], k = k, case[-(1:2)]))
    res <- mc_quiet(s$ex, method = "plugin")
    expect_equal(res@estimate, mc_implied(s$fit, k), tolerance = 1e-8, info = i)
    expect_identical(res@diagnostics$parallel$residual_covariance, "model", info = i)
  }
  # Equal covariates: least squares gives the same, and today's calculation stays.
  s <- mc_sem(d, mc_model(lines = mc_all))
  res <- mc_quiet(s$ex, method = "plugin")
  expect_identical(res@estimate, .pmed_parallel_closed(s$ex@a_paths, s$ex@b_paths, s$ex@sigma_mediators, s$ex@sigma_y, 1,
                                                       .parallel_covariance(s$ex)$r))
  expect_equal(res@estimate, mc_implied(s$fit), tolerance = 1e-6)
})

test_that("each draw uses the matrix of the fit and the correlation of the estimate", {
  mc_skip()
  for (lines in list(mc_all, mc_mix)) {
    s <- mc_sem(mc_data(), mc_model(lines = lines, own = TRUE))
    w <- mc_warnings(res <- pmed(s$ex, n_boot = 30, seed = 4))
    nm <- c(paste0("a", 1:3), paste0("b", 1:3))
    set.seed(4)
    th <- .draw_coefs(30, s$ex@estimates[nm], s$ex@vcov[nm, nm])
    p <- s$ex@residual_cov$pairs
    R <- diag(3)
    R[cbind(match(p$m1, s$ex@mediators), match(p$m2, s$ex@mediators))] <- p$correlation
    R <- R + t(R) - diag(3)
    want <- vapply(1:30, function(i) .pmed_parallel_closed(th[i, 1:3], th[i, 4:6], s$ex@sigma_mediators, s$ex@sigma_y, 1, R), 0)
    expect_equal(res@boot_estimates, want, tolerance = 1e-12)
    expect_identical(sum(mc_has(w, "probmed_fixed_residual_sd")), 1L)
    expect_identical(res@diagnostics$parallel$draw_matrix, "extract")
  }
})

test_that("a pair left out, and no 0 stated: every pair comes from the data", {
  mc_skip()
  d <- mc_data()
  from_data <- function(ex) {
    fits <- lapply(seq_along(ex@mediators), function(j) {
      stats::lm(stats::reformulate(setdiff(ex@mediator_predictors[[j]], "(Intercept)"), ex@mediators[j]), d)
    })
    .pmed_parallel_closed(ex@a_paths, ex@b_paths, ex@sigma_mediators, ex@sigma_y, 1, stats::cor(vapply(fits, stats::resid, d$X + 0)))
  }
  # One line of three, and none: never the fitted 0 or the constrained estimate beside values of the data.
  for (lines in list("M1 ~~ M2", NULL)) {
    s <- mc_sem(d, mc_model(lines = lines, own = TRUE))
    res <- mc_quiet(s$ex, method = "plugin")
    expect_equal(res@estimate, from_data(s$ex), tolerance = 2e-3)
    expect_gt(abs(res@estimate - mc_implied(s$fit)), 0.01)
    expect_identical(res@diagnostics$parallel$residual_covariance, "data")
    expect_output(print(res), "The model does not state every pair", fixed = TRUE)
    # Where least squares reproduces the fit, its own correlation, with the shared degrees of freedom as divisor.
    own <- .parallel_covariance(s$ex)
    expect_identical(own$ok, is.null(lines))
    used <- .model_covariance(s$ex, own)$r
    want <- if (own$ok) own$r[upper.tri(own$r)] else s$ex@residual_cov$pairs$sample_correlation
    expect_equal(used[upper.tri(used)], want, tolerance = 1e-12)
  }
  # FIML has no correlation in the data: lavaan's values for all, and a warning that names the lines.
  d$M1[1:12] <- NA
  s <- mc_sem(d, mc_model(lines = c("M1 ~~ M2", "M1 ~~ M3")), missing = "fiml", fixed.x = FALSE)
  w <- mc_warnings(res <- pmed(s$ex, method = "plugin"))
  expect_equal(res@estimate, mc_implied(s$fit), tolerance = 1e-8)
  hit <- w[mc_has(w, "probmed_unstated_covariance")]
  expect_length(hit, 1L)
  expect_match(conditionMessage(hit[[1L]]), "`M2 ~~ M3`", fixed = TRUE)
  expect_match(conditionMessage(hit[[1L]]), "`M2 ~~ 0*M3`", fixed = TRUE)
  expect_no_match(conditionMessage(hit[[1L]]), "M1 ~~", fixed = TRUE)
})

test_that("a stated 0 or a fixed value with a missing pair stops and names the missing lines", {
  mc_skip()
  d <- mc_data()
  for (lines in list("M1 ~~ 0*M2", "M1 ~~ 0.3*M2", c("M1 ~~ 0*M2", "M1 ~~ M3"))) {
    ex <- mc_sem(d, mc_model(lines = lines))$ex
    for (m in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco")) {
      msg <- conditionMessage(expect_error(pmed(ex, method = m, n_boot = 5), class = "probmed_partial_covariances"))
      expect_match(msg, "M2 ~~ M3", fixed = TRUE)
      expect_identical(grepl("M1 ~~ M3", msg, fixed = TRUE), length(lines) == 1L)
      expect_no_match(msg, "M1 ~~ M2", fixed = TRUE)
    }
  }
  expect_no_error(mc_quiet(mc_sem(d, mc_model(lines = "M1 ~~ M2"))$ex, method = "plugin"))
})

test_that("a stated 0 is questioned for two separate reasons, in one warning", {
  mc_skip()
  class <- "probmed_stated_zero_covariance"
  zero <- "M1 ~~ 0*M2"
  get <- function(d, method = "parametric_bootstrap", ...) {
    w <- mc_warnings(res <- pmed(mc_sem(d, mc_model(2, zero), 2, ...)$ex, method = method, n_boot = 20, seed = 1))
    list(text = vapply(w[mc_has(w, class)], conditionMessage, ""), pd = res@diagnostics$parallel)
  }
  # Both reasons.
  both <- get(mc_data(200, 0.5, 2, b = 1))
  expect_length(both$text, 1L)
  expect_match(both$text, "P_med would be")
  expect_match(both$text, "too narrow")
  expect_lt(both$pd$zero_test_p, 0.05)
  # No effect: P_med stays, the interval does not.
  d <- mc_data(300, 0.5, 2, a = 0)
  d$M1 <- stats::resid(stats::lm(M1 ~ X, d))
  d$M2 <- stats::resid(stats::lm(M2 ~ X, d))
  narrow <- get(d)
  expect_length(narrow$text, 1L)
  expect_no_match(narrow$text, "P_med would be")
  expect_match(narrow$text, "too narrow")
  expect_length(get(d, "plugin")$text, 0L)
  expect_match(get(d, "mbco")$text, "too narrow")
  # Methods whose interval takes the covariance from the data.
  expect_length(get(d, "nonparametric_bootstrap")$text, 0L)
  expect_length(get(d, se = "robust.huber.white")$text, 0L)
  # An interval that is too wide gives no warning.
  wide <- mc_data(300, -0.5, 2, a = 0)
  wide$M1 <- stats::resid(stats::lm(M1 ~ X, wide))
  wide$M2 <- stats::resid(stats::lm(M2 ~ X, wide))
  expect_length(get(wide)$text, 0L)
})

test_that("a shift of P_med that chance explains gives no warning", {
  mc_skip()
  # A residual correlation of exactly `r` in 40 rows with 37 degrees of freedom: the test needs |r| > .322.
  exact <- function(r) {
    d <- mc_data(40, 0, 2, b = 1, seed = 5)
    X <- stats::model.matrix(~ X + C1, d)
    E <- qr.Q(qr(qr.resid(qr(X), as.matrix(d[c("M1", "M2")])))) * sqrt(37)
    M <- E %*% chol(matrix(c(1, r, r, 1), 2))
    d$M1 <- d$X + M[, 1]
    d$M2 <- d$X + M[, 2]
    d$Y <- d$M1 + d$M2 + stats::resid(stats::lm(stats::rnorm(40) ~ X + C1 + C2 + M1 + M2, d))
    ex <- mc_sem(d, mc_model(2, "M1 ~~ 0*M2"), 2)$ex
    w <- mc_warnings(res <- pmed(ex, method = "plugin"))
    pd <- res@diagnostics$parallel
    expect_equal(pd$zero_test_p, stats::pchisq(37 * r^2, 1, lower.tail = FALSE), tolerance = 1e-6)
    expect_gt(abs(pd$estimate_with_residual_correlation - pd$estimate_independent_residuals), 0.01)
    sum(mc_has(w, "probmed_stated_zero_covariance"))
  }
  expect_identical(exact(0.31), 0L)
  expect_identical(exact(0.34), 1L)
})

test_that("the test covers the pairs stated as 0 only, and says what it does not count", {
  mc_skip()
  d <- mc_data(200, 0.5, b = 1)
  s <- mc_sem(d, mc_model(lines = mc_mix))
  w <- mc_warnings(res <- pmed(s$ex, method = "plugin"))
  r <- stats::cor(stats::resid(stats::lm(cbind(M1, M2) ~ X + C1, d)))[1, 2]
  expect_equal(res@diagnostics$parallel$zero_test_p, stats::pchisq(197 * r^2, 1, lower.tail = FALSE), tolerance = 1e-6)
  expect_identical(res@diagnostics$parallel$zero_pairs, "M1 ~~ M2")
  # Logarithms: a p-value near 0 would hide the degrees of freedom.
  expect_equal(log(res@diagnostics$parallel$zero_test_p), stats::pchisq(197 * r^2, 1, lower.tail = FALSE, log.p = TRUE), tolerance = 1e-6)
  hit <- w[mc_has(w, "probmed_stated_zero_covariance")]
  expect_length(hit, 1L)
  expect_match(conditionMessage(hit[[1L]]), "more than chance explains", fixed = TRUE)
  # Robust or clustered standard errors: the test assumes independent rows.
  s <- mc_sem(d, mc_model(lines = mc_mix), se = "robust.huber.white")
  w <- mc_warnings(pmed(s$ex, method = "plugin"))
  text <- conditionMessage(w[mc_has(w, "probmed_stated_zero_covariance")][[1L]])
  expect_no_match(text, "chance", fixed = TRUE)
  expect_match(text, "does not count clusters or weights", fixed = TRUE)
  expect_no_match(text, "wrong", fixed = TRUE)
})

test_that("a stated 0 that the data cannot confirm gives a short warning", {
  mc_skip()
  d <- mc_data(200, k = 2)
  d$M1[1:20] <- NA
  ex <- mc_sem(d, mc_model(2, "M1 ~~ 0*M2"), 2, missing = "fiml", fixed.x = FALSE)$ex
  w <- mc_warnings(res <- pmed(ex, method = "plugin"))
  expect_identical(sum(mc_has(w, "probmed_unchecked_zero_covariance")), 1L)
  expect_false(any(mc_has(w, "probmed_stated_zero_covariance")))
  expect_identical(res@diagnostics$parallel$residual_covariance, "stated_zero")
  # Constraints move the fit, not the check.
  model <- "M1 ~ e*X\nM2 ~ e*X\nY ~ X + M1 + M2\nM1 ~~ 0*M2"
  w <- mc_warnings(pmed(mc_sem(mc_data(200, k = 2, b = 1), model, 2)$ex, method = "plugin"))
  expect_false(any(mc_has(w, "probmed_unchecked_zero_covariance")))
  expect_true(any(mc_has(w, "probmed_stated_zero_covariance")))
})

test_that("the printed result has one line on the residuals, for each source", {
  mc_skip()
  d <- mc_data(k = 2)
  line <- function(ex, method = "plugin") {
    out <- utils::capture.output(print(mc_quiet(ex, method = method)))
    grep("^Mediator residuals:", out, value = TRUE)
  }
  one <- function(lines, ...) mc_sem(d, mc_model(2, lines, own = TRUE), 2, ...)$ex
  expect_identical(line(one("M1 ~~ 0*M2")), "Mediator residuals: uncorrelated, as stated in the model.")
  expect_match(line(one("M1 ~~ M2")), "^Mediator residuals: covariances as in the model \\(largest \\|r\\| = 0[.][0-9]+\\)[.]$")
  expect_match(line(one(NULL)), "^Mediator residuals: correlation from the data \\(largest .*\\)[.] The model does not state every pair[.]$")
  expect_match(line(one(NULL), "mbco"), "^Mediator residuals: taken as uncorrelated")
  fits <- lapply(c("M1", "M2"), function(m) stats::lm(stats::reformulate(c("X", "C1"), m), d))
  ls <- suppressMessages(medfit::extract_mediation(fits[[1L]], model_y = stats::lm(Y ~ X + M1 + M2, d), treatment = "X",
                                                   mediator = c("M1", "M2"), mediator_models = fits[2L], structure = "parallel", data = d))
  expect_match(line(ls), "^Mediator residuals: correlation from the data \\(largest .*\\)[.]$")
})

test_that("standardized extracts with several mediators stop, except for the plug-in, and raw ones run", {
  mc_skip()
  d <- mc_data()
  z <- as.data.frame(scale(d))
  miss <- z
  miss$M1[1:12] <- NA
  equal <- "M1 ~ e*X\nM2 ~ e*X\nM3 ~ X\nY ~ X + M1 + M2 + M3"
  zero3 <- paste0("M", c(1, 1, 2), " ~~ 0*M", c(2, 3, 3))
  lab <- "M1 ~ m_X*X\nM2 ~ X\nM3 ~ X\nY ~ X + y_M1*M1 + M2 + M3\nM1 ~~ v*M1\nM2 ~~ v2*M2\nM3 ~~ v3*M3\nY ~~ vy*Y"
  cases <- list(
    none = list(d, mc_model()), stated = list(d, mc_model(lines = mc_all)), zero = list(d, mc_model(lines = zero3)),
    own = list(d, mc_model(lines = mc_all, own = TRUE)), equal = list(d, paste(c(equal, mc_all), collapse = "\n")),
    labels = list(d, lab), fiml = list(miss, mc_model(lines = mc_all), missing = "fiml", fixed.x = FALSE)
  )
  for (i in names(cases)) {
    std <- do.call(mc_sem, c(cases[[i]], standardized = TRUE))$ex
    for (m in c("parametric_bootstrap", "nonparametric_bootstrap", "mbco")) {
      expect_error(pmed(std, method = m, n_boot = 5), "standardized", info = paste(i, m))
    }
    expect_no_error(mc_quiet(std, method = "plugin"))
  }
  # No raw extract is taken for a standardized one: z scores, missing values, weights, constraints, paths near 0.
  small <- as.data.frame(scale(mc_data(50, a = 0, b = 0, seed = 3)))
  holes <- small
  holes$M2[1:5] <- NA
  d$w <- rep(c(0.5, 1.5), 60)
  raw <- list(
    list(z, mc_model()), list(z, mc_model(lines = mc_all, own = TRUE)), list(miss, mc_model(), missing = "fiml", fixed.x = FALSE),
    list(miss, mc_model(lines = mc_all), missing = "fiml", fixed.x = FALSE), list(z, equal), list(small, mc_model()),
    list(holes, mc_model(), missing = "fiml", fixed.x = FALSE), list(d, mc_model(), sampling.weights = "w")
  )
  for (i in seq_along(raw)) {
    ex <- do.call(mc_sem, raw[[i]])$ex
    expect_no_error(.sem_standardized_stop(ex, "parametric_bootstrap"))
  }
  # Known gap until medfit marks such extracts: nothing but zeros, and columns that have an SD of 1 already.
  hidden <- mc_sem(z, equal, standardized = TRUE)$ex
  expect_no_error(.sem_standardized_stop(hidden, "parametric_bootstrap"))
})

test_that("the call that the message recommends gives the P_med of the standardized extract", {
  mc_skip()
  d <- mc_data()
  model <- mc_model(lines = mc_all, own = TRUE)
  std <- mc_sem(d, model, standardized = TRUE)$ex
  raw <- mc_sem(d, model)$ex
  sd_n <- sqrt(mean((d$X - mean(d$X))^2))
  expect_equal(mc_quiet(raw, method = "plugin", x_ref = 0, x_value = sd_n)@estimate, mc_quiet(std, method = "plugin")@estimate,
               tolerance = 1e-8)
  expect_error(pmed(std), "without `standardized = TRUE`", fixed = TRUE)
})

# --- Review of the code (2027-01-01) ---

test_that("lm() fits get the same notes on a stated 0 as a lavaan model", {
  mc_skip()
  # No effect of the treatment, so P_med stays; the interval is too narrow.
  d <- mc_data(300, 0.5, 2, a = 0)
  d$M1 <- stats::resid(stats::lm(M1 ~ X, d))
  d$M2 <- stats::resid(stats::lm(M2 ~ X, d))
  ls <- function(...) {
    suppressMessages(medfit::extract_mediation(
      stats::lm(M1 ~ X + C1, d), model_y = stats::lm(Y ~ X + C2 + M1 + M2, d), treatment = "X", mediator = c("M1", "M2"),
      mediator_models = list(stats::lm(M2 ~ X + C1, d)), structure = "parallel", data = d, residual_cov = M1 ~~ 0 * M2, ...
    ))
  }
  text <- function(ex) {
    w <- mc_warnings(pmed(ex, n_boot = 20, seed = 1))
    vapply(w[mc_has(w, "probmed_stated_zero_covariance")], conditionMessage, "")
  }
  plain <- text(ls())
  expect_length(plain, 1L)
  expect_match(plain, "too narrow")
  expect_match(plain, "more than chance explains")
  expect_no_match(plain, "clusters or weights")
  expect_true(.ordinary_errors(ls()))
  expect_false(.ordinary_errors(ls(vcov_fun = function(m, ...) stats::vcov(m) * 1.5)))
})

test_that("a latent variable behind several mediators stops, and the message says why", {
  mc_skip()
  d <- mc_data(200, k = 2)
  model <- "F =~ 1*M1 + 1*M2\nF ~~ 0.3*F\nM1 ~ X\nM2 ~ X\nY ~ X + M1 + M2"
  ex <- mc_sem(d, model, 2)$ex
  skip_if_not(any(grepl("latent", ex@residual_cov$pairs$reason)), "this medfit does not name latent variables")
  for (m in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco")) {
    msg <- conditionMessage(expect_error(pmed(ex, method = m, n_boot = 5), class = "probmed_latent_covariance"))
    expect_match(msg, "M1 ~~ M2", fixed = TRUE)
    expect_no_match(msg, "standardized")
  }
})

test_that("an estimated covariance that nearly equals the one of least squares changes no method", {
  mc_skip()
  # A covariate of one mediator, balanced against the treatment: least squares reproduces the paths, but not every digit of r.
  d <- mc_data(120, k = 2)
  d$C1 <- rep(c(-1, -1, 1, 1), 30)
  ex <- mc_sem(d, "M1 ~ X + C1\nM2 ~ X\nY ~ X + M1 + M2\nM1 ~~ M2", 2)$ex
  own <- .parallel_covariance(ex)
  skip_if_not(own$ok, "least squares does not reproduce this fit")
  shifted <- function(by) {
    p <- ex@residual_cov$pairs
    p$covariance <- p$covariance * (p$correlation + by) / p$correlation
    p$correlation <- p$correlation + by
    moved <- ex
    moved@residual_cov$pairs <- p
    moved
  }
  near <- shifted(0.003)
  expect_identical(.model_covariance(near, own), own)
  expect_no_error(mc_quiet(near, method = "nonparametric_bootstrap", n_boot = 10, seed = 1))
  # Tied or held: that bootstrap cannot keep it, and says so.
  expect_error(pmed(shifted(0.1), method = "nonparametric_bootstrap", n_boot = 5), "holds or ties", fixed = TRUE)
  bare <- mc_sem(mc_data(k = 2), mc_model(2, "M1 ~~ M2", own = TRUE), 2)$ex
  bare@data <- NULL
  expect_error(pmed(bare, method = "nonparametric_bootstrap", n_boot = 5), "[Dd]ata")
})

test_that("a raw extract with fixed residual variances is not taken for a standardized one", {
  mc_skip()
  # Residual SDs fixed at 1 that are far from those of the data, and close to standardized ones.
  model <- "M1 ~ X + C1\nM2 ~ X + C1\nY ~ X + M1 + M2\nM1 ~~ 1*M1\nM2 ~~ 1*M2"
  for (seed in 1:5) {
    d <- mc_data(400, k = 2, a = 0, seed = seed)
    d[c("M1", "M2")] <- 3 * d[c("M1", "M2")]
    d$X <- 5 * d$X
    expect_false(.standardized_parallel(mc_sem(d, model, 2)$ex), info = as.character(seed))
    expect_true(.standardized_parallel(mc_sem(d, sub("\nM1 ~~.*", "", model), 2, standardized = TRUE)$ex), info = as.character(seed))
  }
})

# --- Review of the late fixes (2027-01-01) ---

test_that("a standardized extract is recognized when every column has the same SD", {
  mc_skip()
  # T scores: the paths are the same on both scales, and only the residual SDs differ.
  d <- as.data.frame(lapply(mc_data(150, k = 2), function(v) 50 + 10 * as.numeric(scale(v))))
  model <- "M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2"
  for (lines in c("", "\nM1 ~~ 0*M2", "\nM1 ~~ M2")) {
    std <- mc_sem(d, paste0(model, lines), 2, standardized = TRUE)$ex
    expect_error(pmed(std, n_boot = 5), "standardized", info = lines)
    expect_false(.standardized_parallel(mc_sem(d, paste0(model, lines), 2)$ex), info = lines)
  }
})

test_that("the nonparametric bootstrap stops for a held covariance that is near the one of the data", {
  mc_skip()
  # Few rows: the held value moves the paths too little for the refit check, but least squares does not reproduce the fit.
  d <- mc_data(40, r = 0.8, k = 2, a = 0.8, seed = 2)
  E <- stats::resid(stats::lm(cbind(M1, M2) ~ X + C1, d))
  held <- signif(1.05 * mean(E[, 1] * E[, 2]), 5)
  ex <- mc_sem(d, sprintf("M1 ~ X + C1\nM2 ~ X + C1\nY ~ X + C1 + M1 + M2\nM1 ~~ %s*M2", held), 2)$ex
  own <- .parallel_covariance(ex)
  expect_false(own$ok)
  expect_identical(.model_covariance(ex, own)$source, "model")
  expect_error(pmed(ex, method = "nonparametric_bootstrap", n_boot = 5), "holds or ties", fixed = TRUE)
})

test_that("lm() fits with another covariance matrix get the note on a too narrow interval", {
  mc_skip()
  # Each model has its own matrix, so the covariance of the `a` paths is 0 whatever the standard errors are.
  d <- mc_data(300, 0.5, 2, a = 0)
  d$M1 <- stats::resid(stats::lm(M1 ~ X, d))
  d$M2 <- stats::resid(stats::lm(M2 ~ X, d))
  ex <- suppressMessages(medfit::extract_mediation(
    stats::lm(M1 ~ X + C1, d), model_y = stats::lm(Y ~ X + C2 + M1 + M2, d), treatment = "X", mediator = c("M1", "M2"),
    mediator_models = list(stats::lm(M2 ~ X + C1, d)), structure = "parallel", data = d, residual_cov = M1 ~~ 0 * M2,
    vcov_fun = function(m, ...) 1.02 * stats::vcov(m)
  ))
  expect_false(.ordinary_errors(ex))
  expect_identical(ex@vcov["a1", "a2"], 0)
  w <- mc_warnings(pmed(ex, n_boot = 20, seed = 1))
  text <- vapply(w[mc_has(w, "probmed_stated_zero_covariance")], conditionMessage, "")
  expect_length(text, 1L)
  expect_match(text, "too narrow")
  expect_no_match(text, "chance")
})
