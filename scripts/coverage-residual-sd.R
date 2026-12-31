# Coverage of the default P_med interval with drawn residual SDs, one mediator: acceptance test 7 of
# tasks/SPEC-residual-sd-draws-2026-12-30.md. Run once, from the repository root; not part of the tests.
#
#   Rscript scripts/coverage-residual-sd.R [cores]
#
# 2,000 data sets per row, 1,000 draws. Treatment 0 and 1 in equal numbers, residual SDs 1, no covariates. A missing
# interval counts as a miss. A row fails with a coverage below 92.5% or above 97%, or a mean width more than 10% from its
# reference: for Gaussian models the widths of the spec, computed without the package; for a binary variable the width
# from the formulas below on the same data sets. The true values come from the formulas too, never from the package.
suppressMessages(pkgload::load_all(".", quiet = TRUE))
args <- commandArgs(trailingOnly = TRUE)
cores <- if (length(args)) as.integer(args[1]) else 10L
reps <- 2000L
draws <- 1000L
RNGkind("L'Ecuyer-CMRG")

gauss <- function(a, b, sm, sy, delta) stats::pnorm(a * b * delta / sqrt(2 * (b^2 * sm^2 + sy^2)))
# Binary mediator: the outcomes differ by b times a mediator difference of -1, 0 or 1.
binary_m <- function(i, a, b, sy) 0.5 + (stats::pnorm(b / (sqrt(2) * sy)) - 0.5) * (stats::plogis(i + a) - stats::plogis(i))
# Binary outcome: the risk, integrated over the mediator on a grid.
z <- stats::qnorm((seq_len(400) - 0.5) / 400)
binary_y <- function(im, a, iy, b, cp, sm) {
  risk <- function(t) mean(stats::plogis(iy + cp + b * (im + a * t + sm * z)))
  (1 + risk(1) - risk(0)) / 2
}

rows <- list(
  list(name = "Gaussian .4, .4", kind = "gauss", a = 0.4, b = 0.4, n = 100, width = 0.0923),
  list(name = "Gaussian 2, 3", kind = "gauss", a = 2, b = 3, n = 100, width = 0.1003),
  list(name = "Gaussian 3, 3", kind = "gauss", a = 3, b = 3, n = 100, width = 0.0397),
  list(name = "Gaussian 3, 3, contrast .2", kind = "gauss", a = 3, b = 3, n = 100, width = 0.0541, delta = 0.2),
  list(name = "X:M, 2, 3 at the treated level", kind = "xm", a = 2, b = 3, n = 100, width = 0.1002),
  list(name = "binary mediator 3, 2", kind = "bm", a = 3, b = 2, n = 100),
  list(name = "binary outcome 2, 1.5", kind = "by", a = 2, b = 1.5, n = 400)
)

one <- function(row) {
  x <- rep(0:1, row$n / 2)
  delta <- if (is.null(row$delta)) 1 else row$delta
  e <- stats::rnorm(row$n)
  m <- if (row$kind == "bm") stats::rbinom(row$n, 1, stats::plogis(-1.5 + row$a * x)) else row$a * x + e
  eta <- row$b * m + 0.3 * x
  if (row$kind == "xm") eta <- (row$b - 0.5) * m + 0.5 * x * m + 0.3 * x
  y <- if (row$kind == "by") stats::rbinom(row$n, 1, stats::plogis(-1.5 + eta)) else eta + stats::rnorm(row$n)
  d <- data.frame(x, m, y)
  truth <- switch(row$kind, bm = binary_m(-1.5, row$a, row$b, 1), by = binary_y(0, row$a, -1.5, row$b, 0.3, 1),
                  gauss(row$a, row$b, 1, 1, delta))
  r <- tryCatch(suppressWarnings(pmed(if (row$kind == "xm") y ~ x * m else y ~ x + m, formula_m = m ~ x, data = d,
    treatment = "x", mediator = "m", family_m = if (row$kind == "bm") stats::binomial() else stats::gaussian(),
    family_y = if (row$kind == "by") stats::binomial() else stats::gaussian(), x_ref = 0, x_value = delta, n_boot = draws)),
    error = function(e) NULL)
  limits <- if (is.null(r)) c(NA, NA) else unname(c(r@ci_lower, r@ci_upper))
  # The width of the interval by the formulas, for the models with a binary variable.
  reference <- NA_real_
  if (row$kind %in% c("bm", "by")) reference <- tryCatch({
    fm <- if (row$kind == "bm") stats::glm(m ~ x, stats::binomial(), d) else stats::lm(m ~ x, d)
    fy <- if (row$kind == "by") stats::glm(y ~ x + m, stats::binomial(), d) else stats::lm(y ~ x + m, d)
    k <- 400L
    tm <- MASS::mvrnorm(k, stats::coef(fm), stats::vcov(fm))
    ty <- MASS::mvrnorm(k, stats::coef(fy), stats::vcov(fy))
    s <- function(f) stats::sigma(f) * sqrt(stats::rchisq(k, f$df.residual) / f$df.residual)
    p <- if (row$kind == "bm") {
      binary_m(tm[, 1], tm[, 2], ty[, 3], s(fy))
    } else {
      sm <- s(fm)
      vapply(seq_len(k), function(i) binary_y(tm[i, 1], tm[i, 2], ty[i, 1], ty[i, 3], ty[i, 2], sm[i]), 0)
    }
    diff(stats::quantile(p, c(0.025, 0.975), names = FALSE))
  }, error = function(e) NA_real_)
  c(hit = isTRUE(truth >= limits[1] && truth <= limits[2]), width = diff(limits), reference = reference)
}

failed <- FALSE
for (i in seq_along(rows)) {
  row <- rows[[i]]
  set.seed(20261231 + i)
  out <- do.call(rbind, parallel::mclapply(seq_len(reps), function(j) one(row), mc.cores = cores, mc.set.seed = TRUE))
  coverage <- 100 * mean(out[, "hit"])
  width <- mean(out[, "width"], na.rm = TRUE)
  reference <- if (is.null(row$width)) mean(out[, "reference"], na.rm = TRUE) else row$width
  ok <- coverage >= 92.5 && coverage <= 97 && abs(width / reference - 1) <= 0.1
  failed <- failed || !ok
  cat(sprintf("%-32s coverage %.2f  width %.4f  reference %.4f  missing %d  %s\n", row$name, coverage, width, reference,
              sum(is.na(out[, "width"])), if (ok) "ok" else "FAILED"))
}
quit(status = as.integer(failed))
