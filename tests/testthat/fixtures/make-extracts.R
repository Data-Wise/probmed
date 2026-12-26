# Writes the extracts that `test-recorded-fit.R` reads. Run it once per medfit version from the package root:
# Rscript tests/testthat/fixtures/make-extracts.R
# An extract keeps the class of the medfit version that made it, so another version reads it as it was saved.
set.seed(129)
n <- 40
d <- data.frame(X = rnorm(n), C = rnorm(n))
d$M <- d$X + rnorm(n)
d$M2 <- 0.4 * d$X + rnorm(n)
d$Y <- d$M + 0.3 * d$X * d$M + 0.3 * d$M2 + rnorm(n)
d$w <- runif(n, 0.5, 2)
near_one <- rep(1 + 1e-7, n)
small <- rep(1e-7, n)

xm <- function(fit_m, fit_y) {
  medfit::extract_mediation(fit_m, model_y = fit_y, treatment = "X", mediator = "M", data = d)
}
m <- lm(M ~ X + C, d)
y <- lm(Y ~ X * M + C, d)
extracts <- list(
  plain = xm(m, y),
  outcome_weights = xm(m, lm(Y ~ X * M + C, d, weights = near_one)),
  mediator_weights = xm(lm(M ~ X + C, d, weights = w), y),
  outcome_offset = xm(m, lm(Y ~ X * M + C, d, offset = small)),
  additive = xm(m, lm(Y ~ X + M + C, d)),
  additive_weights = xm(m, lm(Y ~ X + M + poly(C, 2), d, weights = w)),
  parallel = medfit::extract_mediation(
    lm(M ~ X, d), mediator_models = list(lm(M2 ~ X, d)), model_y = lm(Y ~ X + M + M2, d), treatment = "X",
    mediator = c("M", "M2"), structure = "parallel", data = d
  )
)
version <- paste(unlist(utils::packageVersion("medfit"))[1:3], collapse = ".")
saveRDS(extracts, file.path("tests", "testthat", "fixtures", paste0("extracts-medfit-", version, ".rds")),
        version = 3, compress = "xz")
