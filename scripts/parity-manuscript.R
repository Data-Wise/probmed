# Parity gate, Layer B: rerun the manuscript's Imagery calls on the installed
# probmed and report, row by row, accuracy (PASS / FAIL against an independent
# reference) and drift (SAME / DRIFT against a pinned baseline). Manual release
# step: run it before a release PR and report every DRIFT row there.
#
#   Rscript scripts/parity-manuscript.R
#
# Exit status is nonzero when an accuracy row fails or RMediation is missing.
# Drift rows never change it. Spec: tasks/SPEC-parity-t5-2026-12-19.md.
#
# Data: RMediation::memory_exp is loaded at runtime from the installed package
# and no data row is copied here. RMediation is GPL (>= 3) and the data come
# from the MacKinnon et al. 2018 supplement; this MIT script only reads them.
#
# Baselines (drift only, never accuracy): the current values with provenance in
# `parity_baselines()`. The manuscript's docs/RENV-NOTES.md also records 0.67776800 and
# 0.62684835: these are means of the bootstrap draws, which the paper reported until
# 2026-11-29, so they are shown next to the bootstrap means and not next to the plug-in.
#
# The paper's P_med values were simulated, so its calls run with evaluator = "simulate". The exact values,
# the default since 0.9.0 (#190), have their own accuracy rows and are shown beside the paper's values.

# --- Pure functions (sourced by tests/testthat/test-parity-manuscript.R) ----

#' One report row. `kind` is "accuracy" (PASS or FAIL when |diff| <= tol),
#' "drift" (SAME or DRIFT, never fails the run) or "info" (NOTE).
parity_row <- function(label, value, reference, tol, kind = c("accuracy", "drift", "info")) {
  kind <- match.arg(kind)
  diff <- value - reference
  status <- switch(kind,
    accuracy = if (is.finite(diff) && abs(diff) <= tol) "PASS" else "FAIL",
    drift = if (is.finite(diff) && abs(diff) <= tol) "SAME" else "DRIFT",
    info = "NOTE"
  )
  data.frame(
    label = label, kind = kind, value = value, reference = reference,
    diff = diff, tol = tol, status = status, stringsAsFactors = FALSE
  )
}

#' Exit status of a report: 1 when any accuracy row fails, otherwise 0.
parity_exit_status <- function(rows) {
  as.integer(any(rows$kind == "accuracy" & rows$status == "FAIL"))
}

#' Tolerances of the accuracy rows. Pinned in test-parity-manuscript.R, so
#' loosening one is a deliberate edit to the test as well.
parity_tolerances <- function() {
  list(pin = 1e-8, sigma = 1e-8, exact = 1e-8, mbco_limit = 1e-6, mbco_lr = 1e-6,
       plugin_n_sim = 2e7, binary_n_sim = 2e6, se_mult = 4)
}

#' Pinned drift baselines with provenance (D1 of the grill ledger).
parity_baselines <- function() {
  list(
    plugin = 0.67980000, plugin_binary = 0.62935000,
    boot_lower = 0.63839750, boot_upper = 0.71550750,
    mbco_lower_manuscript = 0.64089143, mbco_upper_manuscript = 0.71773741,
    notes_boot_mean = 0.67776800, notes_boot_mean_binary = 0.62684835,
    # Supplement, eight classrooms: replication archive code/figshare-v4/expected.csv in the manuscript
    # repository (the same in v3), rows per_study 1 to 8; plug-in, 10,000 pairs, seed 2024 before each
    # classroom, x recoded to 0 = repetition, 1 = imagery.
    classrooms = c("1" = 0.6328, "2" = 0.6188, "3" = 0.6973, "4" = 0.6995,
                   "5" = 0.7074, "6" = 0.6511, "7" = 0.7344, "8" = 0.6640),
    # Values behind the paper's residual-correlation figure (recorded in tasks/SPEC-190-exact-pmed-2026-12-26.md).
    sensitivity = c("-0.6" = 0.778802548507, "0.6" = 0.403398280995),
    provenance = paste(
      "plugin, binary and bootstrap: probmed dev, seed 2024, default n_sim,",
      "the manuscript's recoding of x (measured 2026-12-19);",
      "MBCO manuscript limits: code/mbco_pmed.R, uniroot tol 1e-4"
    )
  )
}

#' Drift rows of the supplement's eight classrooms. `values` is named by classroom.
#' Stops unless all eight are there, so that a lost classroom is not an absent row.
parity_classroom_rows <- function(values) {
  ref <- parity_baselines()$classrooms
  if (length(values) != 8L || !setequal(names(values), names(ref))) {
    stop("The supplement has eight classrooms, named 1 to 8.", call. = FALSE)
  }
  do.call(rbind, lapply(names(ref), function(k) {
    parity_row(paste("classroom", k, "plugin P_med (supplement)"), values[[k]], ref[[k]], 1e-8, "drift")
  }))
}

#' P_med when the errors of the mediator and the outcome have correlation `rho`, from summary statistics
#' (OLS residual SDs) and the closed form. At `parity_sensitivity_crossing()` it is 0.5.
parity_sensitivity <- function(k, rho) {
  tau <- k$sigma_y_ols / sqrt(1 - rho^2)
  parity_closed_form(k$a, k$b - rho * tau / k$sigma_m_ols, k$sigma_m_ols, tau)
}
parity_sensitivity_crossing <- function(k) {
  k$b * k$sigma_m_ols / sqrt((k$b * k$sigma_m_ols)^2 + k$sigma_y_ols^2)
}

#' Recoded Imagery data as the helper's x, m, y columns (+ y_high). The raw
#' `x` is a factor (repetition, imagery); the manuscript recodes it to 0/1.
parity_imagery_data <- function(memory_exp) {
  x <- as.numeric(memory_exp$x) - 1
  d <- data.frame(x = x, m = memory_exp$imagery, y = memory_exp$recall)
  d$y_high <- as.numeric(d$y >= stats::median(d$y))
  d
}

#' Constrained MLE of the Gaussian mediation model from the RAW data at
#' P_med = p (delta = 1). Independent of the helper's sufficient-statistic
#' profile: all six mean parameters and sigma_m are free, the outcome SD follows
#' from the constraint, and the likelihood is the sum of dnorm() log densities.
#' Returns the maximized log-likelihood.
parity_raw_profile_ll <- function(d, p) {
  q <- stats::qnorm(p)
  fm <- stats::lm(m ~ x, data = d)
  fy <- stats::lm(y ~ x + m, data = d)
  start <- c(
    stats::coef(fm)[[1]], stats::coef(fm)[["x"]],
    stats::coef(fy)[[1]], stats::coef(fy)[["x"]], stats::coef(fy)[["m"]],
    log(stats::sigma(fm))
  )
  nll <- function(par) {
    im <- par[1]; a <- par[2]; iy <- par[3]; cp <- par[4]; b <- par[5]
    sm <- exp(par[6])
    big_s <- a^2 * b^2 / (2 * q^2)
    vy <- big_s - b^2 * sm^2
    if (!is.finite(vy) || vy <= 1e-12 || sign(a * b) != sign(q)) return(1e100)
    -(sum(stats::dnorm(d$m, im + a * d$x, sm, log = TRUE)) +
        sum(stats::dnorm(d$y, iy + cp * d$x + b * d$m, sqrt(vy), log = TRUE)))
  }
  best <- Inf
  for (shift in list(0, c(0, 0.05, 0, 0, -0.02, 0), c(0, -0.05, 0, 0, 0.02, 0))) {
    fit <- stats::optim(start + shift, nll,
      method = "Nelder-Mead", control = list(reltol = 1e-15, maxit = 20000L)
    )
    fit <- stats::optim(fit$par, nll,
      method = "BFGS", control = list(reltol = 1e-15, maxit = 2000L)
    )
    fit <- stats::optim(fit$par, nll,
      method = "Nelder-Mead", control = list(reltol = 1e-15, maxit = 20000L)
    )
    best <- min(best, fit$value)
  }
  -best
}

#' Free (unconstrained) raw-data log-likelihood with ML variances.
parity_raw_free_ll <- function(d) {
  fm <- stats::lm(m ~ x, data = d)
  fy <- stats::lm(y ~ x + m, data = d)
  n <- nrow(d)
  -n / 2 * (log(2 * pi * sum(stats::residuals(fm)^2) / n) + 1) -
    n / 2 * (log(2 * pi * sum(stats::residuals(fy)^2) / n) + 1)
}

# --- Report -----------------------------------------------------------------

parity_run <- function() {
  if (!requireNamespace("RMediation", quietly = TRUE)) {
    stop("RMediation is required (memory_exp); install it and rerun.", call. = FALSE)
  }
  here <- function(...) {
    root <- tryCatch(
      normalizePath(file.path(dirname(sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[1])), ".."), mustWork = TRUE),
      error = function(e) getwd()
    )
    file.path(root, ...)
  }
  source(here("tests", "testthat", "helper-parity.R"), local = FALSE)
  # Test the checkout this script lives in (the release candidate), not whatever
  # probmed is installed; PARITY_USE_INSTALLED=true uses the installed package.
  if (identical(Sys.getenv("PARITY_USE_INSTALLED"), "true") ||
        !requireNamespace("pkgload", quietly = TRUE)) {
    if (!identical(Sys.getenv("PARITY_USE_INSTALLED"), "true")) {
      warning("pkgload is not installed; testing the INSTALLED probmed, not this checkout.",
        call. = FALSE)
    }
    suppressPackageStartupMessages(library(probmed))
  } else {
    suppressMessages(pkgload::load_all(here(), quiet = TRUE))
  }

  me <- RMediation::memory_exp
  d <- parity_imagery_data(me)
  k <- parity_imagery_constants()
  bl <- parity_baselines()
  tl <- parity_tolerances()
  rows <- list()
  add <- function(r) rows[[length(rows) + 1L]] <<- r

  # Dataset pin: a changed memory_exp voids every later drift row.
  s <- parity_suff_stats(d)
  for (nm in c("n", "a", "b", "sse_m", "sse_y", "sxx")) {
    add(parity_row(paste("dataset pin:", nm), s[[nm]], k[[nm]], tl$pin))
  }

  # Sigma convention (deterministic): the residual SDs probmed actually uses
  # (res@source_extract), not sigma(lm), which would test R. Catches an OLS to
  # ML change inside probmed or medfit.
  fm <- stats::lm(m ~ x, data = d)
  fy <- stats::lm(y ~ x + m, data = d)
  me01 <- transform(me, x = as.numeric(me$x) - 1)
  me01$recall_hi <- as.integer(me01$recall >= stats::median(me01$recall))
  call_me <- function(...) {
    pmed(recall ~ x + imagery, formula_m = imagery ~ x, data = me01,
      treatment = "x", mediator = "imagery", ...
    )
  }
  res_sigma <- call_me(method = "plugin")
  add(parity_row("sigma_m used by probmed (OLS)",
    res_sigma@source_extract@sigma_m, k$sigma_m_ols, tl$sigma))
  add(parity_row("sigma_y used by probmed (OLS)",
    res_sigma@source_extract@sigma_y, k$sigma_y_ols, tl$sigma))

  # Plugin accuracy against the closed form (OLS sigma): exact, and simulated at n_sim = 2e7.
  truth <- parity_closed_form(k$a, k$b, k$sigma_m_ols, k$sigma_y_ols)
  add(parity_row("plugin P_med, exact vs closed form", res_sigma@estimate, truth, tl$exact))
  n_sim <- tl$plugin_n_sim
  set.seed(2024)
  acc <- call_me(method = "plugin", n_sim = n_sim, evaluator = "simulate")@estimate
  add(parity_row("plugin P_med, n_sim = 2e7 vs closed form", acc, truth,
    tl$se_mult * sqrt(truth * (1 - truth) / n_sim)))

  # Manuscript calls (default n_sim, seed 2024): drift only.
  set.seed(2024)
  plug <- call_me(method = "plugin", evaluator = "simulate")@estimate
  add(parity_row("plugin P_med (manuscript call)", plug, bl$plugin, 1e-8, "drift"))
  set.seed(2024)
  boot <- call_me(method = "parametric_bootstrap", evaluator = "simulate")
  add(parity_row("bootstrap lower", boot@ci_lower, bl$boot_lower, 1e-8, "drift"))
  add(parity_row("bootstrap upper", boot@ci_upper, bl$boot_upper, 1e-8, "drift"))
  add(parity_row("bootstrap mean (in the paper until 2026-11-29)", boot@estimate,
    bl$notes_boot_mean, 0, "info"))
  # The exact values beside the paper's: the same coefficient draws without simulated pairs.
  set.seed(2024)
  boot <- call_me(method = "parametric_bootstrap")
  add(parity_row("plugin P_med, exact beside the paper", res_sigma@estimate, bl$plugin, 0, "info"))
  add(parity_row("bootstrap lower, exact beside the paper", boot@ci_lower, bl$boot_lower, 0, "info"))
  add(parity_row("bootstrap upper, exact beside the paper", boot@ci_upper, bl$boot_upper, 0, "info"))

  # The paper's residual-correlation figure: correlations of .6 and -.6, and the correlation where P_med is 0.5.
  sens <- pmed_probability_sensitivity(res_sigma, rho = c(-0.6, 0.6))
  for (i in 1:2) {
    rho <- sens@scenarios$rho[i]
    label <- paste0("sensitivity P_med at rho = ", rho)
    add(parity_row(paste(label, "vs closed form"), sens@scenarios$p_med[i], parity_sensitivity(k, rho), tl$exact))
    add(parity_row(paste(label, "vs manuscript"), sens@scenarios$p_med[i], bl$sensitivity[[as.character(rho)]], 1e-8, "drift"))
  }
  add(parity_row("sensitivity crossing of 0.5 vs closed form", sens@crossings$rho, parity_sensitivity_crossing(k), tl$exact))

  # Binary outcome: exact and at n_sim = 2e6 against the exact integral; drift at the manuscript call.
  fyb <- stats::glm(y_high ~ x + m, data = d, family = stats::binomial())
  bref <- parity_binary_reference(fm, fyb)
  call_hi <- function(...) {
    pmed(recall_hi ~ x + imagery, formula_m = imagery ~ x, data = me01,
      treatment = "x", mediator = "imagery", family_y = "binomial", ...)@estimate
  }
  bexact <- call_hi(method = "plugin")
  add(parity_row("binary plugin, exact vs integral", bexact, bref, tl$exact))
  set.seed(2024)
  bacc <- call_hi(method = "plugin", n_sim = tl$binary_n_sim, evaluator = "simulate")
  add(parity_row("binary plugin, n_sim = 2e6 vs exact integral", bacc, bref,
    tl$se_mult * sqrt(bref * (1 - bref) / tl$binary_n_sim)))
  set.seed(2024)
  bplug <- call_hi(method = "plugin", evaluator = "simulate")
  add(parity_row("binary plugin (manuscript call)", bplug, bl$plugin_binary, 1e-8, "drift"))
  add(parity_row("binary plugin, exact beside the paper", bexact, bl$plugin_binary, 0, "info"))
  set.seed(2024)
  bboot <- call_hi(method = "parametric_bootstrap", evaluator = "simulate")
  add(parity_row("binary bootstrap mean (in the paper until 2026-11-29)", bboot,
    bl$notes_boot_mean_binary, 0, "info"))

  # The supplement's table of the eight classrooms.
  studies <- sort(unique(me01$study))
  classroom <- function(k, ...) {
    set.seed(2024)
    pmed(recall ~ x + imagery, formula_m = imagery ~ x, data = me01[me01$study == k, ],
      treatment = "x", mediator = "imagery", method = "plugin", ...)@estimate
  }
  add(parity_classroom_rows(vapply(stats::setNames(studies, studies), classroom, numeric(1), evaluator = "simulate")))
  for (k in studies) {
    fit <- parity_fit_gaussian(d[me01$study == k, ])
    add(parity_row(paste("classroom", k, "exact vs closed form"), classroom(k),
      parity_closed_form(fit$a, fit$b, fit$sigma_m, fit$sigma_y), tl$exact))
  }

  # MBCO: accuracy against the helper solver, the LR at the limits, and a
  # raw-data profile cross-check (a different code path from the helper).
  mb <- pmed(recall ~ x + imagery, formula_m = imagery ~ x, data = me01,
    treatment = "x", mediator = "imagery", method = "mbco")
  ref <- parity_mbco_interval(parity_suff_stats(d))
  add(parity_row("MBCO lower vs independent solver", mb@ci_lower, ref[["lower"]], tl$mbco_limit))
  add(parity_row("MBCO upper vs independent solver", mb@ci_upper, ref[["upper"]], tl$mbco_limit))
  crit <- stats::qchisq(0.95, 1)
  ll_free <- parity_raw_free_ll(d)
  for (side in c("lower", "upper")) {
    lim <- if (side == "lower") mb@ci_lower else mb@ci_upper
    lr <- 2 * (ll_free - parity_raw_profile_ll(d, lim))
    add(parity_row(paste("MBCO", side, "raw-data LR vs cutoff"), lr, crit, tl$mbco_lr))
  }
  add(parity_row("MBCO lower vs manuscript baseline (baseline uniroot tol 1e-4)",
    mb@ci_lower, bl$mbco_lower_manuscript, 1e-4, "drift"))
  add(parity_row("MBCO upper vs manuscript baseline (baseline uniroot tol 1e-4)",
    mb@ci_upper, bl$mbco_upper_manuscript, 1e-4, "drift"))

  out <- do.call(rbind, rows)
  cat("probmed", as.character(utils::packageVersion("probmed")),
    "| medfit", as.character(utils::packageVersion("medfit")),
    "| RMediation", as.character(utils::packageVersion("RMediation")),
    "| R", as.character(getRversion()), "| RNG", paste(RNGkind(), collapse = "/"), "\n")
  cat("Tested build:", getNamespaceInfo("probmed", "path"), "\n")
  cat("Baseline provenance:", bl$provenance, "\n\n")
  show <- out
  show[c("value", "reference", "diff", "tol")] <-
    lapply(out[c("value", "reference", "diff", "tol")], function(v) signif(v, 8))
  print(show[c("label", "status", "value", "reference", "diff", "tol")], row.names = FALSE)
  status <- parity_exit_status(out)
  cat(sprintf("\n%d accuracy FAIL, %d DRIFT\n",
    sum(out$kind == "accuracy" & out$status == "FAIL"), sum(out$status == "DRIFT")))
  status
}

if (sys.nframe() == 0L && !interactive() && !identical(Sys.getenv("PARITY_SOURCE_ONLY"), "true")) {
  quit(status = parity_run())
}
