# Writes results saved by an older probmed build; tests read them to check that old files still print (#191).
# Install that build in its own library, then run once per build from the package root:
#   Rscript tests/testthat/fixtures/make-results.R LIB
# Used for v0.7.1, v0.7.6 and v0.8.0, all with medfit 0.21.3.9000 and S7 0.2.2.
# v0.11.1 with medfit 0.29.0 and S7 1.0.1.
lib <- commandArgs(trailingOnly = TRUE)[1]
library("probmed", lib.loc = lib, character.only = TRUE)
version <- as.character(utils::packageVersion("probmed", lib.loc = lib))
n <- 60
set.seed(191)
d <- data.frame(X = rep(0:1, n / 2), C = round(rnorm(n), 3))
d$M <- round(0.6 * d$X + 0.3 * d$C + rnorm(n), 3)
d$M2 <- round(0.4 * d$X + rnorm(n), 3)
d$Y <- round(0.5 * d$M + 0.3 * d$M2 + rnorm(n), 3)
d$Yb <- rbinom(n, 1, plogis(0.6 * d$M))
one <- medfit::extract_mediation(lm(M ~ X + C, d), model_y = lm(Y ~ X + M + C, d), treatment = "X", mediator = "M", data = d)
two <- medfit::extract_mediation(
  lm(M ~ X, d), mediator_models = list(lm(M2 ~ X, d)), model_y = lm(Y ~ X + M + M2, d), treatment = "X",
  mediator = c("M", "M2"), structure = "parallel", data = d
)
results <- list(
  plugin = pmed(one, method = "plugin", n_sim = 500, seed = 1),
  parametric = pmed(one, x_value = 2, method = "parametric_bootstrap", n_boot = 25, n_sim = 500, seed = 1),
  nonparametric = pmed(one, method = "nonparametric_bootstrap", n_boot = 25, n_sim = 500, seed = 1),
  mbco = pmed(one, method = "mbco"),
  binary = pmed(Yb ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M", family_y = binomial(),
                method = "parametric_bootstrap", n_boot = 25, n_sim = 500, seed = 1),
  interaction = pmed(Y ~ X * M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M",
                     method = "parametric_bootstrap", n_boot = 25, n_sim = 500, seed = 1),
  parallel_mbco = pmed(two, method = "mbco")
)
shown <- function(f) lapply(results, function(r) utils::capture.output(f(r)))
saveRDS(list(version = version, results = results, print = shown(print), summary = shown(summary)),
        file.path("tests", "testthat", "fixtures", paste0("results-probmed-", version, ".rds")), version = 3, compress = "xz")
