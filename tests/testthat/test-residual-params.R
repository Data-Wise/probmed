# medfit's record of the residual variances of an SEM: `residual_params` (tasks/SPEC-0.14.0-2027-01-01.md, "The record of the variances").

rp_one <- function(d, model, ..., standardized = FALSE, mediator = "M1") {
  f <- suppressMessages(suppressWarnings(lavaan::sem(model, d, ...)))
  suppressWarnings(suppressMessages(medfit::extract_mediation(
    f, treatment = "X", mediator = mediator, outcome = "Y", standardized = standardized
  )))
}
rp_hit <- function(w) any(mc_has(w, "probmed_fixed_residual_sd"))
one <- "M1 ~ X + C1\nY ~ X + M1 + C2"

test_that("medfit's mark decides whether an extract is standardized", {
  rp_skip()
  d <- mc_data(k = 2)
  z <- as.data.frame(scale(d))
  two <- "M1 ~ e*X\nM2 ~ e*X\nY ~ X + M1 + M2"
  # Recognized by nothing else: no covariance, and columns with an SD of 1.
  std <- mc_sem(z, two, 2, standardized = TRUE)$ex
  expect_false(.standardized_parallel(rp_without(std)))
  for (m in c("parametric_bootstrap", "nonparametric_bootstrap", "mbco")) {
    expect_error(suppressMessages(pmed(std, method = m, n_boot = 5)), "standardized", info = m)
  }
  expect_no_error(suppressMessages(mc_quiet(std, method = "plugin")))
  # The mark also ends false stops: what the numbers look like does not count.
  raw <- mc_sem(d, mc_model(2), 2)$ex
  marked <- raw
  marked@a_paths <- std@a_paths
  marked@sigma_mediators <- std@sigma_mediators
  expect_false(.standardized_parallel(marked))
  # One mediator, every path labeled like medfit's names: the methods that refit need raw columns.
  lab <- "M1 ~ m_X*X\nY ~ y_X*X + y_M1*M1"
  expect_error(suppressMessages(pmed(rp_one(z, lab, standardized = TRUE), method = "nonparametric_bootstrap", n_boot = 5)), "standardized")
  expect_no_error(mc_quiet(rp_one(z, lab), method = "nonparametric_bootstrap", n_boot = 20, seed = 1))
})

test_that("one mediator: a standardized extract stops under medfit's names as labels too, and the advice gives the same P_med", {
  rp_skip()
  d <- mc_data(k = 2)
  lab <- "M1 ~ m_X*X\nY ~ y_X*X + y_M1*M1"
  std <- rp_one(d, lab, standardized = TRUE)
  raw <- rp_one(d, lab)
  for (ex in list(std, rp_without(std))) {
    for (m in c("parametric_bootstrap", "nonparametric_bootstrap", "mbco", "model_bootstrap")) {
      expect_error(suppressMessages(pmed(ex, method = m, n_boot = 5)), "without `standardized = TRUE`", fixed = TRUE, info = m)
    }
  }
  sd_n <- sqrt(mean((d$X - mean(d$X))^2))
  expect_equal(suppressMessages(mc_quiet(std, method = "plugin"))@estimate,
               mc_quiet(raw, method = "plugin", x_ref = 0, x_value = sd_n)@estimate, tolerance = 1e-6)
  # Raw extracts with these labels run, also of z scores.
  for (ex in list(raw, rp_without(raw), rp_without(rp_one(as.data.frame(scale(d)), lab)))) {
    expect_no_error(mc_quiet(ex, n_boot = 5, seed = 1))
  }
})

test_that("a standardized extract says that the contrast is in standard deviations", {
  rp_skip()
  d <- mc_data(k = 2)
  count <- function(ex, ...) {
    n <- 0L
    withCallingHandlers(mc_quiet(ex, ...), probmed_standardized_units = function(m) {
      n <<- n + 1L
      expect_match(conditionMessage(m), "standard deviation", fixed = TRUE)
      invokeRestart("muffleMessage")
    })
    n
  }
  expect_identical(count(mc_sem(d, mc_model(2, "M1 ~~ M2"), 2, standardized = TRUE)$ex, method = "plugin"), 1L)
  expect_identical(count(mc_sem(d, mc_model(2, "M1 ~~ M2"), 2)$ex, method = "plugin"), 0L)
  expect_identical(count(rp_one(d, one, standardized = TRUE), method = "plugin"), 1L)
  expect_identical(count(rp_one(d, one), method = "plugin"), 0L)
})

test_that("a latent variable that adds to any residual variance in P_med stops", {
  rp_skip()
  d <- mc_data(200, k = 2)
  two <- "M1 ~ X\nM2 ~ X\nY ~ X + M1 + M2\nM1 ~~ M2"
  models <- list(
    m1 = paste0("F =~ 1*M1\nF ~~ 0.3*F\nM1 ~~ M1\n", two), m1_all = paste0("F =~ 1*M1\nM1 ~~ 0*M1\n", two),
    y = paste0("F =~ 1*Y\nF ~~ 0.3*F\nY ~~ Y\n", two)
  )
  for (i in names(models)) {
    ex <- mc_sem(d, models[[i]], 2)$ex
    for (m in c("plugin", "parametric_bootstrap", "nonparametric_bootstrap", "mbco")) {
      expect_error(pmed(ex, method = m, n_boot = 5), class = "probmed_latent_covariance", info = paste(i, m))
    }
  }
  # One mediator: a part of its variance in the latent variable.
  ex <- rp_one(d, "F =~ 1*M1\nF ~~ 0.3*F\nM1 ~~ M1\nM1 ~ X\nY ~ X + M1")
  expect_error(pmed(ex, method = "plugin"), class = "probmed_latent_covariance")
  # Nothing added: a variance held at 0, and a latent variable with its own indicators.
  none <- mc_sem(d, paste0("F =~ 1*M1\nF ~~ 0*F\nM1 ~~ M1\n", two), 2)$ex
  expect_equal(mc_quiet(none, method = "plugin")@estimate, mc_quiet(mc_sem(d, two, 2)$ex, method = "plugin")@estimate, tolerance = 1e-4)
  U <- stats::rnorm(200)
  for (j in 1:3) d[[paste0("I", j)]] <- U + stats::rnorm(200)
  expect_no_error(mc_quiet(rp_one(d, "F =~ I1 + I2 + I3\nM1 ~ X + F\nY ~ X + M1 + F"), method = "plugin"))
  expect_no_error(mc_quiet(rp_one(transform(d, M1 = NULL), "F =~ I1 + I2 + I3\nF ~ X\nY ~ X + F", mediator = "F"), method = "plugin"))
})

test_that("one mediator: a label on a variance changes nothing, and a fixed variance stays fixed without a warning", {
  rp_skip()
  d <- mc_data(80, k = 2, a = 2, b = 1)
  run <- function(ex) {
    w <- mc_warnings(res <- pmed(ex, n_boot = 200, seed = 3))
    list(res = res, warned = rp_hit(w))
  }
  plain <- run(rp_one(d, one))
  labeled <- run(rp_one(d, paste0(one, "\nM1 ~~ v*M1\nY ~~ w*Y")))
  expect_false(labeled$warned)
  expect_equal(labeled$res@boot_estimates, plain$res@boot_estimates, tolerance = 1e-5)
  # Without the record the label hides the variance.
  expect_true(run(rp_without(rp_one(d, paste0(one, "\nM1 ~~ v*M1"))))$warned)
  fixed <- rp_one(d, paste0(one, "\nY ~~ 1*Y"))
  expect_false(run(fixed)$warned)
  plan <- .residual_sd_plan(fixed)
  expect_identical(plan$y$status, "fixed")
  expect_null(plan$y$reason)
  expect_identical(plan$m$status, "drawn")
  # A label that is the name of another variance: the position counts.
  swapped <- rp_one(d, paste0(one, "\nM1 ~~ vy*M1\nY ~~ vm*Y"))
  tab <- swapped@residual_params$table
  expect_identical(.residual_sd_plan(swapped)$m$at, tab$position[tab$lhs == "M1" & tab$rhs == "M1"])
  # On a bound the standard error is not one of a variance that can move.
  bound <- rp_one(d, paste0(one, "\nY ~~ vy*Y\nvy > 5"))
  skip_if_not("bound" %in% bound@residual_params$table$status, "the fit is not on its bound")
  expect_match(.residual_sd_plan(bound)$y$reason, "bound")
  expect_true(run(bound)$warned)
})

# The draws of the default method, rebuilt: the mediators' part of the variance is b'Wb, moved by the fit's own draws of W.
rp_oracle <- function(ex, seed, n) {
  nm <- c(paste0("a", seq_along(ex@mediators)), paste0("b", seq_along(ex@mediators)))
  k <- length(ex@mediators)
  tab <- ex@residual_params$table
  tab <- tab[!(tab$rhs == ex@outcome & tab$lhs != ex@outcome) & !is.na(tab$position), ]
  at <- c(match(nm, names(ex@estimates)), tab$position)
  set.seed(seed)
  th <- .draw_coefs(n, unname(ex@estimates[at]), unname(ex@vcov[at, at]))
  W <- diag(ex@sigma_mediators^2)
  p <- ex@residual_cov$pairs
  i <- match(p$m1, ex@mediators)
  j <- match(p$m2, ex@mediators)
  W[cbind(i, j)] <- W[cbind(j, i)] <- p$correlation * ex@sigma_mediators[i] * ex@sigma_mediators[j]
  chi <- function(mean, move, se) {
    df <- 2 * (mean / se)^2
    mean * stats::qchisq(stats::pnorm(move / se), df) / df
  }
  vapply(seq_len(n), function(r) {
    b <- th[r, k + seq_len(k)]
    part <- which(tab$lhs != ex@outcome)
    l <- match(tab$lhs[part], ex@mediators)
    m <- match(tab$rhs[part], ex@mediators)
    g <- b[l] * b[m] * ifelse(l == m, 1, 2)
    col <- 2L * k + part
    move <- sum(g * (th[r, col] - ex@estimates[tab$position[part]]))
    V <- ex@vcov[tab$position[part], tab$position[part], drop = FALSE]
    through <- chi(sum(b * (W %*% b)), move, sqrt(sum(g * (V %*% g))))
    y <- which(tab$lhs == ex@outcome)
    vy <- chi(ex@sigma_y^2, th[r, 2L * k + y] - ex@sigma_y^2, sqrt(ex@vcov[tab$position[y], tab$position[y]]))
    stats::pnorm(sum(th[r, seq_len(k)] * b) / sqrt(2 * (through + vy)))
  }, 0)
}

test_that("several mediators: the variances and covariances of the fit are drawn with its own matrix", {
  rp_skip()
  d <- mc_data()
  miss <- d
  miss$M1[1:12] <- NA
  cases <- list(
    own = list(d, mc_model(lines = mc_all, own = TRUE)), mixed = list(d, mc_model(lines = mc_mix, own = TRUE)),
    fiml = list(miss, mc_model(lines = mc_all), missing = "fiml", fixed.x = FALSE),
    labeled = list(d, paste0(mc_model(lines = c("M1 ~~ r*M2", mc_all[-1]), own = TRUE), "\nM1 ~~ v*M1"))
  )
  for (i in names(cases)) {
    ex <- do.call(mc_sem, cases[[i]])$ex
    w <- mc_warnings(res <- pmed(ex, n_boot = 30, seed = 4))
    expect_false(rp_hit(w), info = i)
    expect_equal(res@boot_estimates, rp_oracle(ex, 4, 30), tolerance = 1e-8, info = i)
  }
  # The spread, for strong effects: wider than with fixed variances.
  strong <- mc_sem(mc_data(60, a = 2, b = 1), mc_model(lines = mc_all, own = TRUE))$ex
  width <- function(ex) diff(range(stats::quantile(mc_quiet(ex, n_boot = 2000, seed = 1)@boot_estimates, c(0.025, 0.975))))
  expect_gt(width(strong), 1.05 * width(rp_without(strong)))
})

test_that("the draws of the mediators' variance have the spread that normal residuals give", {
  rp_skip()
  # b'Wb has n degrees of freedom for any b, here with b held.
  ex <- mc_sem(mc_data(200), mc_model(lines = mc_all, own = TRUE))$ex
  cv <- .model_covariance(ex, .parallel_covariance(ex))
  b <- matrix(ex@b_paths, 20000, 3, byrow = TRUE)
  plan <- .residual_sd_plan(ex, rep(NA_real_, 4))
  at <- .recorded_positions(ex, plan, cv)
  set.seed(1)
  moved <- .draw_coefs(20000, unname(ex@estimates[at]), unname(ex@vcov[at, at]))
  colnames(moved) <- at
  v <- .draw_recorded_variance(b, ex@sigma_mediators, cv, ex, plan, moved)
  expect_equal(stats::sd(v) / mean(v), sqrt(2 / 200), tolerance = 0.05)
})

test_that("a correlation from the data: one chi-square with the degrees of freedom of the variances", {
  rp_skip()
  # No line for a pair, and least squares does not reproduce the fit.
  ex <- mc_sem(mc_data(100), mc_model(lines = "M1 ~~ M2", own = TRUE))$ex
  cv <- .model_covariance(ex, .parallel_covariance(ex))
  expect_identical(cv$source, "data")
  w <- mc_warnings(res <- pmed(ex, n_boot = 20, seed = 1))
  expect_false(rp_hit(w))
  plan <- .residual_sd_plan(ex, rep(NA_real_, 4))
  set.seed(1)
  v <- .draw_recorded_variance(matrix(ex@b_paths, 20000, 3, byrow = TRUE), ex@sigma_mediators, cv, ex, plan, NULL)
  df <- min(vapply(plan[1:3], function(p) p$df, 0))
  expect_equal(df, 100, tolerance = 0.05)
  expect_equal(stats::sd(v) / mean(v), sqrt(2 / df), tolerance = 0.05)
})

test_that("every pair stated as 0, and no least squares: each variance is drawn by its position", {
  rp_skip()
  d <- mc_data(150, r = 0, k = 2, a = 2, b = 1)
  d$M1[1:15] <- NA
  ex <- mc_sem(d, mc_model(2, "M1 ~~ 0*M2"), 2, missing = "fiml", fixed.x = FALSE)$ex
  w <- mc_warnings(res <- pmed(ex, n_boot = 500, seed = 1))
  expect_false(rp_hit(w))
  w <- mc_warnings(old <- pmed(rp_without(ex), n_boot = 500, seed = 1))
  expect_true(rp_hit(w))
  expect_gt(stats::sd(res@boot_estimates), 1.05 * stats::sd(old@boot_estimates))
  # A fixed variance is right as it is.
  ex <- mc_sem(d, mc_model(2, c("M1 ~~ 0*M2", "M1 ~~ 1*M1")), 2, missing = "fiml", fixed.x = FALSE)$ex
  w <- mc_warnings(pmed(ex, n_boot = 20, seed = 1))
  expect_false(rp_hit(w))
})

test_that("two variances with one label move together", {
  rp_skip()
  ex <- mc_sem(mc_data(), mc_model(2, c("M1 ~~ M2", "M1 ~~ v*M1", "M2 ~~ v*M2"), own = TRUE), 2)$ex
  w <- mc_warnings(res <- pmed(ex, n_boot = 30, seed = 2))
  expect_false(rp_hit(w))
  expect_equal(res@boot_estimates, rp_oracle(ex, 2, 30), tolerance = 1e-8)
})

test_that("the stop for a latent variable suggests a line for two mediators only", {
  rp_skip()
  d <- mc_data(200, k = 2)
  text <- function(ex) conditionMessage(expect_error(pmed(ex, method = "plugin"), class = "probmed_latent_covariance"))
  y <- rp_one(d, "F =~ 1*M1 + 1*Y\nF ~~ 0.3*F\nM1 ~ X\nY ~ X + M1")
  expect_no_match(text(y), "~~", fixed = TRUE)
  both <- mc_sem(d, "F =~ 1*M1 + 1*M2\nF ~~ 0.3*F\nM1 ~ X\nM2 ~ X\nY ~ X + M1 + M2", 2)$ex
  expect_match(text(both), "`M1 ~~ M2`", fixed = TRUE)
})

test_that("a covariance on its bound is held constant, with a warning", {
  rp_skip()
  ex <- mc_sem(mc_data(k = 2), paste0(mc_model(2, "M1 ~~ r*M2", own = TRUE), "\nr < 0.2"), 2)$ex
  tab <- ex@residual_params$table
  skip_if_not(identical(tab$status[tab$lhs == "M1" & tab$rhs == "M2"], "bound"), "the fit is not on its bound")
  w <- mc_warnings(pmed(ex, n_boot = 20, seed = 1))
  hit <- w[mc_has(w, "probmed_fixed_residual_sd")]
  expect_length(hit, 1L)
  expect_match(conditionMessage(hit[[1L]]), "`M1 ~~ M2`", fixed = TRUE)
})
