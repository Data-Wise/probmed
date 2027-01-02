# Data, models and lavaan extracts with several mediators, for test-model-covariances.R and test-residual-params.R.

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

# medfit's record of the residual variances (`residual_params`, after 0.31.0).
rp_skip <- function() {
  mc_skip()
  skip_if_not("residual_params" %in% names(medfit::ParallelMediationData@properties), "this medfit records no residual variances")
}

# The extract as an older medfit gives it.
rp_without <- function(ex) {
  if ("residual_params" %in% names(medfit::ParallelMediationData@properties)) ex@residual_params <- NULL
  ex
}
