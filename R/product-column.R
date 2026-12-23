#' Find a hand-built `X * M` column entered as a covariate (#219)
#'
#' A column that equals the product of the treatment and a mediator, entered
#' under its own name, makes the model an interaction model, but probmed would
#' hold the column fixed while the mediator varies and lose the interaction part
#' of the mediated effect. `.product_column()` asks, for each mediator and for
#' one outcome-model column at a time, whether the column equals
#' `(X - mean(X)) * (M - mean(M))` up to a linear function of the treatment and
#' the mediators, so a rescaled or centered product is found too. Testing one
#' column at a time matters: a joint test flags additive models with a few
#' discrete covariates in small samples.
#'
#' The columns are those the computing methods use: the saved design of a
#' formula-interface extract, otherwise columns rebuilt by `.design_column()`. A
#' covariate that cannot be rebuilt is passed over. Each column is compared on the
#' rows where it, the treatment and the mediators are observed. Not found: a
#' rounded or noisy product, a nonlinear function of the mediator, and the other
#' cases listed under `?"pmed-formula"`.
#' @param extract A `medfit::MediationData` or `medfit::ParallelMediationData`.
#' @param treatment The treatment name.
#' @param mediator,column The mediator and the column found.
#' @return `.product_column()`: `NULL`, or a list with `mediator` and `column`.
#'   `.product_column_text()`: the first part of the message.
#'   `.product_column_advice()`: what to write instead, for a supported model.
#'   `.product_column_stop()`: `NULL`, invisibly, or an error.
#' @name product-column
#' @keywords internal
NULL

#' @rdname product-column
#' @keywords internal
.product_column <- function(extract) {
  data <- extract@data
  # The formula interface and a marked extract model the interaction itself.
  if (is.null(data) || !is.null(attr(extract, "probmed_xm", exact = TRUE))) return(NULL)
  treatment <- extract@treatment
  mediators <- if (S7::S7_inherits(extract, medfit::ParallelMediationData)) {
    extract@mediators
  } else {
    extract@mediator
  }
  saved <- NULL
  if (!is.null(attr(extract, "probmed_design", exact = TRUE))) {
    # An unusable saved design is reported by the refit check.
    saved <- tryCatch(.design_matrices(extract)$y, error = function(e) NULL)
    if (is.null(saved)) return(NULL)
  }
  column <- function(label) {
    if (!is.null(saved)) {
      # Without an intercept, medfit drops the first column; the refit check reports that.
      return(if (label %in% colnames(saved)) saved[, label])
    }
    tryCatch(suppressWarnings(.design_column(label, data)), error = function(e) {
      # The treatment and mediators are named by the user, so an ambiguous name is the data column.
      if (label %in% c(treatment, mediators) && is.numeric(data[[label]])) data[[label]]
    })
  }
  main <- lapply(c(treatment, mediators), column)
  if (any(vapply(main, is.null, logical(1)))) return(NULL)
  main <- do.call(cbind, main)
  # Largest absolute value 1, so that squares and products stay in the double range.
  center <- function(v) {
    v <- v - mean(v)
    if (any(v != 0)) v / max(abs(v)) else v
  }
  size <- function(v) sqrt(sum(v^2))

  for (label in setdiff(extract@outcome_predictors, c("(Intercept)", treatment, mediators))) {
    z <- column(label)
    if (is.null(z)) next
    # Rows are chosen for this column alone: a missing value in another covariate says nothing.
    keep <- rowSums(!is.finite(cbind(main, z))) == 0
    if (sum(keep) <= ncol(main) + 2L) next
    x <- apply(main[keep, , drop = FALSE], 2L, center)
    base <- qr(cbind(1, x), tol = 1e-11)
    z <- center(z[keep])
    u <- qr.resid(base, z)
    if (size(u) <= 1e-11 * size(z)) next
    u <- u / size(u)
    for (j in seq_along(mediators)) {
      product <- x[, 1L] * x[, j + 1L]
      r <- qr.resid(base, product)
      # The product is itself linear in the treatment and the mediators.
      if (size(r) <= 1e-8 * size(product)) next
      if (size(r - u * sum(u * r)) <= 1e-6 * size(r)) {
        return(list(mediator = mediators[j], column = label))
      }
    }
  }
  NULL
}

#' @rdname product-column
#' @keywords internal
.product_column_text <- function(extract, mediator, column) {
  paste0("in these data, the covariate `", column, "` equals the product of `", extract@treatment,
         "` and `", mediator, "` up to a linear function of them, so it would be held fixed while `",
         mediator, "` varies and the result would be wrong. A covariate can also match the product ",
         "by chance, when the sample or a treatment group is very small; the two models cannot then ",
         "be told apart (GitHub #219)")
}

#' @rdname product-column
#' @keywords internal
.product_column_advice <- function(treatment, mediator, column) {
  # The extract stores `YP` for an outcome `log(YP)`, so the advice does not repeat the outcome.
  term <- deparse1(call("*", as.name(treatment), as.name(mediator)))
  paste0("If the interaction is intended, leave `", column, "` out and put `", term, "` in the ",
         "outcome formula of the formula interface.")
}

#' @rdname product-column
#' @keywords internal
.product_column_stop <- function(extract) {
  found <- .with_preserved_rng(.product_column(extract))
  if (is.null(found)) return(invisible(NULL))
  # The formula interface refuses X:M unless both responses are continuous.
  continuous <- !S7::S7_inherits(extract, medfit::ParallelMediationData) &&
    !is.null(tryCatch(.xm_check_continuous(extract), error = function(e) NULL))
  advice <- if (continuous) {
    .product_column_advice(extract@treatment, found$mediator, found$column)
  } else {
    "A treatment-by-mediator interaction is not supported for this model."
  }
  stop("pmed() cannot use this model: ",
       .product_column_text(extract, found$mediator, found$column), ". ", advice, call. = FALSE)
}
