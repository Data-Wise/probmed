#' Observed-sample covariate standardization
#'
#' For a binary mediator or outcome, covariates do not cancel in the
#' cross-world contrast, so P_med is standardized over the empirical covariate
#' distribution of the analysis rows: each of the `n_sim` pairs draws one row
#' uniformly and uses its covariate values in both arms (Definition 1 with the
#' target held fixed at the observed rows). Gaussian additive models are not
#' standardized: their covariate shifts cancel exactly.
#'
#' medfit stores predictors as model-matrix column names (`"C"`, `"Fb"`,
#' `"log(abs(C) + 1)"`), so the design is rebuilt column by column from the
#' stored data.
#'
#' @name standardize
#' @keywords internal
NULL

#' Data variables a model-matrix column label refers to
#' @keywords internal
.label_vars <- function(label, data) {
  direct <- tryCatch(all.vars(str2lang(label)), error = function(e) character(0))
  direct <- intersect(direct, names(data))
  if (length(direct)) return(direct)
  # Factor dummy column: <variable><level>
  is_cat <- vapply(data, function(v) is.factor(v) || is.character(v), logical(1))
  cands <- names(data)[is_cat]
  is_lgl <- vapply(data, is.logical, logical(1))
  c(cands[vapply(cands, function(v) startsWith(label, v), logical(1))],
    names(data)[is_lgl][paste0(names(data)[is_lgl], "TRUE") == label])
}

#' Categorical variables whose `<variable><level>` dummy name equals `label`
#'
#' A logical column `L` enters a model matrix as the dummy `LTRUE`.
#' @keywords internal
.factor_dummy_sources <- function(label, data) {
  is_cat <- vapply(data, function(v) is.factor(v) || is.character(v) || is.logical(v),
                   logical(1))
  out <- character(0)
  for (v in names(data)[is_cat]) {
    if (startsWith(label, v) && nchar(label) > nchar(v) &&
        substring(label, nchar(v) + 1L) %in% unique(as.character(data[[v]]))) {
      out <- c(out, v)
    }
  }
  out
}

#' Rebuild one model-matrix column from the stored data
#' @keywords internal
.design_column <- function(label, data) {
  n <- nrow(data)
  dummy_of <- .factor_dummy_sources(label, data)
  is_num_col <- label %in% names(data) &&
    (is.numeric(data[[label]]) || is.logical(data[[label]]))
  # A raw column named `LTRUE` keeps the meaning it had before logical dummies
  # were rebuilt (0.7.0); only factor and character sources are ambiguous with it.
  if (is_num_col) dummy_of <- dummy_of[!vapply(dummy_of, function(v) is.logical(data[[v]]), logical(1))]
  if (length(dummy_of) > 1L) {
    stop("Ambiguous factor column ", label, ". Use the formula interface.", call. = FALSE)
  }
  if (is_num_col && length(dummy_of)) {
    stop("pmed() cannot tell whether the model column `", label, "` is the ",
         "numeric data column `", label, "` or the dummy for level `",
         substring(label, nchar(dummy_of[1L]) + 1L), "` of factor `",
         dummy_of[1L], "`. Use the formula interface (which keeps the fitted ",
         "design) or rename the data column.", call. = FALSE)
  }
  # An extract does not carry the original formula's evaluation environment.
  expr <- tryCatch(str2lang(label), error = function(e) NULL)
  if (is_num_col && is.call(expr)) {
    stop("pmed() cannot tell whether the model column `", label,
         "` is a numeric data column or a transformed predictor. ",
         "Use the formula interface.", call. = FALSE)
  }
  if (is_num_col) return(as.numeric(data[[label]]))
  # `A:B` with two numeric data columns is their product; evaluating it would
  # run R's sequence operator instead.
  parts <- strsplit(label, ":", fixed = TRUE)[[1L]]
  if (length(parts) == 2L && all(parts %in% names(data)) &&
      all(vapply(parts, function(p) is.numeric(data[[p]]) || is.logical(data[[p]]),
                 logical(1)))) {
    return(as.numeric(data[[parts[1L]]]) * as.numeric(data[[parts[2L]]]))
  }
  if (is.call(expr) && length(dummy_of)) {
    stop("pmed() cannot tell whether the model column `", label,
         "` is a transformed predictor or a factor indicator. ",
         "Use the formula interface.", call. = FALSE)
  }
  val <- tryCatch(eval(expr, data, baseenv()), error = function(e) NULL)
  if (is.numeric(val) && length(val) == n) return(as.numeric(val))
  if (length(dummy_of)) {
    level <- substring(label, nchar(dummy_of) + 1L)
    return(as.numeric(as.character(data[[dummy_of]]) == level))
  }
  stop("pmed() cannot rebuild the model column `", label, "` from the stored ",
       "data. Use the formula interface or refit with namespace-qualified transformations.",
       call. = FALSE)
}

#' Stop for a saved design that cannot be used as fitted
#'
#' The condition has class `probmed_saved_design`, so the refit check can tell
#' it from the changed-data stop, which must reach the caller unchanged.
#' @keywords internal
.saved_design_stop <- function() {
  stop(structure(class = c("probmed_saved_design", "error", "condition"), list(
    message = paste0("The saved design of this extract does not match its predictors or data. ",
                     "Refit with the formula interface of pmed()."),
    call = NULL)))
}

#' Rebuild the mediator and outcome design matrices of an extracted model
#'
#' Column names match the coefficient names without their `m_` / `y_` prefix.
#' When the formula method attached the fitted model matrices (private
#' attribute `probmed_design`), they require unchanged analysis data, and an
#' equation whose saved matrix is missing, has the wrong number of rows or
#' lacks a needed column stops rather than being rebuilt.
#' Bare extracts can reconstruct namespace-qualified transformations.
#' Use the formula interface for custom or locally redefined transformations.
#' @keywords internal
.design_matrices <- function(extract) {
  data <- extract@data
  fitted <- attr(extract, "probmed_design", exact = TRUE)
  if (!is.null(fitted) && !is.list(fitted)) {
    .saved_design_stop()
  }
  if (!is.null(fitted)) {
    snapshot <- fitted$data_snapshot
    current <- serialize(data, NULL)
    # Reserialize an older snapshot if the R writer version has changed.
    if (!identical(current, snapshot) &&
          !(is.raw(snapshot) && identical(current, serialize(unserialize(snapshot), NULL)))) {
      stop("The data have changed since the design was fitted. Refit with the formula interface.",
           call. = FALSE)
    }
  }
  build <- function(prefix, predictors) {
    labels <- setdiff(predictors, "(Intercept)")
    has_int <- paste0(prefix, "(Intercept)") %in% names(extract@estimates)
    want <- c(if (has_int) "(Intercept)", labels)
    if (!is.null(fitted)) {
      # A saved design is used as fitted or not at all: rebuilding it from the
      # data could change the model (a locally defined function, say).
      fm <- fitted[[sub("_$", "", prefix)]]
      if (!(is.matrix(fm) && identical(nrow(fm), nrow(data)) &&
            all(want %in% colnames(fm)))) {
        .saved_design_stop()
      }
      return(unclass(fm)[, want, drop = FALSE])
    }
    cols <- lapply(labels, .design_column, data = data)
    D <- do.call(cbind, c(list(), cols))
    if (is.null(D)) D <- matrix(numeric(0), nrow(data), 0)
    colnames(D) <- labels
    if (paste0(prefix, "(Intercept)") %in% names(extract@estimates)) {
      D <- cbind("(Intercept)" = 1, D)
    }
    D
  }
  list(m = build("m_", extract@mediator_predictors),
       y = build("y_", extract@outcome_predictors))
}

#' Does this model need covariate standardization?
#' @keywords internal
.needs_standardization <- function(extract) {
  length(.covariate_terms(extract)) > 0 &&
    !(.is_gaussian(extract@family_m) && .is_gaussian(extract@family_y))
}

#' Per-row covariate linear predictors at x = 0 and m = 0
#'
#' `coef_m` / `coef_y` are named by design column (no prefix). Returns the
#' mediator and outcome linear predictors with the treatment and mediator
#' contributions removed, one value per analysis row.
#' @keywords internal
.std_linear_predictors <- function(design, coef_m, coef_y, treatment, mediator) {
  # Binary path only; X:M models are Gaussian (guarded), so `X:M` never reaches here as a covariate.
  keep_m <- setdiff(colnames(design$m), treatment)
  keep_y <- setdiff(colnames(design$y), c(treatment, mediator))
  list(
    m = drop(design$m[, keep_m, drop = FALSE] %*% coef_m[keep_m]),
    y = drop(design$y[, keep_y, drop = FALSE] %*% coef_y[keep_y])
  )
}

#' Split a joint coefficient vector into mediator and outcome parts
#' @keywords internal
.split_coefs <- function(theta, design) {
  list(
    m = stats::setNames(unname(theta[paste0("m_", colnames(design$m))]), colnames(design$m)),
    y = stats::setNames(unname(theta[paste0("y_", colnames(design$y))]), colnames(design$y))
  )
}

#' Standardization inputs for one coefficient vector, or NULLs if not needed
#'
#' `theta` is a joint coefficient vector named `m_<col>` / `y_<col>`.
#' @keywords internal
.std_for <- function(extract, theta, design = NULL) {
  if (!.needs_standardization(extract)) return(list(m = NULL, y = NULL))
  if (is.null(design)) design <- .design_matrices(extract)
  co <- .split_coefs(theta, design)
  .std_linear_predictors(design, co$m, co$y, extract@treatment, extract@mediator)
}
