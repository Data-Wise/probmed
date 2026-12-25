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
    # Whole strings are compared: substring() stops on text with invalid bytes.
    if (label != v && startsWith(label, v) &&
        label %in% paste0(v, unique(as.character(data[[v]])))) {
      out <- c(out, v)
    }
  }
  out
}

#' Which columns can a model's labels stand for?
#'
#' An extract keeps only the column names. `A1` may be a data column or the dummy for level `1` of
#' a factor `A`. Each reading is a set of labels taken as dummies. A reading counts only when its
#' dummies are complete default sets: part of a set, or another one, shows that the model used other
#' contrasts. A complete set gives the same residuals under any contrasts.
#' @return A list of character vectors, one per possible reading.
#' @keywords internal
.label_readings <- function(labels, data, intercept) {
  from <- lapply(labels, .factor_dummy_sources, data = data)
  names(from) <- labels
  can <- lengths(from) > 0L
  either <- labels[can & labels %in% names(data)]
  if (length(either) > 4L) return(list())
  picks <- unlist(lapply(0:length(either), function(m) utils::combn(either, m, simplify = FALSE)), recursive = FALSE)
  readings <- lapply(picks, function(p) c(labels[can & !labels %in% names(data)], p))
  Filter(function(dummies) .complete_dummies(dummies, unique(unlist(from[dummies])), data, intercept), readings)
}

#' @rdname dot-label_readings
#' @keywords internal
.complete_dummies <- function(dummies, sources, data, intercept) {
  spare <- !intercept # without an intercept one factor keeps all its levels
  for (v in sources) {
    lev <- paste0(v, levels(as.factor(data[[v]])))
    given <- intersect(lev, dummies)
    if (setequal(given, lev[-1L])) next
    if (!spare || !setequal(given, lev)) return(FALSE)
    spare <- FALSE
  }
  TRUE
}

#' Functions that a model-matrix column label may call
#'
#' None of them calls a function that it is given or has a side effect other than drawing random
#' numbers, so running one is harmless even when the label holds text from a factor that the stored
#' data lack.
#' @keywords internal
.label_functions <- c(
  "(", "+", "-", "*", "/", "^", "%%", "%/%", "%in%", ":", "[", "==", "!=", "<", ">", "<=", ">=",
  "!", "&", "|", "I", "c", "abs", "sign", "sqrt", "exp", "expm1", "log", "log2", "log10", "log1p",
  "sin", "cos", "tan", "asin", "acos", "atan", "atan2", "sinh", "cosh", "tanh", "asinh", "acosh",
  "atanh", "sinpi", "cospi", "tanpi", "gamma", "lgamma", "digamma", "trigamma", "beta", "lbeta",
  "factorial", "choose", "floor", "ceiling", "round", "signif", "trunc", "cumsum", "cumprod",
  "cummax", "cummin", "min", "max", "pmin", "pmax", "sum", "prod", "mean", "median", "var", "sd",
  "mad", "IQR", "quantile", "range", "length", "rank", "scale", "ifelse", "is.na", "xor", "cbind",
  "rowSums", "rowMeans", "as.numeric", "as.double", "as.integer", "as.logical", "as.vector",
  "unclass", "pnorm", "qnorm", "dnorm", "plogis", "qlogis", "dlogis", "poly", "ns", "bs", "cut",
  "findInterval", "factor", "as.factor", "ordered", "as.ordered", "droplevels", "relevel",
  "interaction", "levels", "C", "rnorm", "runif", "rbinom", "as.character", "paste", "paste0",
  "tolower", "toupper", "trimws", "sub", "gsub", "substr", "substring", "nchar", "startsWith",
  "endsWith"
)

#' Read a model-matrix column label as its components
#'
#' A label such as `log(C):Gyes` joins components by `:`. Text from the data (a factor level) enters
#' a component only after a complete term: a column name or a call. The label is therefore read from
#' the left. Text after a categorical column is compared with its levels and never evaluated. A
#' component is evaluated only when it is one plain call of `.label_functions`, and nothing is
#' evaluated after a component that could not be read.
#' @param label A model-matrix column label.
#' @param data The stored data, or `NULL`: nothing is evaluated then.
#' @param env Where the functions of a call are looked up.
#' @return A list of components, each a list with `text`; `vars`, the variables behind it; `value`,
#'   its numeric column, or `NULL` when it is not rebuilt; `factor`, the column or call whose level it
#'   names; `term`, whether the text is a term with no level; `hits`, every level or suffix that
#'   could end the component; and `clash`, whether the data allow more than one reading.
#' @name label-parts
#' @keywords internal
.label_parts <- function(label, data = NULL, env = baseenv()) {
  parts <- list()
  if (is.na(label)) return(parts)
  label <- enc2utf8(label)
  clean <- is.data.frame(data)
  while (nzchar(label)) {
    part <- if (is.data.frame(data)) .label_column_part(label, data)
    if (is.null(part) && clean) part <- .label_call_part(label, data, env)
    if (is.null(part)) {
      clean <- FALSE
      text <- .first_component(label)
      part <- list(text = text, vars = .label_component_vars(text), term = FALSE, clash = FALSE)
    }
    if (part$clash) clean <- FALSE
    parts <- c(parts, list(part))
    label <- .byte_text(label, nchar(part$text, "bytes") + 2L)
  }
  parts
}

#' @rdname label-parts
#' @keywords internal
.label_column_part <- function(label, data) {
  hits <- list()
  for (v in names(data)) for (name in c(v, paste0("`", v, "`"))) {
    if (startsWith(label, enc2utf8(name))) {
      hits <- c(hits, list(.label_match(label, name, data[[v]], v)))
    }
  }
  hits <- hits[lengths(hits) > 0L]
  # A column named `o.L` comes before the linear contrast of `o`.
  named <- vapply(hits, function(h) h$term || !is.null(h$factor) || !is.null(h$value), logical(1))
  if (any(named)) hits <- hits[named]
  if (!length(hits)) return(NULL)
  size <- vapply(hits, function(h) nchar(h$text, "bytes"), integer(1))
  best <- hits[size == max(size)]
  part <- best[[1L]]
  part$vars <- unique(unlist(lapply(best, `[[`, "vars")))
  # A stored dummy `armB` does not hide that the label names a level of `arm`.
  part$factor <- unlist(lapply(best, `[[`, "factor"))[1L]
  part$clash <- length(best) > 1L || .label_clash(label, unlist(lapply(hits, `[[`, "hits")), part$text, data)
  part
}

#' @rdname label-parts
#' @keywords internal
.label_call_part <- function(label, data, env) {
  lead <- .leading_call(label)
  if (is.null(lead) || !.is_plain_call(lead)) return(NULL)
  value <- tryCatch(suppressWarnings(eval(.parse_label(lead), data, env)), error = function(e) NULL)
  part <- .label_match(label, lead, value, lead)
  if (is.null(part)) return(NULL)
  part$clash <- .label_clash(label, part$hits, part$text, data)
  # A logical call has its `TRUE`, and a level of a factor made in the formula is not rebuilt.
  if (is.logical(value) || !is.null(part$factor)) part["value"] <- list(NULL)
  part
}

#' @rdname label-parts
#' @param hits The levels that start the label, with their variable; `text` is the longest of them.
#' @keywords internal
.label_clash <- function(label, hits, text, data) {
  # `Ga:C` is the level `a:C`, or the level `a` in an interaction when what follows it is a term.
  any(vapply(setdiff(hits, text), function(hit) {
    rest <- .byte_text(label, nchar(hit, "bytes") + 2L)
    lead <- .leading_call(rest)
    !is.null(.label_column_part(rest, data)) || !is.null(lead) && .is_plain_call(lead)
  }, logical(1)))
}

#' @rdname label-parts
#' @param name,value,key The text, the values and the name of the term that starts the label.
#' @keywords internal
.label_match <- function(label, name, value, key) {
  is_cat <- is.factor(value) || is.character(value) || is.logical(value)
  known <- if (is.factor(value)) levels(value) else if (is_cat) unique(as.character(value))
  known <- known[!is.na(known)]
  # model.matrix() treats dates and times as numbers.
  if (inherits(value, c("Date", "POSIXct", "difftime"))) value <- as.numeric(value)
  suffix <- if (is.logical(value) || (is.numeric(value) && NCOL(value) == 1L)) "" else colnames(value)
  if (is.numeric(value) && NCOL(value) > 1L) suffix <- c(suffix, seq_len(ncol(value)))
  if (is.factor(value)) {
    contrast <- attr(value, "contrasts", exact = TRUE)
    if (is.matrix(contrast)) suffix <- c(suffix, colnames(contrast))
    if (is.character(contrast)) suffix <- c(suffix, seq_along(known)[-1L] - 1L)
    if (is.ordered(value) || identical(contrast, "contr.poly")) {
      suffix <- c(suffix, ".L", ".Q", ".C", paste0("^", seq_along(known)))
    }
  }
  full <- enc2utf8(paste0(rep(name, length(known) + length(suffix)), c(known, suffix)))
  hit <- which(full == label | startsWith(label, paste0(full, ":")))
  if (!length(hit)) return(NULL)
  best <- hit[which.max(nchar(full[hit], "bytes"))]
  part <- list(text = full[best], hits = full[hit], term = identical(c(known, suffix)[best], ""))
  # The stored model frame of an extract made without `data` has columns named `cut(X, 3)`.
  expr <- .parse_label(name)
  part$vars <- unique(c(key, if (is.call(expr)) all.vars(expr)))
  if (best <= length(known)) {
    if (!is.logical(value)) part$factor <- key
    part$term <- FALSE
    # The column of a level is its indicator under treatment contrasts only.
    if (is.null(attr(value, "contrasts", exact = TRUE)) &&
        getOption("contrasts")[[1L]] %in% c("contr.treatment", "contr.SAS")) {
      part$value <- as.numeric(as.character(value) == known[best])
    }
  } else if (part$term) {
    part$value <- as.numeric(value)
  } else if (is.factor(value) && !grepl("^([.][LQC]|\\^[0-9]+)$", c(known, suffix)[best])) {
    # A column of the factor's own contrasts; the polynomial columns of `o` are functions of its order.
    part$factor <- key
  }
  part
}

#' @rdname label-parts
#' @keywords internal
.is_plain_call <- function(text) {
  expr <- .parse_label(text)
  allowed <- function(e) {
    if (!is.call(e)) return(TRUE)
    head <- e[[1L]]
    if (is.call(head) && identical(head[[1L]], quote(`::`)) &&
        as.character(head[[2L]]) %in% c("base", "stats", "splines")) {
      head <- head[[3L]]
    }
    # C() runs a contrast function that it is given.
    is.name(head) && as.character(head) %in% .label_functions &&
      !(identical(head, quote(C)) && length(e) > 2L) && all(vapply(as.list(e)[-1L], allowed, logical(1)))
  }
  # `name(...)`, not an operator, an index or a call of a call.
  is.call(expr) && startsWith(text, paste0(deparse1(expr[[1L]], backtick = TRUE), "(")) && allowed(expr)
}

#' @rdname label-parts
#' @keywords internal
.label_column <- function(label, data, env = baseenv()) {
  # The product of the components, or NULL when one of them is not rebuilt.
  out <- 1
  for (part in .label_parts(label, data, env)) {
    if (part$clash || length(part$value) != nrow(data)) return(NULL)
    out <- out * part$value
  }
  if (length(out) == nrow(data)) out
}

#' Build a model formula from model-matrix column labels
#'
#' Fitting the formula evaluates the labels, so a label that is not a column name or a product of
#' terms read by `.label_parts()` stops here. The response is a column name; when the data lack it,
#' only a plain call such as `log(Y)` is read as one.
#' @keywords internal
.label_formula <- function(labels, response = NULL, data, env = parent.frame()) {
  is_terms <- function(label) {
    if (is.symbol(.parse_label(label))) return(TRUE)
    all(vapply(.label_parts(label, data, env), function(part) {
      part$term && !part$clash && length(part$value) == nrow(data) &&
        (is.symbol(.parse_label(part$text)) || .is_plain_call(part$text))
    }, logical(1)))
  }
  bad <- labels[!vapply(labels, is_terms, logical(1))]
  if (length(bad)) {
    stop("the model column `", bad[1L], "` cannot be rebuilt from the data: store a factor or an ",
         "unusual transformation as its own numeric column", call. = FALSE)
  }
  if (!is.null(response)) {
    is_call <- !response %in% names(data) && .is_plain_call(response)
    response <- if (is_call) .parse_label(response) else as.name(response)
  }
  stats::reformulate(if (length(labels)) labels else "1", response = response, env = env)
}

#' Rebuild one model-matrix column from the stored data
#' @keywords internal
.design_column <- function(label, data) {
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
         .byte_text(label, nchar(dummy_of[1L], "bytes") + 1L), "` of factor `",
         dummy_of[1L], "`. Use the formula interface (which keeps the fitted ",
         "design) or rename the data column.", call. = FALSE)
  }
  # An extract does not carry the original formula's evaluation environment.
  if (is_num_col && is.call(.parse_label(label))) {
    stop("pmed() cannot tell whether the model column `", label,
         "` is a numeric data column or a transformed predictor. ",
         "Use the formula interface.", call. = FALSE)
  }
  if (is_num_col) return(as.numeric(data[[label]]))
  if (length(dummy_of)) {
    if (.is_plain_call(label) || .label_column_part(label, data)$clash) {
      stop("pmed() cannot tell whether the model column `", label,
           "` is a transformed predictor or a factor indicator. ",
           "Use the formula interface.", call. = FALSE)
    }
    return(as.numeric(paste0(dummy_of, as.character(data[[dummy_of]])) == label))
  }
  val <- .label_column(label, data)
  if (!is.null(val)) return(val)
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

#' Is this a Gaussian SEM extract (lavaan or `medfit::fit_sem()`)?
#' @keywords internal
.is_gaussian_sem <- function(extract) {
  isTRUE(extract@source_package %in% c("lavaan", "medfit")) &&
    .is_gaussian(extract@family_m) && .is_gaussian(extract@family_y)
}

#' Design matrices for refitting both equations
#'
#' SEM extracts carry no `m_(Intercept)` or `y_(Intercept)`, even with a mean structure, so
#' `.design_matrices()` leaves the column out and a refit would go through the origin (#243).
#' An `lm`/`glm` extract without an intercept was fitted without one and stays so.
#' @keywords internal
.refit_design <- function(extract) {
  design <- .design_matrices(extract)
  if (.is_gaussian_sem(extract)) design <- lapply(design, .mbco_with_intercept)
  design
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
