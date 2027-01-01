#' Stops for models that `pmed()` would compute wrongly (#247)
#'
#' An extract holds coefficients and their names. For six kinds of `lm()`/`glm()` model the numbers do
#' not mean what the name suggests, or a term moves with the mediator while `pmed()` holds it fixed:
#'
#' * a factor covariate that is not coded by level indicators, when P_med is standardized over it;
#' * a stored product of the treatment and a mediator inside another outcome term, such as `poly(XM, 2)`;
#' * a mediator model fitted for a transformed mediator (`log(M) ~ ...`);
#' * in a parallel model, a factor treatment whose coefficient is not active minus reference;
#' * in a parallel model, a mediator model with a coefficient for every arm and no intercept;
#' * in a parallel model, mediator models whose treatment coefficients have different reference arms.
#'
#' The stops read medfit's record of each equation (`.equation_record()`) and, without it, the
#' coefficient names and the stored data. What neither shows is unknown and does not stop. Names and
#' recorded terms are read as text and not evaluated, and no contrast function is called. The exception
#' is the treatment and mediator column of the product test, which `.design_column()` rebuilds as in 0.7.5:
#' it evaluates only a plain call of `.label_functions`, such as `log(X)`.
#'
#' @param extract A `medfit::MediationData` or `medfit::ParallelMediationData`.
#' @param caller The function named in the message.
#' @param additive Is `extract` for `pmed_probability_sensitivity()`, which takes additive Gaussian
#'   models with one mediator only? The coding of factors does not matter there.
#' @return `.extract_stops()`: `NULL`, invisibly, or an error.
#' @name extract-stops
#' @keywords internal
NULL

#' @rdname extract-stops
#' @keywords internal
.extract_stops <- function(extract, caller = "pmed()", additive = FALSE) {
  eqs <- .equation_record(extract)
  parallel <- S7::S7_inherits(extract, medfit::ParallelMediationData)
  found <- if (parallel) {
    .every_arm(extract, eqs)
  } else if (!additive) {
    .covariate_coding(extract, eqs)
  }
  if (is.null(found) && parallel) found <- .treatment_coding(extract, eqs)
  if (is.null(found)) found <- .transformed_mediator(extract, eqs)
  if (is.null(found)) found <- .with_preserved_rng(.hidden_product(extract, eqs$y, additive))
  if (is.null(found)) return(invisible(NULL))
  stop(caller, " cannot use this model: ", found, " (GitHub #247).", call. = FALSE)
}

#' @rdname extract-stops
#' @param prefix The prefix of one equation's estimates, such as `"m1_"`.
#' @return `.equation_labels()`: the names of its estimated coefficients, without the prefix.
#' @keywords internal
.equation_labels <- function(extract, prefix) {
  est <- extract@estimates
  names <- names(est)[!is.na(est)]
  # A hand-built extract may have no names.
  if (is.null(names)) return(character(0))
  vapply(names[startsWith(names, prefix)], .byte_text, "", from = nchar(prefix) + 1L, USE.NAMES = FALSE)
}

# ---- factor coding -----------------------------------------------------------

#' The factors of one equation and how they are coded
#'
#' The record comes first. Without it, the `contrasts` attribute of a data column counts, except when a
#' level is not observed: `lm()` then drops the attribute.
#' @rdname extract-stops
#' @param eq One entry of `.equation_record()`.
#' @param data The stored data, or `NULL`.
#' @return `.coded_factors()`: a list with one entry per factor: `names` (as written in a coefficient
#'   name), `levels`, and `coding`: `"indicators"`, `"other"`, a contrast matrix with a row per level, or
#'   `NULL` when unknown; and `reference`, the left-out level of `"indicators"`.
#' @keywords internal
.coded_factors <- function(eq, data) {
  one <- function(name, levels, contrast) {
    coding <- if (is.matrix(contrast) && is.numeric(contrast) && nrow(contrast) == length(levels)) {
      if (is.null(colnames(contrast))) colnames(contrast) <- seq_len(ncol(contrast))
      contrast
    } else if (is.character(contrast) && length(contrast) == 1L) {
      # A function known by name only: its columns are known for those of `stats`.
      if (contrast %in% c("contr.treatment", "contr.SAS")) {
        "indicators"
      } else if (contrast %in% c("contr.sum", "contr.helmert", "contr.poly")) {
        "other"
      }
    }
    # The arm that the indicators of `stats` leave out.
    reference <- if (identical(coding, "indicators")) levels[if (contrast == "contr.SAS") length(levels) else 1L]
    list(names = c(name, paste0("`", name, "`")), levels = levels, coding = coding, reference = reference)
  }
  if (eq$design) {
    # `xlevels` leaves out logical variables.
    return(lapply(names(eq$contrasts), function(v) {
      levels <- eq$xlevels[[v]]
      one(v, if (is.null(levels)) c("FALSE", "TRUE") else levels, eq$contrasts[[v]])
    }))
  }
  is_cat <- vapply(data, function(v) is.factor(v) || is.character(v) || is.logical(v), logical(1))
  lapply(names(data)[is_cat], function(v) {
    x <- data[[v]]
    observed <- unique(as.character(x[!is.na(x)]))
    levels <- if (is.factor(x)) levels(x) else observed
    one(v, levels, if (setequal(levels, observed)) attr(x, "contrasts", exact = TRUE))
  })
}

#' The factor and the column behind a name such as `G1`
#' @rdname extract-stops
#' @param text A coefficient name, or one of its components.
#' @return `.coded_column()`: the entry of `.coded_factors()` with `prefix` and `column` (the text after
#'   the factor's name), or `NULL` when no factor or more than one explains the name, or when it is the
#'   name of a numeric variable.
#' @keywords internal
.coded_column <- function(text, eq, data) {
  own <- if (eq$design) {
    c(attr(eq$terms, "term.labels"), setdiff(rownames(attr(eq$terms, "factors")), names(eq$contrasts)))
  } else {
    names(Filter(function(v) is.numeric(v) || is.logical(v), data))
  }
  if (text %in% own) return(NULL)
  hits <- list()
  for (f in .coded_factors(eq, data)) {
    columns <- c(f$levels, if (is.matrix(f$coding)) colnames(f$coding),
                 if (identical(f$coding, "other")) {
                   c(seq_along(f$levels), ".L", ".Q", ".C", paste0("^", seq_along(f$levels)))
                 })
    for (prefix in f$names) {
      column <- columns[match(text, paste0(prefix, columns))]
      if (!is.na(column)) hits <- c(hits, list(c(f, prefix = prefix, column = column)))
    }
  }
  if (length(hits) == 1L) hits[[1L]]
}

#' A factor covariate that is not coded by level indicators
#'
#' Standardization rebuilds a column `G1` as the indicator of level `1`. The mediator model matters, and
#' the outcome model only for a binary outcome: a covariate cancels in a Gaussian one. A saved design of
#' the formula interface is used as fitted, whatever its coding.
#' @rdname extract-stops
#' @param eqs The list from `.equation_record()`.
#' @return `.covariate_coding()`, `.treatment_coding()`, `.every_arm()`, `.transformed_mediator()` and
#'   `.hidden_product()`: what is wrong and what to do, for the message, or `NULL`.
#' @keywords internal
.covariate_coding <- function(extract, eqs) {
  if (!.needs_standardization(extract) || !is.null(attr(extract, "probmed_design", exact = TRUE))) return(NULL)
  data <- extract@data
  for (key in c("m", if (!.is_gaussian(extract@family_y)) "y")) {
    eq <- eqs[[key]]
    # The columns that the design is rebuilt from.
    labels <- if (key == "m") extract@mediator_predictors else extract@outcome_predictors
    for (label in setdiff(as.character(labels), c("(Intercept)", extract@treatment, extract@mediator))) {
      pieces <- vapply(.label_parts(label, data, evaluate = FALSE), `[[`, "", "text")
      for (i in seq_along(pieces)) {
        hit <- .coded_column(pieces[i], eq, data)
        if (is.null(hit) || !hit$column %in% hit$levels) next
        # With a column for every level, R codes indicators and does not use the contrasts.
        siblings <- vapply(paste0(hit$prefix, hit$levels), function(s) {
          paste(replace(pieces, i, s), collapse = ":")
        }, "")
        given <- if (is.matrix(hit$coding)) ncol(hit$coding) else length(hit$levels) - 1L
        if (given < length(hit$levels) && all(siblings %in% labels)) next
        wrong <- if (is.matrix(hit$coding)) {
          hit$column %in% colnames(hit$coding) &&
            !.all_near(hit$coding[, hit$column] - (hit$levels == hit$column), 0, 1e-8)
        } else {
          identical(hit$coding, "other")
        }
        if (wrong) {
          return(paste0("the factor covariate `", hit$names[1L], "` in ", eq$label, " is not coded by level ",
                        "indicators, but P_med would be averaged over the covariates as if `", pieces[i],
                        "` marked the level `", hit$column, "`. Fit the models again with the default contrasts ",
                        "(contr.treatment), or use the formula interface of pmed()"))
        }
      }
    }
  }
  NULL
}

#' A factor treatment whose coefficient is not active minus reference
#'
#' The mean of a level is its row of the contrast matrix times the coefficients. So a coefficient is the
#' difference between two levels exactly when their rows differ by 1 in its column and nowhere else. That
#' holds for treatment contrasts, (-0.5, 0.5), centered treatment contrasts and `MASS::contr.sdif()`. The
#' level with the larger row must be the later one, or the one that the column marks as an indicator.
#' @rdname extract-stops
#' @keywords internal
.treatment_coding <- function(extract, eqs) {
  treatment <- extract@treatment
  # The arms that the coefficient compares, in the first mediator model where they are known.
  first <- NULL
  for (j in seq_along(extract@mediators)) {
    eq <- eqs[[j]]
    hit <- .coded_column(treatment, eq, extract@data)
    if (is.null(hit)) next
    k <- hit$coding
    pair <- NULL
    if (is.matrix(k)) {
      # The names of the levels, when the model has a column for each: see `.every_arm()`.
      if (!hit$column %in% colnames(k)) next
      pair <- .level_difference(k, match(hit$column, colnames(k)))
      difference <- !is.null(pair)
      pair <- hit$levels[pair]
    } else {
      difference <- !identical(k, "other")
      if (!is.null(hit$reference)) pair <- c(hit$column, hit$reference)
    }
    if (!difference) {
      ordered <- grepl("^([.][LQC]|\\^[0-9]+)$", hit$column)
      return(paste0("in ", eq$label, ", the coefficient of the treatment `", treatment, "` is not the ",
                    "difference between an active and a reference level, because `", hit$names[1L],
                    if (ordered) "` is an ordered factor. Use factor(", if (ordered) hit$names[1L],
                    if (ordered) ", ordered = FALSE)" else "` has other contrasts. Use treatment contrasts (contr.treatment)",
                    " or a numeric treatment coded 0 and 1 in every model"))
    }
    if (length(pair) != 2L) next
    if (is.null(first)) {
      first <- list(pair = pair, label = eq$label)
    } else if (!identical(pair, first$pair)) {
      arms <- function(p) paste0("`", p[1L], "` with `", p[2L], "`")
      return(paste0("the mediator models have different reference arms: the coefficient of the treatment `", treatment,
                    "` compares ", arms(first$pair), " in ", first$label, " and ", arms(pair), " in ", eq$label,
                    ". Fit every model with the same contrasts of `", hit$names[1L], "`"))
    }
  }
  NULL
}

#' @rdname extract-stops
#' @param k A contrast matrix with a row per level.
#' @param column The number of the treatment's column.
#' @return `.level_difference()`: the numbers of the two levels when the coefficient of `column` is the mean of the
#'   first minus that of the second, else `NULL`.
#' @keywords internal
.level_difference <- function(k, column) {
  unit <- as.numeric(seq_len(ncol(k)) == column)
  marked <- which(k[, column] != 0)
  indicator <- if (length(marked) == 1L) marked else 0L
  for (i in seq_len(nrow(k))) {
    for (j in seq_len(nrow(k))[-i]) {
      if ((i > j || i == indicator) && .all_near(k[i, ] - k[j, ] - unit, 0, 1e-8)) return(c(i, j))
    }
  }
  NULL
}

#' A mediator model with a coefficient for every arm
#'
#' Without an intercept, such a coefficient is the mean of an arm, not a difference. `0 + site + arm` has
#' none for the reference arm and is accepted.
#' @rdname extract-stops
#' @keywords internal
.every_arm <- function(extract, eqs) {
  treatment <- extract@treatment
  for (j in seq_along(extract@mediators)) {
    labels <- .equation_labels(extract, paste0("m", j, "_"))
    if ("(Intercept)" %in% labels || !treatment %in% labels) next
    if (.has_every_level(treatment, labels, eqs[[j]], extract@data)) {
      return(paste0("the model of mediator `", extract@mediators[j], "` has no intercept and a coefficient for ",
                    "every level of the treatment, so that of `", treatment, "` is the mean of an arm and not a ",
                    "difference from the reference arm. This is not supported. Fit the mediator models again ",
                    "with an intercept, so that one arm is the reference"))
    }
  }
  NULL
}

#' @rdname extract-stops
#' @param label The coefficient name of one level.
#' @param labels The coefficient names of the equation.
#' @return `.has_every_level()`: does every level of the variable behind `label` have a coefficient?
#' @keywords internal
.has_every_level <- function(label, labels, eq, data) {
  hit <- .coded_column(label, eq, data)
  if (!is.null(hit)) {
    # A level that the data do not hold has no coefficient.
    levels <- hit$levels
    if (!eq$design) levels <- intersect(levels, unique(as.character(data[[hit$names[1L]]])))
    return(all(paste0(hit$prefix, levels) %in% labels))
  }
  if (!eq$design) {
    # A numeric column with the same name and values as the indicator: both readings are the mean of an arm.
    for (f in .coded_factors(eq, data)) {
      x <- as.character(data[[f$names[1L]]])
      for (prefix in f$names) {
        level <- f$levels[match(label, paste0(prefix, f$levels))]
        if (!is.na(level) && isTRUE(all.equal(as.numeric(data[[label]]), as.numeric(x == level))) &&
            all(paste0(prefix, unique(x[!is.na(x)])) %in% labels)) return(TRUE)
      }
    }
  }
  if (eq$design || is.numeric(data[[label]])) return(FALSE)
  # `I(arm == "b")TRUE`
  stem <- sub("(TRUE|FALSE)$", "", label)
  if (stem != label && is.call(.parse_label(stem))) return(all(paste0(stem, c("TRUE", "FALSE")) %in% labels))
  # `factor(arm)1`: contrasts give fewer coefficients than the variable has values.
  lead <- .label_factor(label, NULL)
  if (is.null(lead) || !startsWith(label, lead)) return(FALSE)
  vars <- intersect(all.vars(.parse_label(lead)), names(data))
  length(vars) > 0L && sum(startsWith(labels, lead)) >= nrow(unique(stats::na.omit(data[vars])))
}

# ---- responses and products --------------------------------------------------

#' A mediator model fitted for a transformed mediator
#'
#' Another spelling of the mediator, such as `factor(M)` for a binary one or `d$M`, is accepted when an
#' unweighted refit of the stored column gives the extract.
#' @rdname extract-stops
#' @keywords internal
.transformed_mediator <- function(extract, eqs) {
  mediators <- if (S7::S7_inherits(extract, medfit::ParallelMediationData)) extract@mediators else extract@mediator
  bare <- function(expr) {
    while (is.call(expr) && length(expr) == 2L && is.name(expr[[1L]]) &&
           as.character(expr[[1L]]) %in% c("(", "I", "as.numeric")) {
      expr <- expr[[2L]]
    }
    expr
  }
  for (j in seq_along(mediators)) {
    eq <- eqs[[j]]
    if (!eq$design || !isTRUE(attr(eq$terms, "response") == 1L)) next
    response <- bare(eq$terms[[2L]])
    same <- is.name(response) && as.character(response) == mediators[j] ||
      identical(response, bare(.parse_label(mediators[j]))) || deparse1(response) == mediators[j]
    if (!same) {
      refit <- .with_preserved_rng(if (length(mediators) > 1L) {
        .parallel_refit_agreement(extract)
      } else {
        .refit_agreement(extract, strict = !is.null(attr(extract, "probmed_xm", exact = TRUE)))
      })
      if (isTRUE(refit$status)) return(NULL)
      return(paste0(eq$label, " was fitted for `", deparse1(response), "`, not for `", mediators[j],
                    "`; a transformed mediator is not supported. Write the name of the mediator alone as the response. If ",
                    "both models are meant to use the transformed mediator, store it as its own column of `data` and ",
                    "use the name of that column in both"))
    }
  }
  NULL
}

#' A stored product of the treatment and a mediator inside another outcome term
#'
#' Each data column that an outcome term uses, other than as itself, gets the test of `.product_column()`;
#' a factor is tested by the indicator of each level, the column it has in a model.
#' @rdname extract-stops
#' @keywords internal
.hidden_product <- function(extract, eq, additive = FALSE) {
  data <- extract@data
  used <- .columns_in_terms(eq, .equation_labels(extract, "y_"), data)
  design <- if (length(used)) .product_design(extract)
  if (is.null(design)) return(NULL)
  used <- used[!names(used) %in% c(extract@treatment, design$mediators)]
  for (i in seq_along(used)) {
    name <- names(used)[i]
    x <- data[[name]]
    columns <- if (NCOL(x) != 1L) {
      # A term can use one column of a matrix, all of them or a mixture: unknown.
      next
    } else if (is.numeric(x) || is.logical(x)) {
      list(as.numeric(x))
    } else if (is.factor(x) || is.character(x)) {
      lapply(unique(as.character(x[!is.na(x)])), function(level) as.numeric(as.character(x) == level))
    }
    for (z in columns) {
      j <- .product_match(z, design$main)
      if (is.null(j)) next
      mediator <- design$mediators[j]
      advice <- if (!additive && .takes_interaction(extract)) {
        paste0("For a linear interaction, leave this term out and put `", .product_term(extract@treatment, mediator),
               "` in the outcome formula of the formula interface. Other functions of the product are not supported")
      } else {
        "A treatment-by-mediator interaction is not supported here"
      }
      return(paste0("the term `", used[[i]], "` of the outcome model uses `", name, "`, and ",
                    .product_column_text(extract, mediator, name, issue = FALSE), ". ", advice))
    }
  }
  NULL
}

#' Data columns that a model term uses other than as itself
#'
#' From the recorded terms, or else from the coefficient names: the text of a factor level is not a
#' variable name, and `poly(XM, 2)1` names a column of `poly(XM, 2)`.
#' @rdname extract-stops
#' @return `.columns_in_terms()`: a character vector with the term, named by the data column.
#' @keywords internal
.columns_in_terms <- function(eq, labels, data) {
  out <- character(0)
  add <- function(vars, term) {
    vars <- setdiff(intersect(vars, names(data)), names(out))
    out <<- c(out, stats::setNames(rep(term, length(vars)), vars))
  }
  if (eq$design) {
    variables <- as.list(attr(eq$terms, "variables"))[-1L]
    factors <- attr(eq$terms, "factors")
    for (term in colnames(factors)) {
      parts <- variables[factors[, term] > 0]
      if (length(parts) > 1L || !is.name(parts[[1L]])) add(unlist(lapply(parts, all.vars)), term)
    }
    return(out)
  }
  for (label in setdiff(labels, "(Intercept)")) {
    parts <- .label_parts(label, data, evaluate = FALSE)
    if (length(parts) == 1L && all(parts[[1L]]$vars %in% names(data)) &&
        (parts[[1L]]$term || !is.null(parts[[1L]]$factor) || label %in% paste0(names(data), "TRUE"))) next
    for (part in parts) add(part$vars, label)
  }
  out
}
