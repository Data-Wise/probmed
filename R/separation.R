#' Deterministic separation check for a binary-response design
#'
#' Complete or quasi-complete separation exists exactly when some nonzero
#' `beta` satisfies `s_i * x_i' beta >= 0` for every row, with
#' `s_i = 2 y_i - 1`, and strict inequality for at least one row (Albert and
#' Anderson, 1984). This solves the linear program
#'
#'   maximize   sum_i s_i x_i' beta
#'   subject to s_i x_i' beta >= 0 for all i,  -1 <= beta_j <= 1,
#'
#' (Konis, 2007) with `lpSolve`, splitting `beta = u - v`, `u, v >= 0`.
#' Fitted probabilities near 0/1 or glm warnings are not used: they are not
#' proof either way.
#'
#' Separation depends only on the space that the columns span, so the program
#' runs on an orthonormal basis of it (`Q` of a QR decomposition). On the
#' columns themselves it fails, does not finish, or gives a wrong answer when
#' they are nearly dependent or far from 0 compared with their spread. On `Q`
#' the optimum is 0 without separation. With it, `beta` can be scaled until its
#' largest entry is 1, and then the sum of the margins is at least their
#' length, which is the length of `beta`, so at least 1.
#'
#' Most data need no program: a logistic fit proves that they overlap or are completely separated
#' (`.separation_from_fit()`), or the program without an allowance finds a direction that separates them.
#'
#' Rounding in `Q` breaks exact ties, so a margin may be a little below 0. The program then allows for that. The
#' allowance adds up over rows that overlap only slightly, so a large optimum does not prove separation; see
#' `.separation_bound()` for what rules it out and `.direction_separates()` for what proves it. The allowance steps
#' down until one of the two succeeds. Without a proof the answer is `"unchecked"`
#' (tasks/SPEC-dependent-predictors-2026-12-29.md).
#'
#' @param X Numeric design matrix (including any intercept column).
#' @param y 0/1 response.
#' @return `"separated"`, `"ok"`, `"timeout"` when the linear programs together
#'   take more than 10 seconds, or `"unchecked"` when `lpSolve` is not installed or too old
#'   to have a limit, or when neither answer can be proved.
#' @keywords internal
.detect_separation <- function(X, y) {
  if (!.lpsolve_usable()) return("unchecked")
  X <- as.matrix(X)
  if (any(!is.finite(X))) return("unchecked")
  basis <- .separation_basis(X)
  if (!ncol(basis$Q)) return("ok")
  s <- 2 * as.numeric(y) - 1
  quick <- .separation_from_fit(basis, y)
  if (!is.na(quick)) return(quick)
  noise <- sum(basis$error)
  # The time limit is for all programs together.
  basis$until <- .clock() + 10
  # Without an allowance nothing adds up. "No separation" is not believed there, because rounding breaks ties.
  for (slack in c(0, max(1e-6, 4 * noise) * 10^(1:-5))) {
    found <- .separation_bound(basis, s, slack)
    if (found$answer %in% c("ok", "timeout")) return(found$answer)
    if (found$answer == "separated" && .direction_separates(basis, s, found$beta)) return("separated")
  }
  "unchecked"
}

#' Does a direction separate the data?
#'
#' The solver returns ties only up to its tolerance and the allowance. The direction is therefore first made
#' orthogonal to the rows that are nearly tied, apart from what is only rounding error in them. If those rows leave
#' no direction, nothing remains to separate the data.
#' @inheritParams .separation_program
#' @param beta The direction.
#' @keywords internal
.direction_separates <- function(basis, s, beta) {
  A <- basis$Q * s
  separates <- function(beta) {
    margin <- drop(A %*% beta)
    min(margin) >= -1e-14 - sum(basis$error * abs(beta)) && sum(margin) > 0.5
  }
  if (separates(beta)) return(TRUE)
  tied <- abs(drop(A %*% beta)) < 1e-5
  if (!any(tied)) return(FALSE)
  rows <- svd(A[tied, , drop = FALSE], nu = 0L)
  for (tolerance in c(1e-13, 2 * max(basis$error))) {
    V <- rows$v[, rows$d > tolerance * sqrt(sum(tied)), drop = FALSE]
    if (separates(beta - drop(V %*% crossprod(V, beta)))) return(TRUE)
  }
  FALSE
}

#' Prove overlap or complete separation from a logistic fit
#'
#' Overlap: at the maximum the score is 0, `sum_i w_i s_i q_i = 0` with `w_i = |y_i - p_i| > 0`. A direction that
#' separates the data has no margin below 0 and margins that sum to at least 1, so its weighted sum would be at least
#' `min(w)`. The score that the fit left and the rounding error of the margins count against that.
#' Separation: the coefficients themselves are a direction, whether the fit converged or not.
#' @param basis The list from `.separation_basis()`.
#' @param y 0/1 response.
#' @return `"ok"`, `"separated"`, or `NA` when the fit proves neither.
#' @keywords internal
.separation_from_fit <- function(basis, y) {
  y <- as.numeric(y)
  fit <- tryCatch(
    suppressWarnings(stats::glm.fit(basis$Q, y, family = stats::binomial(), control = list(epsilon = 1e-10))),
    error = function(e) NULL
  )
  if (is.null(fit) || !all(is.finite(c(fit$fitted.values, fit$coefficients)))) return(NA_character_)
  left <- y - fit$fitted.values
  if (sum(abs(colSums(basis$Q * left))) + sum(basis$error) * sum(abs(left)) < min(abs(left)) / 2) return("ok")
  size <- abs(fit$coefficients)
  margin <- min((2 * y - 1) * basis$Q %*% fit$coefficients)
  if (margin > sum(basis$error * size) + 1e-9 * max(size)) "separated" else NA_character_
}

#' Solve the separation program, and rule separation out where its optimum allows that
#'
#' With separation the optimum is at least 1 for every allowance above the rounding error. The optimum is concave in
#' the allowance, so the line through two of its values is an upper bound at allowance 0. The parts that only the
#' allowance adds, however many rows there are, cancel in it.
#' @inheritParams .separation_program
#' @return A list with the `answer` (`"separated"` means not ruled out) and the direction `beta`.
#' @keywords internal
.separation_bound <- function(basis, s, slack) {
  noise <- sum(basis$error)
  low <- .separation_program(basis, s, slack)
  if (slack <= noise) {
    if (low$answer == "ok") low$answer <- "unchecked"
    return(low)
  }
  # Rounding error of an optimum: of its margins over all rows, and of the cost in the program.
  own <- sqrt(length(s)) * noise + sum(.uncertain_cost(basis))
  if (low$answer == "ok" && low$optimum + own > 0.5) low$answer <- "unchecked"
  if (low$answer != "separated") return(low)
  for (times in c(4, 2, 8)) {
    high <- .separation_program(basis, s, times * slack)
    if (high$answer == "timeout") return(high)
    if (!is.null(high$optimum)) break
  }
  if (is.null(high$optimum)) return(low)
  x1 <- slack - noise
  # The solver may break its limits by this much; see `.separation_program()`.
  x2 <- 1.001 * times * slack + 1e-12 + noise
  bound <- (x2 * low$optimum - x1 * high$optimum + (x2 + x1) * own) / (x2 - x1)
  if (bound <= 0.5) low$answer <- "ok"
  low
}

#' Orthonormal basis of the columns of a design, with the rounding error of each direction
#'
#' With an intercept, a value near its mean is first subtracted from every other column. That does not change the
#' space, is exact for ties, and removes most of the rounding error of a mean far from 0. The columns are then taken
#' in order of what the earlier ones leave of them, so the uncertain directions come last.
#' @return A list with `Q` and `error`, one value per column of `Q`.
#' @keywords internal
.separation_basis <- function(X) {
  constant <- which(apply(X, 2L, function(v) v[1L] != 0 && all(v == v[1L])))
  original <- apply(abs(X), 2L, max)
  if (length(constant)) {
    near_mean <- apply(X, 2L, function(v) v[which.min(abs(v - mean(v)))])
    X <- sweep(X, 2L, near_mean)
    X[, constant[1L]] <- 1
    original[constant[1L]] <- 1
  }
  size <- apply(abs(X), 2L, max)
  used <- size > 0
  X <- sweep(X[, used, drop = FALSE], 2L, size[used], "/")
  len <- sqrt(colSums(X^2))
  X <- sweep(X, 2L, len, "/")
  if (!ncol(X)) return(list(Q = X, error = numeric(0)))
  decomposed <- qr(X, LAPACK = TRUE)
  R <- qr.R(decomposed)
  left <- abs(diag(R))
  # A column as stored is exact. Products and squares of a column far from 0 were rounded at their own size; they are
  # the columns that the others nearly repeat.
  lost <- (original[used] / size[used])[decomposed$pivot[seq_along(left)]]
  lost[left > 1e-3] <- 1
  kept <- seq_len(sum(cumprod(left > 1e-13)))
  # Q = X R^-1, so an error in a column of X reaches a direction through the inverse.
  inverse <- backsolve(R[kept, kept, drop = FALSE], diag(length(kept)))
  error <- .Machine$double.eps * colSums(pmax(lost[kept], 1) * abs(inverse))
  list(Q = qr.Q(decomposed)[, kept, drop = FALSE], error = error)
}

#' Solve the linear program of `.detect_separation()`
#' @param basis The list from `.separation_basis()`.
#' @param s The response as -1 and 1.
#' @param slack How far below 0 a margin may be.
#' @return A list with the `answer` and, when the solver finished, the `optimum` and the direction `beta`.
#' @keywords internal
.separation_program <- function(basis, s, slack) {
  p <- ncol(basis$Q)
  A <- basis$Q * s
  obj <- colSums(A)
  cost <- .uncertain_cost(basis)
  dir <- c(rep(">=", nrow(A)), rep("<=", 2 * p))
  # The solver's tolerances are absolute, so it can break limits as small as these. Larger rows make it more exact.
  for (k in c(1, sqrt(nrow(A)), 1e3, 1e5)) {
    limit <- if (is.null(basis$until)) 10L else as.integer(min(10, ceiling(basis$until - .clock())))
    if (limit < 1L) return(list(answer = "timeout"))
    run <- .seconds(tryCatch(
      lpSolve::lp("max", c(obj - cost, -obj - cost), rbind(k * cbind(A, -A), diag(2 * p)), dir,
                  c(rep(-k * slack, nrow(A)), rep(1, 2 * p)), timeout = limit),
      error = function(e) NULL
    ))
    sol <- run$value
    # The time limit in lp_solve: 7, or 1 when it holds a solution that may not be the best.
    if (!is.null(sol) && (sol$status == 7 || (sol$status == 1 && run$seconds > 0.9 * limit))) return(list(answer = "timeout"))
    if (is.null(sol) || sol$status != 0) next
    beta <- sol$solution[seq_len(p)] - sol$solution[p + seq_len(p)]
    if (min(A %*% beta) < -1.001 * slack - 1e-12) next
    return(list(answer = if (sol$objval > 0.5) "separated" else "ok", optimum = sol$objval, beta = beta))
  }
  list(answer = "unchecked")
}

#' Cost of a direction in the program: an uncertain one is used only when it helps
#' @keywords internal
.uncertain_cost <- function(basis) 1e-3 * (basis$error > 1e-13)

#' Seconds on a clock that only runs forward
#' @keywords internal
.clock <- function() proc.time()[["elapsed"]]

#' Value of an expression and the seconds it took
#' @keywords internal
.seconds <- function(expr) {
  start <- .clock()
  list(value = expr, seconds = .clock() - start)
}

#' Is lpSolve installed, in a version that has a time limit?
#' @keywords internal
.lpsolve_usable <- function() {
  requireNamespace("lpSolve", quietly = TRUE) && utils::packageVersion("lpSolve") >= "5.6.18"
}

#' Warn when undecided separation checks took the limits of a refitting bootstrap
#' @param complete Were enough resamples valid?
#' @param undecided How many had no answer.
#' @param n_boot How many were requested.
#' @keywords internal
.undecided_warning <- function(complete, undecided, n_boot) {
  if (complete || !undecided) return(invisible(NULL))
  warning("pmed() gives no limits: the separation check could not decide for ", undecided, " of ", n_boot,
          " resamples, which were left out. Check for an extreme value, center predictors with a mean far from 0, or ",
          "remove one that nearly repeats another; or use method = \"parametric_bootstrap\".", call. = FALSE)
}

#' Count resamples whose separation check reached its time limit; stop at the third
#'
#' Without this, each of a thousand resamples could wait for the limit.
#' @param slow The count so far.
#' @param status The answers of `.detect_separation()` for one resample.
#' @keywords internal
.count_slow_separation <- function(slow, status) {
  slow <- slow + any(status == "timeout")
  if (slow >= 3L) {
    stop("pmed() stopped: the separation check reached its time limit in three resamples, so this bootstrap ",
         "would take very long. Center the predictors, or remove one that repeats another.", call. = FALSE)
  }
  slow
}

#' Separation status of an extracted model's binary equations
#'
#' @return Named character vector over the binary sides only
#'   (`mediator`, `outcome`); empty when both equations are Gaussian or no
#'   data are stored.
#' @keywords internal
.extract_separation <- function(extract, design = NULL, rows = NULL) {
  data <- extract@data
  out <- character(0)
  if (is.null(data)) return(out)
  binary_m <- !.is_gaussian(extract@family_m)
  binary_y <- !.is_gaussian(extract@family_y)
  if (!binary_m && !binary_y) return(out)
  lacks <- c(mediator = extract@mediator, outcome = extract@outcome)[c(binary_m, binary_y)]
  lacks <- lacks[!lacks %in% names(data)]
  if (length(lacks)) {
    stop("pmed() stopped: the extract does not store the ", names(lacks)[1L], " `", lacks[1L], "`, which a binary ",
         "model needs for the separation check. Pass the data: `extract_mediation(..., data = )`, or use the ",
         "formula interface of pmed().", call. = FALSE)
  }
  if (is.null(design)) design <- .design_matrices(extract)
  if (is.null(rows)) rows <- seq_len(nrow(data))
  if (binary_m) {
    out[["mediator"]] <- .detect_separation(design$m[rows, , drop = FALSE],
                                            data[[extract@mediator]][rows])
  }
  if (binary_y) {
    out[["outcome"]] <- .detect_separation(design$y[rows, , drop = FALSE],
                                           data[[extract@outcome]][rows])
  }
  out
}

#' Stop if the original fit of a binary equation is separated
#' @keywords internal
.check_original_separation <- function(extract) {
  status <- .extract_separation(extract)
  sep <- names(status)[status == "separated"]
  if (length(sep)) {
    stop("pmed() detected complete or quasi-complete separation in the ",
         paste(sep, collapse = " and "), " model; its maximum-likelihood ",
         "estimates do not exist, so P_med cannot be estimated from this fit.",
         call. = FALSE)
  }
  status[status == "timeout"] <- "unchecked"
  invisible(status)
}
