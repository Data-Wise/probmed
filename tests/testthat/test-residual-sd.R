# The default method draws the residual variances of a one-mediator model (tasks/SPEC-residual-sd-draws-2026-12-30.md,
# docs/decisions/ADR-006-sem-residual-variances.md).

rs_data <- function(n = 60, seed = 12) {
  set.seed(seed)
  d <- data.frame(X = rep(0:1, n / 2), C = stats::rnorm(n))
  d$M <- 1.2 * d$X + 0.3 * d$C + stats::rnorm(n)
  d$Y <- 1.1 * d$M + 0.2 * d$X + stats::rnorm(n)
  d$Mb <- as.numeric(d$M > 0.5)
  d$Mb[1:6] <- 1 - d$Mb[1:6]
  d$Yb <- as.numeric(d$Y > 0.6)
  d$Yb[7:16] <- 1 - d$Yb[7:16]
  d
}
rs_extract <- function(d = rs_data(), fm = M ~ X + C, fy = Y ~ X + M, data = d) {
  medfit::extract_mediation(stats::lm(fm, d), model_y = stats::lm(fy, d), treatment = "X", mediator = "M", data = data)
}
rs_pmed <- function(extract, ..., n_boot = 50L, seed = 3) {
  pmed(extract, method = "parametric_bootstrap", n_boot = n_boot, seed = seed, ...)
}
rs_status <- function(result) result@diagnostics$residual_sd
rs_closed <- function(a, b, sm, sy) stats::pnorm(a * b / sqrt(2 * (b^2 * sm^2 + sy^2)))
# medfit before 0.27.0 has no record of the fits.
rs_records <- function() S7::prop_exists(rs_extract(), "equations")
rs_no_record <- function(extract) {
  if (S7::prop_exists(extract, "equations")) extract@equations <- NULL
  extract
}

test_that("the drawn variances follow chi-square with the degrees of freedom of their equation", {
  set.seed(5)
  d <- data.frame(X = rep(0:1, 6), C = stats::rnorm(12), C2 = stats::rnorm(12))
  d$M <- d$X + stats::rnorm(12)
  d$Y <- d$M + stats::rnorm(12)
  d$Y[4] <- NA
  ex <- suppressWarnings(rs_extract(d, M ~ X + C, Y ~ X + M + C, data = d))
  plan <- .residual_sd_plan(ex)
  # 12 rows and 3 coefficients; 11 rows and 4 coefficients. Without records both have the complete rows, and pmed() stops
  # because the refit then differs.
  expect_identical(c(plan$m$df, plan$y$df), if (rs_records()) c(9, 7) else c(8, 7))
  if (!rs_records()) expect_error(suppressWarnings(rs_pmed(ex)), "refit")
  set.seed(1)
  s <- .draw_residual_sds(plan, 20000L)
  for (eq in c("m", "y")) {
    df <- plan[[eq]]$df
    q <- df * s[[eq]]^2 / plan[[eq]]$sigma^2
    expect_lt(abs(mean(q) / df - 1), 0.04)
    expect_lt(abs(stats::var(q) / (2 * df) - 1), 0.04)
    p <- c(0.05, 0.5, 0.95)
    expect_lt(max(abs(stats::quantile(q, p) / stats::qchisq(p, df) - 1)), 0.03)
  }
  expect_lt(abs(stats::cor(s$m^2, s$y^2)), 0.03)
})

test_that("the draws come after the coefficients, the mediator's first", {
  ex <- rs_extract()
  r <- rs_pmed(ex)
  set.seed(3)
  th <- .draw_coefs(50, ex@estimates, .vcov_in_order(ex))
  sm <- ex@sigma_m * sqrt(stats::rchisq(50, 57) / 57)
  sy <- ex@sigma_y * sqrt(stats::rchisq(50, 57) / 57)
  after <- .Random.seed
  want <- rs_closed(th[, "m_X"], th[, "y_M"], sm, sy)
  expect_equal(r@boot_estimates, unname(want), tolerance = 1e-10)
  expect_identical(rs_status(r), c(m = "drawn", y = "drawn"))
  rs_pmed(ex)
  expect_identical(.Random.seed, after)
})

test_that("only Gaussian equations are drawn, and two binary variables change nothing", {
  skip_if_not_installed("lpSolve")
  d <- rs_data()
  fit <- function(f, family) stats::glm(f, family, d)
  run <- function(m, y) {
    fam <- function(v) if (v %in% c("Mb", "Yb")) stats::binomial() else stats::gaussian()
    ex <- medfit::extract_mediation(fit(stats::reformulate(c("X", "C"), m), fam(m)),
                                    model_y = fit(stats::reformulate(c("X", m, "C"), y), fam(y)),
                                    treatment = "X", mediator = m, data = d)
    list(ex = ex, r = rs_pmed(ex, n_boot = 10L))
  }
  expect_identical(rs_status(run("Mb", "Y")$r), c(y = "drawn"))
  expect_identical(rs_status(run("M", "Yb")$r), c(m = "drawn"))
  both <- run("Mb", "Yb")
  expect_null(rs_status(both$r))
  set.seed(3)
  .draw_coefs(10, both$ex@estimates, .vcov_in_order(both$ex))
  after <- .Random.seed
  rs_pmed(both$ex, n_boot = 10L)
  expect_identical(.Random.seed, after)
})

test_that("coefficients, the indirect effect and the other methods do not change", {
  ex <- rs_extract()
  r <- rs_pmed(ex)
  set.seed(3)
  th <- .draw_coefs(50, ex@estimates, .vcov_in_order(ex))
  expect_identical(r@ie_boot_estimates, th[, "m_X"] * th[, "y_M"])
  expect_equal(r@nie_boot_estimates, r@ie_boot_estimates)
  for (m in c("plugin", "nonparametric_bootstrap", "model_bootstrap")) {
    expect_null(rs_status(pmed(ex, method = m, n_boot = 5L, seed = 1)))
  }
  s <- rs_pmed(ex, evaluator = "simulate", n_sim = 50)
  expect_null(rs_status(s))
})

test_that("the outcome's rows count when its missing values are hidden", {
  d <- rs_data()
  d$Y[1:15] <- NA
  ex <- suppressWarnings(medfit::extract_mediation(stats::lm(M ~ X, d), model_y = stats::lm(Y ~ X + M, d),
                                                   treatment = "X", mediator = "M"))
  if (rs_records()) expect_identical(.residual_sd_plan(ex)$y$df, 42)
  # Without the record nothing shows that the outcome model had fewer rows.
  old <- rs_no_record(ex)
  expect_false("Y" %in% names(old@data))
  expect_identical(.residual_sd_plan(old)$y$df, NA_real_)
})

test_that("without a record the rows come from complete stored data only", {
  ex <- rs_no_record(rs_extract())
  expect_identical(vapply(.residual_sd_plan(ex), function(p) p$df, 0), c(m = 57, y = 57))
  expect_no_warning(rs_pmed(ex), class = "probmed_fixed_residual_sd")
  d <- rs_data()
  for (edit in c("missing", "none")) {
    bad <- ex
    if (edit == "missing") bad@data$extra <- c(NA, rep(1, nrow(d) - 1))
    if (edit == "none") bad@data <- NULL
    expect_true(all(is.na(vapply(.residual_sd_plan(bad), function(p) p$df, 0))), info = edit)
  }
})

test_that("an SD that cannot be drawn stays fixed, with one warning, and the other is drawn", {
  d <- rs_data()
  d$Y[1:15] <- NA
  ex <- suppressWarnings(medfit::extract_mediation(stats::lm(M ~ X, d), model_y = stats::lm(Y ~ X + M, d),
                                                   treatment = "X", mediator = "M"))
  bad <- rs_no_record(ex)
  caught <- list()
  r <- withCallingHandlers(rs_pmed(bad), warning = function(w) {
    if (inherits(w, "probmed_fixed_residual_sd")) caught[[length(caught) + 1L]] <<- conditionMessage(w)
    invokeRestart("muffleWarning")
  })
  expect_length(caught, 1L)
  expect_match(caught[[1L]], "extract_mediation(..., data = )", fixed = TRUE)
  expect_match(caught[[1L]], "mediator")
  expect_match(caught[[1L]], "outcome")
  expect_identical(rs_status(r), c(m = "fixed", y = "fixed"))
  # Not with simulated P_med, which keeps the SDs fixed on purpose.
  expect_no_warning(suppressWarnings(rs_pmed(bad, evaluator = "simulate", n_sim = 20), classes = "probmed_refit_unverified"),
                    class = "probmed_fixed_residual_sd")
})

test_that("a residual SD of 0 and a contrast of 0 behave as before", {
  ex <- rs_extract()
  ex@sigma_m <- 0
  plan <- .residual_sd_plan(ex)
  expect_identical(plan$m$status, "fixed")
  expect_null(plan$m$reason)
  expect_identical(.draw_residual_sds(plan, 3L)$m, c(0, 0, 0))
  expect_identical(unique(rs_pmed(rs_extract(), x_ref = 1, x_value = 1)@boot_estimates), 0.5)
})

test_that("coefficients that lm() left out do not count", {
  d <- rs_data()
  ex <- rs_extract(d)
  v <- rbind(cbind(ex@vcov, m_D = NA), m_D = NA)
  S7::props(ex) <- list(estimates = c(ex@estimates, m_D = NA), vcov = v)
  expect_identical(.residual_sd_plan(ex)$m$df, 57)
})

# --- SEM fits: the variance is found by its name ----------------------------------------------------------------------

rs_sem <- function(extra = "", d = rs_data(), model = "M ~ X\nY ~ M + X", source = "lavaan", ...) {
  model <- paste(c(model, extra), collapse = "\n")
  if (source == "medfit") {
    return(medfit::extract_mediation(medfit::fit_sem(model, d, ...), treatment = "X", mediator = "M"))
  }
  suppressWarnings(medfit::extract_mediation(lavaan::sem(model, d, ...), treatment = "X", mediator = "M", outcome = "Y"))
}
rs_plan <- function(extract, what) vapply(.residual_sd_plan(extract), function(p) p[[what]], if (what == "df") 0 else "")
rs_both <- c(m = "drawn", y = "drawn")
rs_y_fixed <- c(m = "drawn", y = "fixed")

test_that("the degrees of freedom of an SEM fit come from its own standard errors", {
  skip_if_not_installed("lavaan")
  d <- rs_data()
  d$g <- rep(1:12, 5)
  d$w <- rep(c(0.5, 1, 1.5), 20)
  settings <- list(plain = list(), wishart = list(likelihood = "wishart"), mlr = list(estimator = "MLR"),
                   cluster = list(cluster = "g"), weights = list(sampling.weights = "w"),
                   boot = list(se = "bootstrap", bootstrap = 50))
  for (k in names(settings)) {
    set.seed(1)
    fit <- suppressWarnings(do.call(lavaan::sem, c(list("M ~ X\nY ~ M + X", d), settings[[k]])))
    ex <- suppressWarnings(medfit::extract_mediation(fit, treatment = "X", mediator = "M", outcome = "Y"))
    v <- c("M~~M", "Y~~Y")
    want <- 2 * (lavaan::coef(fit)[v] / sqrt(diag(lavaan::vcov(fit))[v]))^2
    expect_equal(unname(rs_plan(ex, "df")), as.numeric(want), tolerance = 1e-6, info = k)
    expect_identical(rs_plan(ex, "status"), rs_both, info = k)
  }
  expect_equal(unname(rs_plan(rs_sem(), "df")), c(60, 60), tolerance = 1e-4)
  for (se in c("model", "sandwich")) {
    fit <- medfit::fit_sem("M ~ X\nY ~ M + X", d, se_type = se)
    ex <- medfit::extract_mediation(fit, treatment = "X", mediator = "M")
    at <- match(c("M~~M", "Y~~Y"), names(ex@estimates))
    expect_equal(unname(rs_plan(ex, "df")), unname(2 * ex@estimates[at]^2 / diag(ex@vcov)[at]), tolerance = 1e-8)
    expect_identical(rs_plan(ex, "status"), rs_both)
  }
})

test_that("an SEM draw is the chi-square value at the quantile of its normal draw, without new random numbers", {
  skip_if_not_installed("lavaan")
  for (ex in list(rs_sem(), rs_sem(source = "medfit"))) {
    r <- suppressWarnings(rs_pmed(ex))
    set.seed(3)
    th <- .draw_coefs(50, ex@estimates, .vcov_in_order(ex))
    after <- .Random.seed
    sd_of <- function(name) {
      est <- ex@estimates[[name]]
      se <- sqrt(diag(.vcov_in_order(ex))[[match(name, names(ex@estimates))]])
      df <- 2 * est^2 / se^2
      sqrt(est * stats::qchisq(stats::pnorm((th[, name] - est) / se), df) / df)
    }
    expect_equal(r@boot_estimates, unname(rs_closed(th[, "m_X"], th[, "y_M"], sd_of("M~~M"), sd_of("Y~~Y"))), tolerance = 1e-8)
    suppressWarnings(rs_pmed(ex))
    expect_identical(.Random.seed, after)
  }
  # No Inf far out in the upper tail, where pnorm() rounds to 1.
  expect_true(is.finite(.chisq_quantile(12, 60)))
  expect_equal(.chisq_quantile(c(-1, 0, 2), 60), stats::qchisq(stats::pnorm(c(-1, 0, 2)), 60) / 60, tolerance = 1e-10)
})

test_that("a variance that the name does not show stays fixed without medfit's record, and the other is drawn", {
  skip_if_not_installed("lavaan")
  # With the record: test-residual-params.R.
  with_record <- rs_sem
  rs_sem <- function(...) rp_without(with_record(...))
  expect_identical(rs_plan(rs_sem("Y ~~ 1*Y"), "status"), rs_y_fixed)
  expect_identical(rs_plan(rs_sem("Y ~~ 1*Y", source = "medfit"), "status"), rs_y_fixed)
  expect_identical(rs_plan(rs_sem("M ~~ v*M"), "status"), c(m = "fixed", y = "drawn"))
  # A covariate path of 1 is not the variance.
  d <- rs_data()
  d$C <- d$C * stats::coef(stats::lm(M ~ X + C, d))[["C"]]
  ex <- rs_sem("Y ~~ 1*Y", d, "M ~ X + g*C\nY ~ M + X")
  expect_equal(ex@estimates[["g"]], 1, tolerance = 1e-5)
  expect_identical(rs_plan(ex, "status"), rs_y_fixed)
  # Neither is the variance of the treatment.
  d$X <- 2 * d$X - 1
  ex <- rs_sem("Y ~~ 1*Y", d, fixed.x = FALSE)
  expect_equal(ex@estimates[["X~~X"]], 1)
  expect_identical(rs_plan(ex, "status"), rs_y_fixed)
  # A warning that names the equation and does not tell the user to change the model.
  w <- NULL
  r <- withCallingHandlers(rs_pmed(ex), warning = function(x) {
    if (inherits(x, "probmed_fixed_residual_sd")) w <<- c(w, conditionMessage(x))
    invokeRestart("muffleWarning")
  })
  expect_length(w, 1L)
  expect_match(w, "outcome")
  expect_no_match(w, "mediator was held")
  expect_match(w, "right if the model fixes")
  expect_no_match(w, "extract_mediation(", fixed = TRUE)
  expect_identical(rs_status(r), rs_y_fixed)
})

test_that("a variance on a bound, one as uncertain as itself, and one of another value stay fixed", {
  skip_if_not_installed("lavaan")
  sm2 <- rs_sem()@sigma_m^2
  ex <- rs_sem(paste0("M ~~ lower(", 1.2 * sm2, ")*M"))
  if ("M~~M" %in% names(ex@estimates)) expect_identical(rs_plan(ex, "status")[["m"]], "fixed")
  zero <- rs_sem()
  zero@vcov["M~~M", ] <- zero@vcov[, "M~~M"] <- 0
  expect_identical(rs_plan(zero, "status"), c(m = "fixed", y = "drawn"))
  expect_true(is.finite(suppressWarnings(rs_pmed(zero))@ci_lower))
  wide <- rs_sem()
  wide@vcov["M~~M", ] <- wide@vcov[, "M~~M"] <- 0
  wide@vcov["M~~M", "M~~M"] <- wide@estimates[["M~~M"]]^2
  expect_identical(rs_plan(wide, "status"), c(m = "fixed", y = "drawn"))
  edited <- rs_sem(source = "medfit")
  edited@sigma_y <- 2
  expect_identical(rs_plan(edited, "status"), rs_y_fixed)
  expect_warning(rs_pmed(edited), class = "probmed_fixed_residual_sd")
})

test_that("SEM draws need no data, and find the standard error without names", {
  skip_if_not_installed("lavaan")
  ex <- rs_sem()
  df <- rs_plan(ex, "df")
  bare <- ex
  bare@data <- NULL
  expect_identical(rs_plan(bare, "df"), df)
  unnamed <- ex
  dimnames(unnamed@vcov) <- NULL
  expect_identical(rs_plan(unnamed, "df"), df)
})

test_that("equal variances without a label move together", {
  skip_if_not_installed("lavaan")
  ex <- rs_sem(c("M ~~ M", "Y ~~ Y", ".p4. == .p5."))
  skip_if_not(all(c("M~~M", "Y~~Y") %in% names(ex@estimates)))
  plan <- .residual_sd_plan(ex)
  set.seed(1)
  s <- .draw_residual_sds(plan, 40L, .draw_coefs(40, ex@estimates, .vcov_in_order(ex)))
  expect_equal(s$m, s$y, tolerance = 1e-5)
})
