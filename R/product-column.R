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
  # The formula interface and a marked extract model the interaction itself.
  if (!is.null(attr(extract, "probmed_xm", exact = TRUE))) return(NULL)
  design <- .product_design(extract)
  if (is.null(design)) return(NULL)
  for (label in setdiff(extract@outcome_predictors, c("(Intercept)", extract@treatment, design$mediators))) {
    z <- design$column(label)
    j <- if (!is.null(z)) .product_match(z, design$main)
    if (!is.null(j)) return(list(mediator = design$mediators[j], column = label))
  }
  NULL
}

#' @rdname product-column
#' @return `.product_design()`: `NULL` when the treatment or a mediator cannot be rebuilt, or a list with
#'   `main` (their columns), `mediators` and `column()`, which returns the column behind a label.
#' @keywords internal
.product_design <- function(extract) {
  data <- extract@data
  if (is.null(data)) return(NULL)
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
  if (is.null(main[[1L]]) && is.null(saved)) main[1L] <- list(.two_arms(treatment, data))
  if (any(vapply(main, is.null, logical(1)))) return(NULL)
  list(main = do.call(cbind, main), mediators = mediators, column = column)
}

#' @rdname product-column
#' @return `.two_arms()`: for a treatment such as `factor(X)1`, or a factor with contrasts such as
#'   (-0.5, 0.5), the 0/1 column of the two-valued variable behind it, or `NULL`. Every coding of two arms
#'   gives the same product up to a linear function, so the label is not evaluated.
#' @keywords internal
.two_arms <- function(label, data) {
  lead <- .leading_call(label)
  vars <- if (is.null(lead)) {
    v <- names(data)[startsWith(label, names(data))]
    v <- v[!vapply(data[v], is.numeric, logical(1))]
    # `arm1` is a column of `arm`, not of a factor `a`: the rest must name a level or a contrast column.
    if (length(v) > 1L) {
      v <- Filter(function(name) {
        k <- attr(data[[name]], "contrasts", exact = TRUE)
        levels <- unique(as.character(data[[name]]))
        .byte_text(label, nchar(name, "bytes") + 1L) %in% c(levels, seq_along(levels), if (is.matrix(k)) colnames(k))
      }, v)
    }
    v
  } else {
    intersect(all.vars(.parse_label(lead)), names(data))
  }
  if (length(vars) != 1L || NCOL(data[[vars]]) != 1L) return(NULL)
  x <- as.character(data[[vars]])
  values <- unique(x[!is.na(x)])
  if (length(values) == 2L) as.numeric(x == values[1L])
}

#' @rdname product-column
#' @param z One column.
#' @param main The columns of the treatment (first) and the mediators.
#' @return `.product_match()`: the index of the mediator whose product with the treatment `z` is, up to a
#'   linear function of `main`, or `NULL`.
#' @keywords internal
.product_match <- function(z, main) {
  # Largest absolute value 1, so that squares and products stay in the double range.
  center <- function(v) {
    v <- v - mean(v)
    if (any(v != 0)) v / max(abs(v)) else v
  }
  size <- function(v) sqrt(sum(v^2))
  # Rows are chosen for this column alone: a missing value in another covariate says nothing.
  keep <- rowSums(!is.finite(cbind(main, z))) == 0
  if (sum(keep) <= ncol(main) + 2L) return(NULL)
  x <- apply(main[keep, , drop = FALSE], 2L, center)
  base <- qr(cbind(1, x), tol = 1e-11)
  z <- center(z[keep])
  u <- qr.resid(base, z)
  if (size(u) <= 1e-11 * size(z)) return(NULL)
  u <- u / size(u)
  for (j in seq_len(ncol(main) - 1L)) {
    product <- x[, 1L] * x[, j + 1L]
    r <- qr.resid(base, product)
    # The product is itself linear in the treatment and the mediators.
    if (size(r) <= 1e-8 * size(product)) next
    if (size(r - u * sum(u * r)) <= 1e-6 * size(r)) return(j)
  }
  NULL
}

#' @rdname product-column
#' @param issue Name the GitHub issue?
#' @keywords internal
.product_column_text <- function(extract, mediator, column, issue = TRUE) {
  paste0("in these data, the covariate `", column, "` equals the product of `", extract@treatment,
         "` and `", mediator, "` up to a linear function of them, so it would be held fixed while `",
         mediator, "` varies and the result would be wrong. A covariate can also match the product ",
         "by chance, when the sample or a treatment group is very small; the two models cannot then ",
         "be told apart", if (issue) " (GitHub #219)")
}

#' @rdname product-column
#' @keywords internal
.product_column_advice <- function(treatment, mediator, column) {
  # The extract stores `YP` for an outcome `log(YP)`, so the advice does not repeat the outcome.
  paste0("If the interaction is intended, leave `", column, "` out and put `",
         .product_term(treatment, mediator), "` in the outcome formula of the formula interface.")
}

#' @rdname product-column
#' @keywords internal
.product_term <- function(treatment, mediator) deparse1(call("*", as.name(treatment), as.name(mediator)))

#' @rdname product-column
#' @return `.takes_interaction()`: does the formula interface accept `X:M` for this model?
#' @keywords internal
.takes_interaction <- function(extract) {
  # It refuses X:M unless both responses are continuous.
  !S7::S7_inherits(extract, medfit::ParallelMediationData) &&
    !is.null(tryCatch(.xm_check_continuous(extract), error = function(e) NULL))
}

#' @rdname product-column
#' @keywords internal
.product_column_stop <- function(extract) {
  found <- .with_preserved_rng(.product_column(extract))
  if (is.null(found)) return(invisible(NULL))
  advice <- if (.takes_interaction(extract)) {
    .product_column_advice(extract@treatment, found$mediator, found$column)
  } else {
    "A treatment-by-mediator interaction is not supported for this model."
  }
  stop("pmed() cannot use this model: ",
       .product_column_text(extract, found$mediator, found$column), ". ", advice, call. = FALSE)
}
