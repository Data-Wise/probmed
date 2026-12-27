#' Null coalescing operator
#'
#' @name null-coalesce
#' @keywords internal
`%||%` <- function(x, y) {
  if (is.null(x)) y else x
}
#' Stop on model-fitting arguments passed through `...`
#'
#' `weights`, `offset` and `subset` are arguments of `lm()` and `glm()`, not of
#' `pmed()`. Passed through `...` they would otherwise be ignored without notice
#' (GitHub #228). The arguments are matched by name and never evaluated.
#' @param dot_names `...names()` of the caller.
#' @keywords internal
.stop_fit_arguments <- function(dot_names) {
  bad <- intersect(c("weights", "offset", "subset"), dot_names)
  if (length(bad)) {
    stop("`", bad[1], "` is not an argument of pmed(). pmed() fits and uses unweighted models ",
         "without an offset on every row of `data`, and weighted P_med is not supported ",
         "(GitHub #209, #228). Remove `", bad[1], "`; to analyze a subset, subset `data` ",
         "before the call.", call. = FALSE)
  }
  invisible(NULL)
}

#' Evaluate an expression without moving the random-number stream
#'
#' A model term may draw random numbers each time its design is rebuilt, so a
#' check that rebuilds a design would otherwise change an unseeded result
#' (GitHub #223). `.Random.seed` (which also records the generator kind) is
#' restored on exit, also after an error; if there was none, none is left.
#' @param expr Expression to evaluate; its value is returned.
#' @keywords internal
.with_preserved_rng <- function(expr) {
  old <- get0(".Random.seed", envir = globalenv(), inherits = FALSE)
  on.exit(if (!is.null(old)) {
    assign(".Random.seed", old, envir = globalenv())
  } else if (exists(".Random.seed", envir = globalenv(), inherits = FALSE)) {
    rm(".Random.seed", envir = globalenv())
  })
  force(expr)
}

#' The treatment contrast `x_value - x_ref`
#'
#' Adding 0 makes the difference double, because the difference of two integers overflows beyond 2^31 - 1.
#' @param x_ref,x_value The two treatment levels.
#' @keywords internal
.contrast <- function(x_ref, x_value) (x_value + 0) - x_ref
