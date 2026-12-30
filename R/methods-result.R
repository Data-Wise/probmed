# as.data.frame() and confint() for PmedResult (#195). Neither shows an interval status, so both warn about limits that
# may not hold.

#' Estimates and intervals of a result as a data frame
#'
#' One row for P_med and one for the natural indirect effect (NIE), for use with other packages.
#'
#' A warning names MBCO limits that are missing or were not verified, because the table has no status column. It also
#' names P_med limits from MBCO with several mediators in results of versions before 0.12.0, which can be too
#' narrow (GitHub #248).
#'
#' @param x A [PmedResult].
#' @param row.names,optional Ignored; part of the generic.
#' @param ... Ignored.
#' @return A data frame with the rows `"p_med"` and `"nie"` in the column `effect`, and the columns
#'   `estimate`, `ci_lower`, `ci_upper`, `ci_level`, `method` and `n_boot`. A missing interval is
#'   `NA`; so is the whole NIE of a result saved by a version before 0.8.0.
#' @seealso [confint()][confint-PmedResult] for the intervals at another level.
#' @examples
#' set.seed(1)
#' d <- data.frame(X = rep(0:1, 50))
#' d$M <- 0.5 * d$X + rnorm(100)
#' d$Y <- 0.4 * d$M + rnorm(100)
#' fit <- pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M",
#'             n_boot = 200, seed = 1)
#' as.data.frame(fit)
#' @name as.data.frame-PmedResult
S7::method(as.data.frame, PmedResult) <- function(x, row.names = NULL, optional = FALSE, ...) {
  .warn_limits(x, c("p_med", "nie"))
  limits <- .stored_limits(x)
  data.frame(
    effect = c("p_med", "nie"), estimate = unname(c(x@estimate, .nie(x, "nie_estimate"))),
    ci_lower = limits[, 1], ci_upper = limits[, 2], ci_level = x@ci_level, method = x@method, n_boot = x@n_boot,
    row.names = NULL
  )
}

#' Confidence intervals of a result
#'
#' At the level of the call to [pmed()] this returns the stored limits. Another level is computed from
#' the bootstrap draws.
#'
#' Another level needs all `n_boot` draws of every requested effect, so it stops for `"mbco"` (rerun
#' `pmed()` with `ci_level`), after a failed draw, and for the natural indirect effect (NIE) of a
#' result saved by a version before 0.8.0. The plug-in has no interval and always stops.
#'
#' A warning names a requested interval that is withheld, with the reason, MBCO limits that were
#' not verified, and P_med limits from MBCO with several mediators in results of versions before 0.12.0,
#' which can be too narrow (GitHub #248).
#'
#' @param object A [PmedResult].
#' @param parm Effects to return, `"p_med"` and `"nie"` or the numbers 1 and 2. Default: both.
#' @param level Confidence level. Default: the level of the result.
#' @param ... Ignored.
#' @return A matrix with one row for each effect, in the order of `parm`, and the lower and upper limit
#'   in columns named as [stats::confint()] names them.
#' @examples
#' set.seed(1)
#' d <- data.frame(X = rep(0:1, 50))
#' d$M <- 0.5 * d$X + rnorm(100)
#' d$Y <- 0.4 * d$M + rnorm(100)
#' fit <- pmed(Y ~ X + M, formula_m = M ~ X, data = d, treatment = "X", mediator = "M",
#'             n_boot = 200, seed = 1)
#' confint(fit)
#' confint(fit, "nie", level = 0.9)
#' @importFrom stats confint
#' @name confint-PmedResult
S7::method(confint, PmedResult) <- function(object, parm, level = object@ci_level, ...) {
  effects <- c("p_med", "nie")
  if (!missing(parm)) {
    if (is.character(parm)) parm <- match(parm, effects)
    if (!is.numeric(parm) || !length(parm) || !all(parm %in% 1:2) || anyDuplicated(parm)) {
      stop("`parm` must name effects of this result, each once: \"p_med\", \"nie\", or 1 and 2.", call. = FALSE)
    }
    effects <- effects[parm]
  }
  if (object@method == "plugin") {
    stop("method = \"plugin\" gives no interval. Use pmed() with a bootstrap method or \"mbco\".", call. = FALSE)
  }
  if (!is.numeric(level) || length(level) != 1L || !is.finite(level) || level <= 0 || level >= 1) {
    stop("`level` must be one number between 0 and 1.", call. = FALSE)
  }
  tails <- c((1 - level) / 2, (1 + level) / 2)
  if (isTRUE(abs(level - object@ci_level) <= 1e-8)) {
    limits <- .stored_limits(object)[effects, , drop = FALSE]
  } else {
    if (object@method == "mbco") {
      stop("MBCO limits exist only for the level they were computed at, ", object@ci_level,
           ". Rerun pmed() with `ci_level = ", format(level), "`.", call. = FALSE)
    }
    limits <- t(vapply(effects, function(e) {
      stats::quantile(.interval_draws(object, e), tails, names = FALSE)
    }, numeric(2)))
  }
  .warn_limits(object, effects, withheld = TRUE)
  dimnames(limits) <- list(effects, paste(format(100 * tails, trim = TRUE, scientific = FALSE, digits = 3), "%"))
  limits
}

#' Limits, draws and warnings behind the result methods
#'
#' @param x A [PmedResult].
#' @param effect,effects `"p_med"`, `"nie"` or both.
#' @param withheld Also warn about an interval that a bootstrap withheld?
#' @name result-limits
#' @keywords internal
.stored_limits <- function(x) {
  matrix(unname(c(x@ci_lower, .nie(x, "nie_ci_lower"), x@ci_upper, .nie(x, "nie_ci_upper"))), 2L,
         dimnames = list(c("p_med", "nie"), NULL))
}

#' @rdname result-limits
#' @keywords internal
.interval_draws <- function(x, effect) {
  if (effect == "nie" && !S7::prop_exists(x, "nie_boot_estimates")) {
    stop("This result was saved by a version before 0.8.0 and has no natural indirect effect. Rerun pmed().", call. = FALSE)
  }
  draws <- if (effect == "nie") x@nie_boot_estimates else x@boot_estimates
  # The length is checked too: all(is.finite(numeric(0))) is TRUE.
  if (!isTRUE(length(draws) == x@n_boot) || !all(is.finite(draws))) {
    stop("Another level needs every bootstrap draw of ", if (effect == "nie") "the natural indirect effect" else "P_med",
         ", and this result has ", sum(is.finite(draws)), " of ", x@n_boot, ". Rerun pmed() with `ci_level`.", call. = FALSE)
  }
  draws
}

#' @rdname result-limits
#' @keywords internal
.warn_limits <- function(x, effects, withheld = FALSE) {
  dg <- x@diagnostics
  mbco <- x@method == "mbco"
  text <- character(0)
  if (withheld && "p_med" %in% effects && identical(dg$interval_status, "bootstrap_incomplete")) {
    text <- "The P_med interval is not reported: fewer than 99% valid draws."
  }
  if (mbco && "p_med" %in% effects) {
    if (isTRUE(dg$pmed$certified) && !isTRUE(dg$pmed$verified)) {
      text <- paste0("The P_med interval is not reported: ", dg$pmed$reason, ". A bootstrap method can give one.")
    } else if (!isTRUE(dg$pmed$verified)) {
      text <- paste0("The P_med limits were not verified (status \"", dg$pmed$status, "\").")
    }
    if (.unsearched_limits(x)) {
      text <- c(text, paste("With several mediators the P_med limits of MBCO can be too narrow in small samples with",
                            "strongly correlated mediators (GitHub #248)."))
    }
  }
  # In a table the NA itself shows that the interval of a bootstrap, or the NIE of parallel MBCO before 0.12.0, is
  # withheld.
  reason <- dg$nie$reason
  if ("nie" %in% effects && !is.null(reason) && !is.na(reason) &&
      (withheld || mbco && dg$nie$status != "withheld")) {
    missing <- anyNA(.stored_limits(x)["nie", ])
    text <- c(text, paste0("The interval of the natural indirect effect ", if (missing) "is not reported" else "was not verified",
                           ": ", reason, "."))
  }
  if (length(text)) warning(paste(text, collapse = " "), call. = FALSE)
  invisible(NULL)
}
