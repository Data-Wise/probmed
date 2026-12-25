# Treatment-by-mediator interaction (X:M) in pmed(), #192, slice 1 (plugin path).
# Spec: tasks/SPEC-xm-interaction-2026-12-20.md. Closed form:
#   P_med(h) = Phi(a (x_value - x_ref) theta_M(h) / sqrt(2 (theta_M(h)^2 sM^2 + sY^2)))
# with theta_M(h) = b + d h, held at h = x_value (default) or x_ref.

N_SIM <- 5e6

xm_cache <- new.env(parent = emptyenv())
xm_plugin_cached <- function(contrast_name, outcome_treatment, d = 0.4) {
  key <- paste(contrast_name, outcome_treatment, d)
  if (is.null(xm_cache[[key]])) {
    dat <- xm_dgp(d = d)
    xm_cache[[key]] <- xm_pmed(dat, xm_contrasts[[contrast_name]], outcome_treatment,
                               n_sim = N_SIM, seed = 11L)
  }
  xm_cache[[key]]
}

# ---- Test 1: closed form at the fitted parameters ---------------------------
test_that("plugin matches the closed form at the fitted parameters, both holds and contrasts", {
  skip_on_cran()
  dat <- xm_dgp()
  fp <- xm_fit_parts(dat)
  for (cn in names(xm_contrasts)) for (hold in c("x_value", "x_ref")) {
    ct <- xm_contrasts[[cn]]
    h <- xm_held(ct, hold)
    res <- xm_plugin_cached(cn, hold)
    cf <- xm_closed_form(fp$a, fp$b, fp$d, h, ct[["x_value"]] - ct[["x_ref"]],
                         fp$sigma_m, fp$sigma_y)
    se <- sqrt(cf * (1 - cf) / N_SIM)
    expect_lt(abs(res@estimate - cf), 4 * se, label = paste(cn, hold))
  }
})

# ---- Test 2: positive control against the truth -------------------------------
test_that("plugin recovers the true P_med(h), both holds and contrasts", {
  skip_on_cran()
  for (cn in names(xm_contrasts)) for (hold in c("x_value", "x_ref")) {
    ct <- xm_contrasts[[cn]]
    truth <- xm_closed_form(0.5, 0.4, 0.4, xm_held(ct, hold),
                            ct[["x_value"]] - ct[["x_ref"]])
    res <- xm_plugin_cached(cn, hold)
    expect_lt(abs(res@estimate - truth), 0.03, label = paste(cn, hold))
  }
  # Contrast A at x_ref: theta_M(-1) = 0, so the truth is exactly 0.5.
  expect_equal(xm_closed_form(0.5, 0.4, 0.4, -1, 2), 0.5)
})

# ---- Test 3: d = 0 -----------------------------------------------------------
test_that("with d = 0 the two holds agree with each other and with the additive model", {
  skip_on_cran()
  dat <- xm_dgp(d = 0)
  for (cn in names(xm_contrasts)) {
    ct <- xm_contrasts[[cn]]
    r_val <- xm_pmed(dat, ct, "x_value", n_sim = 2e5, seed = 3L)
    r_ref <- xm_pmed(dat, ct, "x_ref", n_sim = 2e5, seed = 3L)
    add <- pmed(Y ~ X + M, formula_m = M ~ X, data = dat, treatment = "X",
                mediator = "M", x_ref = ct[["x_ref"]], x_value = ct[["x_value"]],
                method = "plugin", n_sim = 2e5, seed = 3L)
    expect_lt(abs(r_val@estimate - r_ref@estimate), 0.03, label = cn)
    expect_lt(abs(r_val@estimate - add@estimate), 0.03, label = cn)
    expect_lt(abs(r_ref@estimate - add@estimate), 0.03, label = cn)
  }
})

# ---- Test 6 (plugin parts): IE and the marker --------------------------------
test_that("ie_estimate is a * theta_M(h) and equals medfit's nie at h = 1", {
  dat <- xm_dgp(n = 1500L)
  fp <- xm_fit_parts(dat)
  for (hold in c("x_value", "x_ref")) {
    ct <- c(x_ref = 0, x_value = 1)
    res <- xm_pmed(dat, ct, hold, n_sim = 2000L, seed = 1L)
    h <- xm_held(ct, hold)
    expect_equal(res@ie_estimate, fp$a * (fp$b + fp$d * h), tolerance = 1e-12)
  }
  ix <- xm_extract(dat)
  res_val <- xm_pmed(dat, c(x_ref = 0, x_value = 1), "x_value", n_sim = 2000L, seed = 1L)
  expect_equal(res_val@ie_estimate, ix@nie, tolerance = 1e-10)
  # medfit's pie is a * b (the h = 0 slope) and is not the reported IE.
  expect_equal(ix@pie, fp$a * fp$b, tolerance = 1e-10)
  expect_gt(abs(res_val@ie_estimate - ix@pie), 0.01)
})

test_that("diagnostics record the held level and the interaction", {
  dat <- xm_dgp(n = 800L)
  r1 <- xm_pmed(dat, c(x_ref = -1, x_value = 2), "x_value", n_sim = 500L, seed = 1L)
  r2 <- xm_pmed(dat, c(x_ref = -1, x_value = 2), "x_ref", n_sim = 500L, seed = 1L)
  expect_identical(r1@diagnostics$outcome_treatment_level, 2)
  expect_identical(r2@diagnostics$outcome_treatment_level, -1)
  expect_true(r1@diagnostics$interaction)
  add <- pmed(Y ~ X + M, formula_m = M ~ X, data = dat, treatment = "X",
              mediator = "M", method = "plugin", n_sim = 500L, seed = 1L)
  expect_null(add@diagnostics$interaction)
  expect_null(add@diagnostics$outcome_treatment_level)
})

test_that("the marker carries the label and outcome_treatment but no numeric level", {
  dat <- xm_dgp(n = 800L)
  res1 <- xm_pmed(dat, c(x_ref = 0, x_value = 1), "x_value", n_sim = 500L, seed = 5L)
  marker <- attr(res1@source_extract, "probmed_xm")
  expect_setequal(names(marker), c("label", "outcome_treatment"))
  expect_false(any(vapply(marker, is.numeric, logical(1))))
})

test_that("an extract reused with a different x_value recomputes h (stale-marker check)", {
  skip_on_cran()
  dat <- xm_dgp(n = 3000L)
  res1 <- xm_pmed(dat, c(x_ref = 0, x_value = 1), "x_value", n_sim = 2e6, seed = 5L)
  re <- pmed(res1@source_extract, x_value = 2, method = "plugin",
             n_sim = 2e6, seed = 5L)
  fresh <- xm_pmed(dat, c(x_ref = 0, x_value = 2), "x_value", n_sim = 2e6, seed = 5L)
  expect_equal(re@estimate, fresh@estimate, tolerance = 1e-12)
  expect_identical(re@diagnostics$outcome_treatment_level, 2)
  # The h = 1 estimate differs from the h = 2 one, so a stale level would show.
  expect_gt(abs(re@estimate - res1@estimate), 0.01)
})

# ---- Test 7: helpers (no RNG) -----------------------------------------------
test_that(".b_eff() is slope + inter * h, and the slope alone when h is NA", {
  expect_equal(.b_eff(0.4, 0.4, 1), 0.8)
  expect_equal(.b_eff(0.4, 0.4, -1), 0)
  expect_equal(.b_eff(c(0.4, 0.5, 0.6), c(0.1, 0.2, 0.3), 2), c(0.6, 0.9, 1.2))
  expect_identical(.b_eff(0.4, 0.4, NA_real_), 0.4)
  expect_identical(.b_eff(c(0.4, 0.5), c(0.1, 0.2), NA_real_), c(0.4, 0.5))
})

test_that(".xm_level() returns the outcome-model treatment level for both rules and NA when unmarked", {
  ex <- .xm_as_mediation(xm_extract(), "x_value")
  expect_identical(.xm_level(ex, x_ref = -1, x_value = 2), 2)
  ex_ref <- .xm_as_mediation(xm_extract(), "x_ref")
  expect_identical(.xm_level(ex_ref, x_ref = -1, x_value = 2), -1)
  attr(ex, "probmed_xm") <- NULL
  expect_true(is.na(.xm_level(ex, x_ref = -1, x_value = 2)))
})

test_that("the converter keeps raw coefficients, drops derived rows, and sets the marker (both label orders, with and without a covariate)", {
  dat <- xm_dgp(n = 800L)
  dat$C <- stats::rnorm(nrow(dat))
  cases <- list(
    list(Y ~ X + M + X:M, M ~ X, "X:M"),
    list(Y ~ M * X, M ~ X, "M:X"),
    list(Y ~ X + M + C + X:M, M ~ X + C, "X:M"),
    list(Y ~ M * X + C, M ~ X + C, "M:X")
  )
  for (cs in cases) {
    ix <- xm_extract(dat, formula_y = cs[[1]], formula_m = cs[[2]])
    ex <- .xm_as_mediation(ix, "x_value")
    expect_s3_class(ex, "S7_object")
    expect_true(S7::S7_inherits(ex, medfit::MediationData))
    marker <- attr(ex, "probmed_xm")
    expect_identical(marker$label, cs[[3]])
    expect_identical(marker$outcome_treatment, "x_value")
    model <- grep("^(m|y)_", names(ix@estimates), value = TRUE)
    expect_identical(names(ex@estimates), model)
    expect_identical(unname(ex@estimates), unname(ix@estimates[model]))
    expect_equal(ex@vcov, ix@vcov[model, model], ignore_attr = FALSE)
    expect_false(any(c("a", "b", "c_prime", "theta3", "b0") %in% names(ex@estimates)))
    expect_identical(ex@b_path, unname(ix@estimates[["y_M"]]))
    expect_true(cs[[3]] %in% ex@outcome_predictors)
    expect_identical(ex@family_m$family, "gaussian")
    expect_identical(ex@family_y$link, "identity")
    expect_null(attr(ex, "probmed_design"))
  }
})

test_that("the converter stops on every other X- or M-involving term", {
  dat <- xm_dgp(n = 600L)
  dat$C <- stats::rnorm(nrow(dat))
  bad <- list(
    list(Y ~ X + M + C + X:M + X:C, M ~ X + C, "X:C"),
    list(Y ~ X + M + C + X:M + M:C, M ~ X + C, "M:C"),
    list(Y ~ X * M * C, M ~ X + C, "X:M:C"),
    list(Y ~ X + M + C + X:M, M ~ X * C, "X:C")
  )
  for (cs in bad) {
    ix <- xm_extract(dat, formula_y = cs[[1]], formula_m = cs[[2]])
    expect_s3_class(ix, "medfit::InteractionMediationData")
    expect_error(.xm_as_mediation(ix, "x_value"), cs[[3]], fixed = TRUE)
  }
})

test_that("an outcome X:C or M:C without X:M is a plain MediationData stopped by the extract guard", {
  dat <- xm_dgp(n = 600L)
  dat$C <- stats::rnorm(nrow(dat))
  for (fy in list(Y ~ X + M + C + X:C, Y ~ X + M + C + M:C)) {
    ex <- medfit::extract_mediation(stats::lm(M ~ X + C, dat), treatment = "X",
                                    mediator = "M", model_y = stats::lm(fy, dat),
                                    data = dat)
    expect_s3_class(ex, "medfit::MediationData")
    expect_error(pmed(ex, method = "plugin"), "additive single-mediator")
  }
  ex <- medfit::extract_mediation(stats::lm(M ~ X * C, dat), treatment = "X",
                                  mediator = "M", model_y = stats::lm(Y ~ X + M + C, dat),
                                  data = dat)
  expect_error(pmed(ex, method = "plugin"), "additive single-mediator")
})

test_that("the converter stops on weighted fits with its own message", {
  dat <- xm_dgp(n = 600L)
  dat$w <- stats::runif(nrow(dat), 0.5, 2)
  msg <- "does not support weighted fits with a treatment-by-mediator interaction"
  med_w <- medfit::extract_mediation(
    stats::lm(M ~ X, dat, weights = w), treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M + X:M, dat), data = dat)
  expect_false(is.null(attr(med_w@data, "medfit_weights")))
  expect_error(.xm_as_mediation(med_w, "x_value"), msg)
  out_w <- medfit::extract_mediation(
    stats::lm(M ~ X, dat), treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M + X:M, dat, weights = w), data = dat)
  expect_null(attr(out_w@data, "medfit_weights"))
  # Outcome-only weights are caught by the strict check in .pmed_compute() (#216).
  expect_error(pmed(out_w, method = "plugin"), msg)
  expect_error(pmed(out_w, method = "plugin"), "formula interface of pmed()", fixed = TRUE)
  expect_no_error(.xm_as_mediation(xm_extract(dat), "x_value"))
})

test_that("outcome_treatment on a marked extract: unsupplied reuses the marker, supplied overrides it", {
  dat <- xm_dgp(n = 800L)
  ct <- c(x_ref = 0, x_value = 1)
  res_ref <- xm_pmed(dat, ct, "x_ref", n_sim = 500L, seed = 1L)
  expect_identical(res_ref@diagnostics$outcome_treatment_level, 0)
  same <- pmed(res_ref@source_extract, method = "plugin", n_sim = 500L, seed = 1L)
  expect_identical(same@diagnostics$outcome_treatment_level, res_ref@diagnostics$outcome_treatment_level)
  expect_identical(attr(same@source_extract, "probmed_xm")$outcome_treatment, "x_ref")
  over <- pmed(res_ref@source_extract, outcome_treatment = "x_value", method = "plugin",
               n_sim = 500L, seed = 1L)
  expect_identical(over@diagnostics$outcome_treatment_level, 1)
  expect_identical(attr(over@source_extract, "probmed_xm")$outcome_treatment, "x_value")
  expect_error(pmed(res_ref@source_extract, outcome_treatment = "nope", method = "plugin"))
})

test_that("the InteractionMediationData method converts and matches the formula method", {
  dat <- xm_dgp(n = 800L)
  ct <- c(x_ref = 0, x_value = 1)
  via_formula <- xm_pmed(dat, ct, "x_ref", n_sim = 2000L, seed = 2L)
  via_extract <- pmed(xm_extract(dat), outcome_treatment = "x_ref", method = "plugin",
                      n_sim = 2000L, seed = 2L)
  expect_equal(via_extract@estimate, via_formula@estimate, tolerance = 1e-12)
  expect_identical(via_extract@diagnostics$outcome_treatment_level, 0)
})

# ---- Test 8: guards ---------------------------------------------------------
test_that("formula guards reject every term except the outcome-side X:M / M:X", {
  dat <- xm_dgp(n = 400L)
  dat$C <- stats::rnorm(nrow(dat))
  run <- function(fy, fm = M ~ X + C, ...) {
    pmed(fy, formula_m = fm, data = dat, treatment = "X", mediator = "M",
         method = "plugin", ...)
  }
  for (fy in list(Y ~ X + M + C + I(M^2), Y ~ X + M + C + X:C, Y ~ X + M + C + M:C,
                  Y ~ X + M + C + X:M:C, Y ~ X + M + C + log(abs(X) + 1),
                  Y ~ X + M + C + I(X * M), Y ~ X + M + C + X:I(M^2),
                  Y ~ X + M + C + log(abs(X) + 1):M)) {
    expect_error(run(fy), "Unsupported term", info = deparse(fy))
  }
  # Interaction on the mediator side is not allowed.
  expect_error(run(Y ~ X + M + C + X:M, M ~ X + X:M + C), "Unsupported term")
  expect_error(run(Y ~ X + M + C + X:M, M ~ X + C + X:C), "Unsupported term")
  # Both literal labels are accepted on the outcome side.
  expect_true(is.finite(run(Y ~ X + M + C + X:M, n_sim = 500L)@estimate))
  expect_true(is.finite(run(Y ~ M * X + C, n_sim = 500L)@estimate))
})

test_that("X:M with a non-Gaussian outcome or mediator stops with probmed's message naming #192", {
  dat <- xm_dgp(n = 400L)
  dat$Ybin <- as.integer(dat$Y > stats::median(dat$Y))
  dat$Mbin <- as.integer(dat$M > stats::median(dat$M))
  msg <- "treatment-by-mediator interaction"
  expect_error(
    pmed(Ybin ~ X + M + X:M, formula_m = M ~ X, data = dat, treatment = "X",
         mediator = "M", family_y = stats::binomial(), method = "plugin"),
    msg)
  expect_error(
    pmed(Ybin ~ X + M + X:M, formula_m = M ~ X, data = dat, treatment = "X",
         mediator = "M", family_y = binomial, method = "plugin"),
    "#192", fixed = TRUE)
  expect_error(
    pmed(Ybin ~ X + M + X:M, formula_m = M ~ X, data = dat, treatment = "X",
         mediator = "M", family_y = "binomial", method = "plugin"),
    "#192", fixed = TRUE)
  expect_error(
    pmed(Y ~ X + Mbin + X:Mbin, formula_m = Mbin ~ X, data = dat, treatment = "X",
         mediator = "Mbin", family_m = stats::binomial(), method = "plugin"),
    "gaussian(identity)", fixed = TRUE)
  # A non-Gaussian link is not enough either.
  expect_error(
    pmed(Y ~ X + M + X:M, formula_m = M ~ X, data = dat, treatment = "X",
         mediator = "M", family_y = stats::gaussian(link = "log"), method = "plugin"),
    "#192", fixed = TRUE)
})

test_that("outcome_treatment = 'x_ref' with a binary model stops; the default is harmless", {
  dat <- xm_dgp(n = 400L)
  dat$Ybin <- as.integer(dat$Y > stats::median(dat$Y))
  expect_error(
    pmed(Ybin ~ X + M, formula_m = M ~ X, data = dat, treatment = "X",
         mediator = "M", family_y = stats::binomial(), outcome_treatment = "x_ref",
         method = "plugin", n_sim = 500L, seed = 1L),
    "outcome_treatment")
  expect_no_error(
    pmed(Ybin ~ X + M, formula_m = M ~ X, data = dat, treatment = "X",
         mediator = "M", family_y = stats::binomial(), outcome_treatment = "x_value",
         method = "plugin", n_sim = 500L, seed = 1L))
  # Gaussian, no interaction: outcome_treatment has no effect.
  a <- pmed(Y ~ X + M, formula_m = M ~ X, data = dat, treatment = "X",
            mediator = "M", outcome_treatment = "x_ref", method = "plugin", n_sim = 500L, seed = 1L)
  b <- pmed(Y ~ X + M, formula_m = M ~ X, data = dat, treatment = "X",
            mediator = "M", method = "plugin", n_sim = 500L, seed = 1L)
  expect_identical(a@estimate, b@estimate)
})

test_that("a plain MediationData listing X:M without the marker stops", {
  ex <- .xm_as_mediation(xm_extract(), "x_value")
  attr(ex, "probmed_xm") <- NULL
  expect_error(pmed(ex, method = "plugin"), "additive single-mediator")
  expect_error(pmed(ex, method = "plugin"), "`X:M`", fixed = TRUE)
})

# ---- Test 9: sensitivity ----------------------------------------------------
test_that("pmed_probability_sensitivity() stops with the V1 message on an interaction result and its extract", {
  dat <- xm_dgp(n = 800L)
  res <- xm_pmed(dat, c(x_ref = 0, x_value = 1), "x_value", n_sim = 500L, seed = 1L)
  v1 <- paste0("Treatment-by-mediator interactions are not supported in V1: ",
               "pmed_probability_sensitivity() needs an additive model.")
  e1 <- expect_error(pmed_probability_sensitivity(res), v1, fixed = TRUE)
  e2 <- expect_error(pmed_probability_sensitivity(res@source_extract), v1, fixed = TRUE)
  for (e in list(e1, e2)) {
    expect_false(grepl("Can't find property|unweighted fits only", conditionMessage(e)))
  }
})

test_that(".design_column() returns the product for X:M and M:X, not the range operator", {
  d <- data.frame(X = c(0.5, 1.5, -2, 3), M = c(2, 4, 1.5, -1), Z = c("a", "b", "a", "b"))
  # As a range, 0.5:2 would give 0.5, 1.5 (length 2): never the product.
  expect_equal(.design_column("X:M", d), d$X * d$M)
  expect_equal(.design_column("M:X", d), d$X * d$M)
  expect_error(.design_column("X:Q", d), "cannot rebuild the model column")
  # Existing stops are kept: a numeric column literally named "X:M" is ambiguous.
  d2 <- d
  d2[["X:M"]] <- c(9, 8, 7, 6)
  expect_error(.design_column("X:M", d2), "cannot tell whether")
})

test_that("a bare marked extract rebuilds its design with the product column", {
  dat <- xm_dgp(n = 300L)
  ex <- .xm_as_mediation(xm_extract(dat), "x_value")
  expect_null(attr(ex, "probmed_design"))
  des <- .design_matrices(ex)
  expect_true("X:M" %in% colnames(des$y))
  expect_equal(unname(des$y[, "X:M"]), dat$X * dat$M)
  ref <- stats::model.matrix(Y ~ X + M + X:M, dat)
  expect_equal(unname(des$y), unname(ref), ignore_attr = TRUE)
  exm <- .xm_as_mediation(xm_extract(dat, formula_y = Y ~ M * X), "x_value")
  expect_equal(unname(.design_matrices(exm)$y[, "M:X"]), dat$X * dat$M)
})

# ---- Slice 2, T2: parametric bootstrap ----------------------------------------
# Draw-mean check: the mean of the draws is within 3 bootstrap SE of the target.
xm_expect_draw_mean <- function(draws, target, label) {
  draws <- draws[is.finite(draws)]
  se <- stats::sd(draws) / sqrt(length(draws))
  expect_lt(abs(mean(draws) - target), 3 * se, label = label)
}

test_that("parametric bootstrap draws center on the closed form, both holds and contrasts", {
  skip_on_cran()
  dat <- xm_dgp()
  fp <- xm_fit_parts(dat)
  for (cn in names(xm_contrasts)) for (hold in c("x_value", "x_ref")) {
    ct <- xm_contrasts[[cn]]
    h <- xm_held(ct, hold)
    res <- xm_pmed(dat, ct, hold, method = "parametric_bootstrap",
                   n_boot = 300L, n_sim = 4000L, seed = 21L)
    cf <- xm_closed_form(fp$a, fp$b, fp$d, h, ct[["x_value"]] - ct[["x_ref"]],
                         fp$sigma_m, fp$sigma_y)
    lab <- paste(cn, hold)
    xm_expect_draw_mean(res@boot_estimates, cf, lab)
    # The point estimate is the draw mean, so it sits on the plugin value too.
    plug <- xm_pmed(dat, ct, hold, n_sim = 2e5, seed = 3L)
    expect_lt(abs(res@estimate - plug@estimate), 0.02, label = lab)
    # IE draws center on a * theta_M(h).
    xm_expect_draw_mean(res@ie_boot_estimates, fp$a * (fp$b + fp$d * h), lab)
    expect_identical(res@diagnostics$outcome_treatment_level, h)
    expect_true(res@diagnostics$interaction)
    expect_true(all(is.finite(c(res@ci_lower, res@ci_upper))))
  }
})

test_that("parametric bootstrap works for both label orders and a main-effect covariate", {
  dat <- xm_dgp(n = 1500L)
  ct <- c(x_ref = 0, x_value = 1)
  for (fy in list(Y ~ M * X, Y ~ X + M + C + X:M, Y ~ M * X + C)) {
    fm <- if (any(all.vars(fy) == "C")) M ~ X + C else M ~ X
    res <- pmed(fy, formula_m = fm, data = dat, treatment = "X", mediator = "M",
                x_ref = 0, x_value = 1, method = "parametric_bootstrap",
                n_boot = 60L, n_sim = 1000L, seed = 4L)
    expect_true(all(is.finite(res@boot_estimates)))
    expect_true(all(is.finite(res@ie_boot_estimates)))
    plug <- pmed(fy, formula_m = fm, data = dat, treatment = "X", mediator = "M",
                 x_ref = 0, x_value = 1, method = "plugin", n_sim = 1e5, seed = 4L)
    expect_lt(abs(res@estimate - plug@estimate), 0.05)
    expect_lt(abs(res@ie_estimate - plug@ie_estimate), 0.05)
  }
})

test_that("a stale-marker extract reused with parametric bootstrap recomputes h", {
  skip_on_cran()
  dat <- xm_dgp(n = 3000L)
  res1 <- xm_pmed(dat, c(x_ref = 0, x_value = 1), "x_value",
                  method = "parametric_bootstrap", n_boot = 200L, n_sim = 4000L, seed = 5L)
  re <- pmed(res1@source_extract, x_value = 2, method = "parametric_bootstrap",
             n_boot = 200L, n_sim = 4000L, seed = 5L)
  fresh <- xm_pmed(dat, c(x_ref = 0, x_value = 2), "x_value",
                   method = "parametric_bootstrap", n_boot = 200L, n_sim = 4000L, seed = 5L)
  expect_equal(re@estimate, fresh@estimate, tolerance = 1e-12)
  expect_equal(re@boot_estimates, fresh@boot_estimates, tolerance = 1e-12)
  expect_identical(re@diagnostics$outcome_treatment_level, 2)
  expect_gt(abs(re@estimate - res1@estimate), 0.01)
})

# ---- Slice 2, T3: nonparametric bootstrap (spec test 10) ----------------------
test_that("nonparametric bootstrap draws center on the closed form, both holds and contrasts", {
  skip_on_cran()
  dat <- xm_dgp()
  fp <- xm_fit_parts(dat)
  for (cn in names(xm_contrasts)) for (hold in c("x_value", "x_ref")) {
    ct <- xm_contrasts[[cn]]
    h <- xm_held(ct, hold)
    res <- xm_pmed(dat, ct, hold, method = "nonparametric_bootstrap",
                   n_boot = 200L, n_sim = 4000L, seed = 31L)
    cf <- xm_closed_form(fp$a, fp$b, fp$d, h, ct[["x_value"]] - ct[["x_ref"]],
                         fp$sigma_m, fp$sigma_y)
    lab <- paste(cn, hold)
    expect_true(res@converged, label = lab)
    expect_true(all(is.finite(res@boot_estimates)), label = lab)
    xm_expect_draw_mean(res@boot_estimates, cf, lab)
    xm_expect_draw_mean(res@ie_boot_estimates, fp$a * (fp$b + fp$d * h), lab)
    plug <- xm_pmed(dat, ct, hold, n_sim = 2e5, seed = 3L)
    expect_lt(abs(res@estimate - plug@estimate), 0.02, label = lab)
    expect_identical(res@diagnostics$outcome_treatment_level, h)
    expect_true(all(is.finite(c(res@ci_lower, res@ci_upper))))
  }
})

test_that("nonparametric bootstrap runs for both label orders, a covariate and a bare extract", {
  dat <- xm_dgp(n = 1500L)
  ct <- c(x_ref = 0, x_value = 1)
  for (fy in list(Y ~ M * X, Y ~ X + M + C + X:M, Y ~ M * X + C)) {
    fm <- if (any(all.vars(fy) == "C")) M ~ X + C else M ~ X
    res <- pmed(fy, formula_m = fm, data = dat, treatment = "X", mediator = "M",
                x_ref = 0, x_value = 1, method = "nonparametric_bootstrap",
                n_boot = 40L, n_sim = 1000L, seed = 6L)
    expect_true(all(is.finite(res@boot_estimates)))
    plug <- pmed(fy, formula_m = fm, data = dat, treatment = "X", mediator = "M",
                 x_ref = 0, x_value = 1, method = "plugin", n_sim = 1e5, seed = 6L)
    expect_lt(abs(res@estimate - plug@estimate), 0.05)
    expect_lt(abs(res@ie_estimate - plug@ie_estimate), 0.05)
  }
  # A bare extract (no stored design) rebuilds X:M and M:X from the data.
  for (fy in list(Y ~ X + M + X:M, Y ~ M * X)) {
    ix <- xm_extract(dat, formula_y = fy)
    expect_null(attr(.xm_as_mediation(ix), "probmed_design"))
    res <- pmed(ix, x_ref = 0, x_value = 1, method = "nonparametric_bootstrap",
                n_boot = 40L, n_sim = 1000L, seed = 6L)
    expect_true(all(is.finite(res@boot_estimates)))
    plug <- pmed(ix, x_ref = 0, x_value = 1, method = "plugin", n_sim = 1e5, seed = 6L)
    expect_lt(abs(res@estimate - plug@estimate), 0.05)
    expect_lt(abs(res@ie_estimate - plug@ie_estimate), 0.05)
  }
})

test_that("a bare extract and a formula fit give the same nonparametric draws", {
  dat <- xm_dgp(n = 800L)
  a <- pmed(xm_extract(dat), x_ref = 0, x_value = 2, method = "nonparametric_bootstrap",
            n_boot = 30L, n_sim = 500L, seed = 8L)
  b <- xm_pmed(dat, c(x_ref = 0, x_value = 2), "x_value",
               method = "nonparametric_bootstrap", n_boot = 30L, n_sim = 500L, seed = 8L)
  expect_equal(a@boot_estimates, b@boot_estimates, tolerance = 1e-10)
  expect_equal(a@ie_boot_estimates, b@ie_boot_estimates, tolerance = 1e-10)
})

test_that("a stale-marker extract reused with nonparametric bootstrap recomputes h", {
  skip_on_cran()
  dat <- xm_dgp(n = 3000L)
  res1 <- xm_pmed(dat, c(x_ref = 0, x_value = 1), "x_value",
                  method = "nonparametric_bootstrap", n_boot = 100L, n_sim = 4000L, seed = 5L)
  re <- pmed(res1@source_extract, x_value = 2, method = "nonparametric_bootstrap",
             n_boot = 100L, n_sim = 4000L, seed = 5L)
  fresh <- xm_pmed(dat, c(x_ref = 0, x_value = 2), "x_value",
                   method = "nonparametric_bootstrap", n_boot = 100L, n_sim = 4000L, seed = 5L)
  expect_equal(re@boot_estimates, fresh@boot_estimates, tolerance = 1e-12)
  expect_identical(re@diagnostics$outcome_treatment_level, 2)
  expect_gt(abs(re@estimate - res1@estimate), 0.01)
})

# ---- Slice 2, T4: family contract and probmed's own data guard ----------------
test_that("medfit rejects an interaction with a non-Gaussian or non-identity family (pinned contract)", {
  set.seed(77)
  n <- 600L
  d <- data.frame(X = stats::rnorm(n))
  d$Mb <- stats::rbinom(n, 1, stats::plogis(0.5 * d$X))
  d$Mp <- stats::rpois(n, exp(0.2 + 0.3 * d$X))
  d$Ml <- exp(0.2 + 0.3 * d$X + 0.2 * stats::rnorm(n))
  d$Yb <- stats::rbinom(n, 1, stats::plogis(0.3 * d$X + 0.4 * d$Mb))
  d$Y <- 0.3 * d$X + 0.2 * d$Ml + stats::rnorm(n)
  fits <- list(
    binomial_mediator = function() {
      d$Y <- 0.3 * d$X + 0.4 * d$Mb + stats::rnorm(n)
      medfit::extract_mediation(stats::glm(Mb ~ X, binomial(), d), treatment = "X",
        mediator = "Mb", model_y = stats::lm(Y ~ X * Mb, d), data = d)
    },
    binomial_outcome = function() {
      d$M <- 0.5 * d$X + stats::rnorm(n)
      medfit::extract_mediation(stats::lm(M ~ X, d), treatment = "X", mediator = "M",
        model_y = stats::glm(Yb ~ X * M, binomial(), d), data = d)
    },
    poisson_mediator = function() {
      medfit::extract_mediation(stats::glm(Mp ~ X, poisson(), d), treatment = "X",
        mediator = "Mp", model_y = stats::lm(Y ~ X * Mp, d), data = d)
    },
    log_link_gaussian_mediator = function() {
      medfit::extract_mediation(stats::glm(Ml ~ X, gaussian(link = "log"), d),
        treatment = "X", mediator = "Ml",
        model_y = stats::lm(Y ~ X * Ml, d), data = d)
    }
  )
  for (nm in names(fits)) {
    expect_error(fits[[nm]](), "Four-way decomposition", info = nm)
  }
})

xm_modified <- function(...) {
  ix <- xm_extract(xm_dgp(n = 300L))
  args <- list(...)
  for (nm in names(args)) {
    if (nm %in% c("M", "Y")) {
      d <- ix@data
      d[[nm]] <- args[[nm]](d[[nm]])
      ix@data <- d
    } else {
      # Bypass the S7 validator, which rejects NA and negative scales.
      attr(ix, nm) <- args[[nm]]
    }
  }
  ix
}

test_that("probmed's guard stops a binary or non-numeric mediator or outcome with an interaction", {
  msg <- "linear-probability fit of a binary mediator or outcome with an interaction is not supported"
  bad <- list(
    binary_mediator = xm_modified(M = function(v) as.numeric(v > 0)),
    binary_outcome = xm_modified(Y = function(v) as.numeric(v > 0)),
    factor_mediator = xm_modified(M = function(v) factor(v > 0)),
    logical_outcome = xm_modified(Y = function(v) v > 0),
    character_mediator = xm_modified(M = function(v) as.character(v > 0))
  )
  for (nm in names(bad)) {
    e <- expect_error(.xm_as_mediation(bad[[nm]]), msg, fixed = TRUE, info = nm)
    expect_match(conditionMessage(e), "GitHub #192", fixed = TRUE, info = nm)
    expect_error(pmed(bad[[nm]], method = "plugin"), msg, fixed = TRUE, info = nm)
  }
})

test_that("probmed's guard stops a missing or non-positive residual scale", {
  for (val in list(NA_real_, NaN, Inf, 0, -1)) {
    expect_error(.xm_as_mediation(xm_modified(sigma_m = val)),
                 "residual standard deviation", info = format(val))
    expect_error(.xm_as_mediation(xm_modified(sigma_y = val)),
                 "residual standard deviation", info = format(val))
  }
})

test_that("the guard leaves the Gaussian DGP untouched and counts only non-missing values", {
  ix <- xm_extract(xm_dgp(n = 300L))
  expect_s3_class(.xm_as_mediation(ix), "S7_object")
  expect_true(.xm_check_continuous(ix))
  d <- ix@data
  d$M[1:3] <- NA
  ix@data <- d
  expect_true(.xm_check_continuous(ix))
  d$M <- c(rep(0, 100), rep(1, 100), rep(NA, nrow(d) - 200L))
  ix@data <- d
  expect_error(.xm_check_continuous(ix), "not supported")
})

# ---- Slice 2 review: the bootstraps must carry the interaction draw's spread ---
# Delta-method SD of IE(h) = a (b + d h) from the fitted coefficients and their
# vcov: gradient (b + d h, a, a h) for (a, b, d). The mediator equation and the
# outcome equation are fitted separately, so the (a, (b, d)) covariance block is 0.
xm_ie_delta_sd <- function(dat, h) {
  fm <- stats::lm(M ~ X, dat)
  fy <- stats::lm(Y ~ X + M + X:M, dat)
  a <- unname(stats::coef(fm)["X"])
  b <- unname(stats::coef(fy)["M"])
  d <- unname(stats::coef(fy)["X:M"])
  va <- stats::vcov(fm)["X", "X"]
  vby <- stats::vcov(fy)[c("M", "X:M"), c("M", "X:M")]
  g_by <- c(a, a * h)
  sqrt((b + d * h)^2 * va + drop(t(g_by) %*% vby %*% g_by))
}

# A wide contrast (x_ref = 0, x_value = 3) at outcome_treatment = "x_value" holds h = 3, so
# d enters theta_M(h) with weight 3 and its draw matters. Freezing d at its estimate
# puts the ratio sd / delta-method SD near 0.82 for both bootstraps. Parametric: the
# ratio targets 1 (over 40 seeds mean 0.996, min 0.950), band [0.90, 1.10].
# Nonparametric: resampling rows targets a variance near the sandwich, not the OLS
# vcov, so on this data the ratio sits lower (40 seeds: mean 0.943, SD 0.017, min
# 0.920; a hand-written pairs bootstrap gives 0.947), band [0.88, 1.08]. Both bands
# exclude the frozen-d mutant (about 0.81 to 0.83).
test_that("bootstrap IE spread matches the delta-method SD, so the d draw is used", {
  skip_on_cran()
  dat <- xm_dgp(n = 1500L)
  ct <- c(x_ref = 0, x_value = 3)
  want <- xm_ie_delta_sd(dat, h = ct[["x_value"]])
  for (m in c("parametric_bootstrap", "nonparametric_bootstrap")) {
    res <- xm_pmed(dat, ct, "x_value", method = m, n_boot = 1500L,
                   n_sim = 300L, seed = 31L)
    ratio <- stats::sd(res@ie_boot_estimates) / want
    band <- if (m == "parametric_bootstrap") c(0.90, 1.10) else c(0.88, 1.08)
    expect_gt(ratio, band[1], label = paste(m, "SD ratio"))
    expect_lt(ratio, band[2], label = paste(m, "SD ratio"))
  }
})

# ---- Slice 3, S3-T2: model_bootstrap (spec tests 5 and 6) --------------------
# One draw of .mb_draw() on a formula-built extract, with the interaction column
# refreshed from the simulated mediator. The returned design must hold the
# product, and eta_y must be built from that design: a refresh placed after
# eta_y returns the right dy but a stale eta_y.
xm_mb_draw <- function(formula_y, label, seed = 13L) {
  dat <- xm_dgp(n = 1500L)
  ex <- pmed(formula_y, formula_m = M ~ X, data = dat, treatment = "X",
             mediator = "M", method = "plugin", n_sim = 100L)@source_extract
  design <- .design_matrices(ex)
  co <- .split_coefs(ex@estimates, design)
  eta_m <- drop(design$m %*% co$m)
  set.seed(seed)
  dr <- .mb_draw(design, co, eta_m, ex@sigma_m, ex@sigma_y, stats::gaussian(),
                 stats::gaussian(), "X", "M", label = label)
  list(dr = dr, co = co, design = design)
}

test_that(".mb_draw() refreshes the interaction column before eta_y, both label orders", {
  for (case in list(list(Y ~ X + M + X:M, "X:M"), list(Y ~ M * X, "M:X"))) {
    h <- 1
    out <- xm_mb_draw(case[[1]], case[[2]])
    dr <- out$dr
    lab <- case[[2]]
    expect_true(is.na(dr$reason), info = lab)
    expect_identical(unname(dr$dy[, lab]), unname(dr$dy[, "X"] * dr$dy[, "M"]),
                     info = lab)
    # The mediator column really changed, so a stale product would differ.
    expect_gt(max(abs(dr$dy[, lab] - out$design$y[, lab])), 0.1, label = lab)
    expect_identical(dr$eta_y, drop(dr$dy %*% out$co$y), info = lab)
    theta <- dr$coef_y[["M"]] + dr$coef_y[[lab]] * h
    expect_true(is.finite(theta), info = lab)
  }
})

test_that("model_bootstrap reports ie_estimate = a * theta_M(h) exactly, h != 0 cells", {
  dat <- xm_dgp(n = 1500L)
  fp <- xm_fit_parts(dat)
  cells <- list(list("A", "x_value"), list("A", "x_ref"), list("B", "x_value"))
  for (cell in cells) {
    ct <- xm_contrasts[[cell[[1]]]]
    h <- xm_held(ct, cell[[2]])
    res <- xm_pmed(dat, ct, cell[[2]], method = "model_bootstrap",
                   n_boot = 20L, n_sim = 500L, seed = 3L)
    lab <- paste(cell, collapse = " ")
    expect_equal(res@ie_estimate, fp$a * (fp$b + fp$d * h), tolerance = 1e-12,
                 label = lab)
    expect_identical(res@diagnostics$outcome_treatment_level, h)
    expect_true(res@diagnostics$interaction)
  }
})

test_that("model_bootstrap IE draws center on ie_estimate (end to end)", {
  skip_on_cran()
  dat <- xm_dgp()
  for (cn in names(xm_contrasts)) {
    ct <- xm_contrasts[[cn]]
    res <- xm_pmed(dat, ct, "x_value", method = "model_bootstrap",
                   n_boot = 200L, n_sim = 2000L, seed = 17L)
    expect_identical(res@diagnostics$interval_status, "ok")
    xm_expect_draw_mean(res@ie_boot_estimates, res@ie_estimate, cn)
    expect_true(res@ci_lower < res@estimate && res@estimate < res@ci_upper,
                label = cn)
  }
})

# Delta-method SD of the closed-form P_med(h) over (a, b, d, Vm, Vy), with the
# (b, d) block of the outcome vcov and Var(V_hat) = 2 V^2 / df; the two
# equations are fitted separately, so the cross blocks are 0.
xm_pmed_delta_sd <- function(dat, h, delta) {
  fm <- stats::lm(M ~ X, dat)
  fy <- stats::lm(Y ~ X + M + X:M, dat)
  th <- c(unname(stats::coef(fm)["X"]), unname(stats::coef(fy)["M"]),
          unname(stats::coef(fy)["X:M"]), stats::sigma(fm)^2, stats::sigma(fy)^2)
  g <- function(t) {
    s <- t[2] + t[3] * h
    stats::pnorm(t[1] * delta * s / sqrt(2 * (s^2 * t[4] + t[5])))
  }
  grad <- vapply(1:5, function(j) {
    e <- replace(numeric(5), j, 1e-6 * max(1, abs(th[j])))
    (g(th + e) - g(th - e)) / (2 * e[j])
  }, numeric(1))
  v <- matrix(0, 5, 5)
  v[1, 1] <- stats::vcov(fm)["X", "X"]
  v[2:3, 2:3] <- stats::vcov(fy)[c("M", "X:M"), c("M", "X:M")]
  v[4, 4] <- 2 * th[4]^2 / fm$df.residual
  v[5, 5] <- 2 * th[5]^2 / fy$df.residual
  sqrt(drop(t(grad) %*% v %*% grad))
}

# Spread check: a raw slope in p_u alone keeps the center right (the control
# variate re-centers each draw on the point) but changes the spread. Contrast B
# at h = 2, n = 2000, n_boot = 400: over 8 seeds the SD ratio to the
# delta-method SD is 0.922 to 1.014 (mean 0.986) and 0.696 to 0.788 (mean 0.731)
# for the raw-slope mutant, so the band [0.88, 1.12] separates them. (With the
# parametric bootstrap SD as the reference at n_boot = 200 the two ranges
# overlapped: 0.83 to 1.09 against 0.66 to 0.86.)
test_that("model_bootstrap draw spread matches the delta-method SD (raw p_u slope fails)", {
  skip_on_cran()
  dat <- xm_dgp(n = 2000L)
  ct <- xm_contrasts$B
  ref <- xm_pmed_delta_sd(dat, h = ct[["x_value"]], delta = ct[["x_value"]] - ct[["x_ref"]])
  mb <- xm_pmed(dat, ct, "x_value", method = "model_bootstrap",
                n_boot = 400L, n_sim = 20000L, seed = 23L)
  ratio <- stats::sd(mb@boot_estimates) / ref
  expect_gt(ratio, 0.88)
  expect_lt(ratio, 1.12)
})

test_that("a stale-marker extract reused with model_bootstrap recomputes h", {
  skip_on_cran()
  dat <- xm_dgp(n = 3000L)
  res1 <- xm_pmed(dat, c(x_ref = 0, x_value = 1), "x_value",
                  method = "model_bootstrap", n_boot = 50L, n_sim = 2000L, seed = 5L)
  re <- pmed(res1@source_extract, x_value = 2, method = "model_bootstrap",
             n_boot = 50L, n_sim = 2000L, seed = 5L)
  fresh <- xm_pmed(dat, c(x_ref = 0, x_value = 2), "x_value",
                   method = "model_bootstrap", n_boot = 50L, n_sim = 2000L, seed = 5L)
  expect_equal(re@estimate, fresh@estimate, tolerance = 1e-12)
  expect_equal(re@boot_estimates, fresh@boot_estimates, tolerance = 1e-12)
  expect_equal(re@ie_estimate, fresh@ie_estimate, tolerance = 1e-12)
  expect_identical(re@diagnostics$outcome_treatment_level, 2)
  expect_gt(abs(re@estimate - res1@estimate), 0.01)
})

# ---- Slice 3, S3-T3: MBCO (spec tests 4, 6 and 10) ----------------------------
# The interval is the LR inversion with the interaction column centered at h,
# so the M coefficient of the outcome fit is theta_M(h). The oracle in
# helper-mbco.R works in the raw parameters with no centering.
xm_mbco_cache <- new.env(parent = emptyenv())
xm_mbco_cached <- function(contrast_name, outcome_treatment) {
  key <- paste(contrast_name, outcome_treatment)
  if (is.null(xm_mbco_cache[[key]])) {
    xm_mbco_cache[[key]] <- xm_pmed(xm_dgp(), xm_contrasts[[contrast_name]],
                                    outcome_treatment, method = "mbco")
  }
  xm_mbco_cache[[key]]
}

test_that("MBCO limits sit where the raw-parameter oracle LR equals the cutoff, all four cells", {
  skip_on_cran()
  skip_if_not_installed("nloptr")
  dat <- xm_dgp()
  o <- oracle_xm_setup(dat)
  crit <- stats::qchisq(0.95, df = 1)
  vm <- mean(stats::residuals(stats::lm(M ~ X, dat))^2)
  vy <- mean(stats::residuals(stats::lm(Y ~ X + M + X:M, dat))^2)
  for (cn in names(xm_contrasts)) for (hold in c("x_value", "x_ref")) {
    ct <- xm_contrasts[[cn]]
    h <- xm_held(ct, hold)
    delta <- ct[["x_value"]] - ct[["x_ref"]]
    lab <- paste(cn, hold)
    res <- xm_mbco_cached(cn, hold)
    # A failed inversion (NA limits) must fail loudly here, not in the oracle.
    expect_true(isTRUE(res@converged), label = lab)
    expect_identical(res@diagnostics$pmed$status, "ok", label = lab)
    expect_true(all(is.finite(c(res@ci_lower, res@ci_upper))), label = lab)
    # Point: the closed form at the fitted parameters with ML variances.
    cf <- xm_closed_form(o$a, o$b, o$d, h, delta, sqrt(vm), sqrt(vy))
    expect_lt(abs(res@estimate - cf), 1e-12, label = lab)
    expect_identical(res@diagnostics$outcome_treatment_level, h)
    for (lim in c(res@ci_lower, res@ci_upper)) {
      expect_lt(abs(oracle_xm_lr(o, lim, h, delta) - crit), 1e-6,
                label = paste(lab, "limit", format(lim, digits = 6)))
    }
  }
})

test_that("MBCO reports ie_estimate = a * theta_M(h) and a verified IE interval", {
  skip_on_cran()
  skip_if_not_installed("nloptr")
  fp <- xm_fit_parts(xm_dgp())
  for (cn in names(xm_contrasts)) for (hold in c("x_value", "x_ref")) {
    h <- xm_held(xm_contrasts[[cn]], hold)
    res <- xm_mbco_cached(cn, hold)
    lab <- paste(cn, hold)
    expect_equal(res@ie_estimate, fp$a * (fp$b + fp$d * h), tolerance = 1e-12,
                 label = lab)
    expect_true(isTRUE(res@diagnostics$ie$verified), label = lab)
    expect_true(res@ie_ci_lower < res@ie_estimate &&
                  res@ie_estimate < res@ie_ci_upper, label = lab)
  }
})

test_that("MBCO runs for the M:X order and a main-effect covariate (spec test 10)", {
  skip_on_cran()
  skip_if_not_installed("nloptr")
  dat <- xm_dgp(n = 1500L)
  ct <- c(x_ref = 0, x_value = 1)
  for (fy in list(Y ~ M * X, Y ~ X + M + C + X:M)) {
    fm <- if (any(all.vars(fy) == "C")) M ~ X + C else M ~ X
    res <- pmed(fy, formula_m = fm, data = dat, treatment = "X", mediator = "M",
                x_ref = 0, x_value = 1, method = "mbco")
    lab <- deparse(fy)
    expect_true(isTRUE(res@converged), label = lab)
    expect_true(res@ci_lower < res@estimate && res@estimate < res@ci_upper,
                label = lab)
    lm_m <- stats::lm(fm, dat)
    lm_y <- stats::lm(fy, dat)
    lab_xm <- grep(":", names(stats::coef(lm_y)), value = TRUE)
    theta <- stats::coef(lm_y)[["M"]] + stats::coef(lm_y)[[lab_xm]] * 1
    a <- stats::coef(lm_m)[["X"]]
    cf <- stats::pnorm(a * theta / sqrt(2 * (theta^2 * mean(stats::residuals(lm_m)^2) +
                                              mean(stats::residuals(lm_y)^2))))
    expect_lt(abs(res@estimate - cf), 1e-10, label = lab)
    expect_equal(res@ie_estimate, a * theta, tolerance = 1e-10, label = lab)
  }
})

test_that("X:M MBCO with a covariate equals an additive model with the column (X - h) * M", {
  skip_on_cran()
  skip_if_not_installed("nloptr")
  dat <- xm_dgp(n = 1500L)
  # In the additive fit the slope of M is theta_M(h) = b + d * h exactly.
  cells <- list(list(ct = c(x_ref = 0, x_value = 2), h = 2),
                list(ct = c(x_ref = -1, x_value = 1), h = 1))
  for (cell in cells) for (fy in list(Y ~ X + M + C + X:M, Y ~ M * X + C)) {
    ct <- cell$ct
    h <- cell$h
    lab <- paste(deparse(fy), "h =", h)
    dat$XMc <- (dat$X - h) * dat$M
    xm <- pmed(fy, formula_m = M ~ X + C, data = dat, treatment = "X",
               mediator = "M", x_ref = ct[["x_ref"]], x_value = ct[["x_value"]],
               outcome_treatment = "x_value", method = "mbco")
    additive <- function() {
      pmed(Y ~ X + M + C + XMc, formula_m = M ~ X + C, data = dat,
           treatment = "X", mediator = "M", x_ref = ct[["x_ref"]],
           x_value = ct[["x_value"]], method = "mbco")
    }
    # Users are stopped on this column (#219). Here it is the reference: at the
    # level h, holding (X - h) * M fixed leaves the slope theta_M(h) of M.
    expect_error(additive(), "`XMc` equals the product", fixed = TRUE)
    ad <- with_mocked_bindings(additive(),
                               .product_column_stop = function(extract) invisible(NULL))
    expect_true(isTRUE(xm@converged) && isTRUE(ad@converged), label = lab)
    expect_lt(abs(xm@estimate - ad@estimate), 1e-8, label = lab)
    expect_lt(abs(xm@ci_lower - ad@ci_lower), 1e-8, label = lab)
    expect_lt(abs(xm@ci_upper - ad@ci_upper), 1e-8, label = lab)
    expect_lt(abs(xm@ie_estimate - ad@ie_estimate), 1e-8, label = lab)
    expect_lt(abs(xm@ie_ci_lower - ad@ie_ci_lower), 1e-8, label = lab)
    expect_lt(abs(xm@ie_ci_upper - ad@ie_ci_upper), 1e-8, label = lab)
  }
})

test_that("a stale-marker extract reused with MBCO recomputes h", {
  skip_on_cran()
  skip_if_not_installed("nloptr")
  dat <- xm_dgp(n = 1500L)
  res1 <- xm_pmed(dat, c(x_ref = 0, x_value = 1), "x_value", method = "mbco")
  re <- pmed(res1@source_extract, x_value = 2, method = "mbco")
  fresh <- xm_pmed(dat, c(x_ref = 0, x_value = 2), "x_value", method = "mbco")
  expect_equal(c(re@estimate, re@ci_lower, re@ci_upper),
               c(fresh@estimate, fresh@ci_lower, fresh@ci_upper), tolerance = 1e-10)
  expect_equal(re@ie_estimate, fresh@ie_estimate, tolerance = 1e-12)
  expect_identical(re@diagnostics$outcome_treatment_level, 2)
  expect_gt(abs(re@estimate - res1@estimate), 0.01)
})

test_that("the MBCO near-null note names theta_M(h) for an interaction", {
  skip_on_cran()
  skip_if_not_installed("nloptr")
  dat <- xm_dgp(n = 1500L)
  res <- xm_pmed(dat, c(x_ref = 0, x_value = 1), "x_value", method = "mbco")
  d <- res@diagnostics
  d$pmed$near_double_null <- TRUE
  res@diagnostics <- d
  out <- paste(utils::capture.output(print(res)), collapse = "\n")
  expect_match(out, "near a = theta_M(h) = 0", fixed = TRUE)
  expect_false(grepl("near a = b = 0", out, fixed = TRUE))
})

test_that("the pre-release name `hold_at` stops in every method instead of being ignored", {
  dat <- xm_dgp(n = 400L)
  msg <- "`hold_at` was renamed `outcome_treatment`"
  expect_error(
    pmed(Y ~ X + M + X:M, formula_m = M ~ X, data = dat, treatment = "X",
         mediator = "M", hold_at = "x_ref", method = "plugin", n_sim = 200L),
    msg, fixed = TRUE)
  expect_error(pmed(xm_extract(dat), hold_at = "x_ref", method = "plugin", n_sim = 200L),
               msg, fixed = TRUE)
  marked <- pmed(xm_extract(dat), method = "plugin", n_sim = 200L, seed = 1L)@source_extract
  expect_error(pmed(marked, hold_at = "x_ref", method = "plugin", n_sim = 200L),
               msg, fixed = TRUE)
  # The parallel method does not pass through `.pmed_compute()`; it stops too.
  par <- extract_parallel(generate_parallel_data(n = 300))
  expect_error(pmed(par, hold_at = "x_ref", method = "plugin"), msg, fixed = TRUE)
  # Additive models are covered too: the old name never selects anything silently.
  expect_error(
    pmed(Y ~ X + M, formula_m = M ~ X, data = dat, treatment = "X",
         mediator = "M", hold_at = "x_value", method = "plugin", n_sim = 200L),
    msg, fixed = TRUE)
})

test_that("diagnostics carry the rule and the level under the new names only", {
  dat <- xm_dgp(n = 400L)
  res <- pmed(xm_extract(dat), x_ref = -1, x_value = 2, outcome_treatment = "x_ref",
              method = "plugin", n_sim = 200L, seed = 1L)
  expect_identical(res@diagnostics$outcome_treatment, "x_ref")
  expect_identical(res@diagnostics$outcome_treatment_level, -1)
  expect_false(any(c("hold_at", "held_at") %in% names(res@diagnostics)))
  expect_setequal(names(attr(res@source_extract, "probmed_xm")),
                  c("label", "outcome_treatment"))
})

test_that("a bare interaction extract must be verified as an unweighted fit without an offset", {
  dat <- xm_dgp(n = 600L)
  dat$F <- factor(rep(c("a", "b", "c"), length.out = nrow(dat)))
  dat$w <- stats::runif(nrow(dat), 0.2, 3)
  dat$o <- 0.5 * dat$M # a column: medfit after 0.27.0 refuses offset(0.5 * M) itself (medfit #798)
  why <- "does not reproduce this extract"
  why_na <- "an unweighted refit from the stored data could not be run"
  fm <- stats::lm(M ~ X + F, dat)
  # A factor covariate is rebuilt from the stored data (#209), so weights or an
  # offset with one are caught as a mismatch.
  w_out <- medfit::extract_mediation(fm, treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M + X:M + F, dat, weights = w), data = dat)
  expect_error(pmed(w_out, method = "plugin", n_sim = 200L), why, fixed = TRUE)
  off <- medfit::extract_mediation(fm, treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M + X:M + F + offset(o), dat), data = dat)
  expect_error(pmed(off, method = "plugin", n_sim = 200L), why, fixed = TRUE)
  # The valid factor fit passes and equals the formula interface.
  ok_f <- medfit::extract_mediation(fm, treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M + X:M + F, dat), data = dat)
  ref <- pmed(Y ~ X + M + X:M + F, formula_m = M ~ X + F, data = dat, treatment = "X",
              mediator = "M", method = "plugin", n_sim = 200L, seed = 1)
  expect_identical(pmed(ok_f, method = "plugin", n_sim = 200L, seed = 1)@estimate, ref@estimate)
  # A poly() term cannot be rebuilt; that must not pass.
  dat$Z <- stats::rnorm(nrow(dat))
  pol <- medfit::extract_mediation(stats::lm(M ~ X + poly(Z, 2), dat), treatment = "X",
    mediator = "M", model_y = stats::lm(Y ~ X + M + X:M, dat), data = dat)
  expect_error(pmed(pol, method = "plugin", n_sim = 200L), why_na, fixed = TRUE)
  # Without a factor the check is conclusive and an offset still stops.
  off2 <- medfit::extract_mediation(stats::lm(M ~ X, dat), treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ X + M + X:M + offset(o), dat), data = dat)
  expect_error(pmed(off2, method = "plugin", n_sim = 200L), why, fixed = TRUE)
  # A no-intercept outcome model is not reproduced by the refit either.
  noint <- medfit::extract_mediation(stats::lm(M ~ X, dat), treatment = "X", mediator = "M",
    model_y = stats::lm(Y ~ 0 + X + M + X:M, dat), data = dat)
  expect_error(pmed(noint, method = "plugin", n_sim = 200L), why, fixed = TRUE)
  # The message points to the formula interface, which fits both models itself.
  expect_error(pmed(off, method = "plugin", n_sim = 200L), "formula interface", fixed = TRUE)
})

test_that("the formula interface accepts a factor covariate with an interaction under every method", {
  dat <- xm_dgp(n = 400L)
  dat$F <- factor(rep(c("a", "b", "c"), length.out = nrow(dat)))
  for (m in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco",
              "model_bootstrap")) {
    res <- pmed(Y ~ X + M + X:M + F, formula_m = M ~ X + F, data = dat, treatment = "X",
                mediator = "M", method = m, n_boot = 20L, n_sim = 500L, seed = 1L)
    expect_true(is.finite(res@estimate), info = m)
    expect_true(isTRUE(res@diagnostics$interaction), info = m)
  }
})

test_that("the refit check compares every coefficient, so an offset or weights that move only d stop", {
  dat <- xm_dgp(n = 600L)
  why <- "does not reproduce this extract"
  fm <- stats::lm(M ~ X, dat)
  # An offset on X*M shifts only the interaction coefficient d: a, b and both SDs are unchanged.
  dat$o <- 0.5 * dat$X * dat$M
  fy_off <- stats::lm(Y ~ X + M + X:M + offset(o), dat)
  fy_ref <- stats::lm(Y ~ X + M + X:M, dat)
  expect_equal(unname(stats::coef(fy_off)["M"]), unname(stats::coef(fy_ref)["M"]), tolerance = 1e-10)
  expect_equal(stats::sigma(fy_off), stats::sigma(fy_ref), tolerance = 1e-10)
  off <- medfit::extract_mediation(fm, treatment = "X", mediator = "M", model_y = fy_off, data = dat)
  expect_error(pmed(off, method = "plugin", n_sim = 200L), why, fixed = TRUE)
  # Weights in the treated arm only (binary X) change the treated-arm slope b + d, not b.
  bdat <- dat
  bdat$X <- as.numeric(bdat$X > stats::median(bdat$X))
  bdat$w <- ifelse(bdat$X == 1, stats::runif(nrow(bdat), 0.2, 3), 1)
  fy_w <- stats::lm(Y ~ X + M + X:M, bdat, weights = w)
  fy_u <- stats::lm(Y ~ X + M + X:M, bdat)
  expect_equal(unname(stats::coef(fy_w)["M"]), unname(stats::coef(fy_u)["M"]), tolerance = 1e-8)
  arm <- medfit::extract_mediation(stats::lm(M ~ X, bdat), treatment = "X", mediator = "M",
                                   model_y = fy_w, data = bdat)
  expect_error(pmed(arm, method = "plugin", n_sim = 200L), why, fixed = TRUE)
  # The unmodified fit still passes, with the same estimate as the formula interface.
  ok <- medfit::extract_mediation(fm, treatment = "X", mediator = "M", model_y = fy_ref, data = dat)
  via_ex <- pmed(ok, method = "plugin", n_sim = 2000L, seed = 3L)
  via_f <- pmed(Y ~ X + M + X:M, formula_m = M ~ X, data = dat, treatment = "X", mediator = "M",
                method = "plugin", n_sim = 2000L, seed = 3L)
  expect_equal(via_ex@estimate, via_f@estimate, tolerance = 1e-12)
})

test_that("the formula interface stops when a reserved column name supplies weights or an offset", {
  dat <- xm_dgp(n = 200L)
  dat[["(weights)"]] <- stats::runif(nrow(dat), 0.2, 3)
  dat[["(offset)"]] <- dat$M
  msg <- "prior weights or an offset"
  expect_error(pmed(Y ~ X + M + X:M + `(weights)`, formula_m = M ~ X, data = dat, treatment = "X",
                    mediator = "M", method = "plugin", n_sim = 200L), msg, fixed = TRUE)
  expect_error(pmed(Y ~ X + M + `(offset)`, formula_m = M ~ X, data = dat, treatment = "X",
                    mediator = "M", method = "plugin", n_sim = 200L), msg, fixed = TRUE)
  expect_error(pmed(Y ~ X + M, formula_m = M ~ X + `(weights)`, data = dat, treatment = "X",
                    mediator = "M", method = "plugin", n_sim = 200L), msg, fixed = TRUE)
  # The columns are inert when no formula uses them.
  expect_no_error(pmed(Y ~ X + M + X:M, formula_m = M ~ X, data = dat, treatment = "X",
                       mediator = "M", method = "plugin", n_sim = 200L))
})

test_that("the refit check rejects reserved columns, a changed covariance and a robust covariance", {
  dat <- xm_dgp(n = 400L)
  why <- "does not reproduce this extract"
  fm <- stats::lm(M ~ X, dat)
  # lm() turns a formula term named `(weights)` or `(offset)` into weights or an
  # offset, and so would the refit; the check must not accept its own reuse.
  dat[["(weights)"]] <- stats::runif(nrow(dat), 0.2, 3)
  dat[["(offset)"]] <- 0.5 * dat$M
  for (term in c("`(weights)`", "`(offset)`")) {
    fy <- stats::lm(stats::as.formula(paste("Y ~ X + M + X:M +", term)), dat)
    ex <- medfit::extract_mediation(fm, treatment = "X", mediator = "M", model_y = fy, data = dat)
    expect_error(pmed(ex, method = "plugin", n_sim = 200L), why, fixed = TRUE, info = term)
  }
  ok <- medfit::extract_mediation(fm, treatment = "X", mediator = "M",
                                  model_y = stats::lm(Y ~ X + M + X:M, dat), data = dat)
  expect_no_error(pmed(ok, method = "plugin", n_sim = 200L))
  # Same coefficients and SDs, but a different covariance block, still stops.
  V <- ok@vcov
  yn <- grep("^y_", rownames(V))
  V2 <- V
  V2[yn, yn] <- 2 * V[yn, yn]
  scaled <- ok
  scaled@vcov <- V2
  expect_error(pmed(scaled, method = "plugin", n_sim = 200L), why, fixed = TRUE)
  # A nonzero cross-equation block is not two separate least-squares fits.
  mn <- grep("^m_", rownames(V))
  V3 <- V
  V3[mn[2], yn[2]] <- V3[yn[2], mn[2]] <- 0.1 * sqrt(V[mn[2], mn[2]] * V[yn[2], yn[2]])
  crossed <- ok
  crossed@vcov <- V3
  expect_error(pmed(crossed, method = "plugin", n_sim = 200L), why, fixed = TRUE)
  # A robust (here inflated) covariance matrix is not the one the formula interface would use.
  hc <- medfit::extract_mediation(fm, treatment = "X", mediator = "M",
                                  model_y = stats::lm(Y ~ X + M + X:M, dat), data = dat,
                                  vcov_fun = function(m) 1.5 * stats::vcov(m))
  expect_error(pmed(hc, method = "plugin", n_sim = 200L), why, fixed = TRUE)
})

test_that("the formula interface refits a Gaussian identity family with the standard family", {
  dat <- xm_dgp(n = 300L)
  # A modified initializer can set an offset inside glm.fit() that glm() does not report.
  fam <- stats::gaussian()
  # The offset is on the last model-matrix column, X:M, so it moves d (a
  # constant offset would move only the intercept, which cancels in P_med).
  fam$initialize <- expression({ n <- rep.int(1, nobs); mustart <- y; offset <- 0.5 * x[, ncol(x)] })
  args <- list(Y ~ X + M + X:M, formula_m = M ~ X, data = dat, treatment = "X",
               mediator = "M", method = "plugin", n_sim = 2000L, seed = 4L)
  std <- do.call(pmed, args)
  fit <- stats::glm(Y ~ X + M + X:M, data = dat, family = fam)
  expect_null(fit$offset)
  expect_gt(abs(stats::coef(fit)[["X:M"]] -
                stats::coef(stats::lm(Y ~ X + M + X:M, dat))[["X:M"]]), 0.4)
  mod <- do.call(pmed, c(args, list(family_y = fam)))
  expect_identical(mod@estimate, std@estimate)
  expect_identical(mod@ie_estimate, std@ie_estimate)
})
