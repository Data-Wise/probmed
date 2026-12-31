#' Refit agreement check for bare additive extracts (#209)
#'
#' An extract may be edited, and one from medfit before 0.27.0 has no
#' record of weights or an offset (see `.recorded_fit()` for the record), so
#' `pmed()` refits each equation without weights on `extract@data`, using the
#' design that the computing methods use (the saved design of a
#' formula-interface extract, otherwise one rebuilt by `.design_column()`), and compares
#' every coefficient (and, for a Gaussian equation, the residual SD) with the
#' extract. Agreement is not proof: weights or an offset that leave every
#' compared quantity unchanged pass (for example, constant weights in a binary
#' equation change only its covariance, which is compared but only warns).
#'
#' @param extract A `medfit::MediationData` (an `X:M` extract with the
#'   `probmed_xm` marker is checked with `strict = TRUE`).
#' @return A list: `status` (`TRUE` agrees, `FALSE` does not, `NA` cannot be
#'   checked), `reason` (why not, for `FALSE` or `NA`) and `vcov_agrees`
#'   (binary equations' model-based covariance; `NA` when not compared).
#' @name refit-check
#' @keywords internal
NULL

#' @rdname refit-check
#' @keywords internal
.refit_agreement <- function(extract, strict = FALSE) {
  na <- function(reason) list(status = NA, reason = reason, vcov_agrees = NA)
  pkg <- extract@source_package
  if (!is.character(pkg) || length(pkg) != 1L || !startsWith(pkg, "stats") %in% TRUE) {
    return(na(paste0("extracts from \"", paste(pkg, collapse = ""), "\" are not checked")))
  }
  dat <- extract@data
  if (!is.data.frame(dat)) return(na("the extract stores no data"))
  # A formula term named `(weights)` or `(offset)` makes lm()/glm() reuse it as
  # case weights or an offset (#211).
  reserved <- c("(weights)", "(offset)")
  preds <- c(extract@mediator_predictors, extract@outcome_predictors)
  if (any(preds %in% c(reserved, paste0("`", reserved, "`")))) {
    return(list(status = FALSE, vcov_agrees = NA,
                reason = "a predictor named `(weights)` or `(offset)` was used as weights or an offset"))
  }
  # Check both equations: a mismatch in one outranks an unverifiable other.
  fits <- list(m = .refit_equation(extract, "m", strict = strict),
               y = .refit_equation(extract, "y", strict = strict))
  for (res in fits) if (isFALSE(res$status)) return(res)
  for (res in fits) if (is.na(res$status)) return(res)
  # The plug-in reads the path slots, not `@estimates`; an edited slot must not pass.
  # medfit stores each slot as an exact copy of its coefficient, so require equality:
  # any tolerance in raw units would let a small edit through at a large treatment level.
  slot_ok <- function(slot, nm) {
    v <- extract@estimates[nm]
    !is.na(v) && length(slot) == 1L && is.finite(slot) && isTRUE(unname(slot) == unname(v))
  }
  # `c_prime` enters a binary outcome's plug-in; with no treatment term it is 0.
  y_trt <- paste0("y_", extract@treatment)
  slots <- list(a_path = slot_ok(extract@a_path, paste0("m_", extract@treatment)),
                b_path = slot_ok(extract@b_path, paste0("y_", extract@mediator)),
                c_prime = if (y_trt %in% names(extract@estimates)) {
                  slot_ok(extract@c_prime, y_trt)
                } else {
                  length(extract@c_prime) == 1L && isTRUE(extract@c_prime == 0)
                })
  bad <- names(slots)[!vapply(slots, isTRUE, logical(1))]
  if (length(bad)) {
    return(list(status = FALSE, vcov_agrees = NA,
                reason = paste0("the `", bad[1L], "` slot differs from the stored coefficients")))
  }
  if (isTRUE(strict)) {
    # Two separate least-squares fits have no cross-equation covariance.
    cross <- extract@vcov[fits$m$names, fits$y$names, drop = FALSE]
    if (!isTRUE(all(abs(cross) <= 1e-6 * outer(fits$m$se, fits$y$se)))) {
      return(list(status = FALSE, vcov_agrees = FALSE,
                  reason = "the covariance matrix has a nonzero cross-equation block"))
    }
  }
  vc <- c(fits$m$vcov_agrees, fits$y$vcov_agrees)
  list(status = TRUE, reason = NA_character_,
       vcov_agrees = if (any(vc %in% FALSE)) FALSE else if (all(is.na(vc))) NA else TRUE)
}

#' @rdname refit-check
#' @param eq `"m"` (mediator equation) or `"y"` (outcome equation).
#' @param strict Also require each equation's covariance block to equal the
#'   model-based one and a zero cross-equation block (the `X:M` path, #211).
#' @keywords internal
.refit_equation <- function(extract, eq, strict = FALSE) {
  na <- function(reason) list(status = NA, reason = reason, vcov_agrees = NA)
  dat <- extract@data
  prefix <- paste0(eq, "_")
  what <- if (eq == "m") "mediator" else "outcome"
  response <- if (eq == "m") extract@mediator else extract@outcome
  family <- if (eq == "m") extract@family_m else extract@family_y
  preds <- if (eq == "m") extract@mediator_predictors else extract@outcome_predictors
  if (!response %in% names(dat)) {
    return(na(paste0("the stored data lack the ", what, " `", response, "`")))
  }
  gaussian <- .is_gaussian(family)
  binomial <- !gaussian && inherits(family, "family") && identical(family$family, "binomial")
  if (!gaussian && !binomial) return(na(paste0("the ", what, " family is not checked")))
  labels <- setdiff(preds, "(Intercept)")
  has_int <- paste0(prefix, "(Intercept)") %in% names(extract@estimates)
  saved <- !is.null(attr(extract, "probmed_design", exact = TRUE))
  if (isTRUE(strict) && !has_int && !saved) {
    # A bare X:M extract must have an intercept (#211). A saved design is
    # compared in full, with or without one (#216).
    return(list(status = FALSE, vcov_agrees = NA,
                reason = paste0("the ", what, " model has no intercept")))
  }
  if (saved) {
    # A formula-interface extract is refitted on its saved design, the one the
    # computing methods use; an unusable saved design does not agree.
    # Only an unusable saved design is a disagreement; the changed-data stop
    # of .design_matrices() reaches the caller unchanged.
    X <- tryCatch(.design_matrices(extract)[[eq]], probmed_saved_design = function(e) e)
    if (inherits(X, "probmed_saved_design")) {
      return(list(status = FALSE, vcov_agrees = NA,
                  reason = "the saved design of this extract does not match its predictors or data"))
    }
  } else {
    coded <- vapply(dat, function(v) is.factor(v) && !is.null(attr(v, "contrasts")), logical(1))
    if (any(coded) && any(vapply(labels, function(l) length(intersect(.label_vars(l, dat), names(dat)[coded])) > 0L, logical(1)))) {
      return(na(paste0("the ", what, " design uses a factor with non-default contrasts")))
    }
    # Same resolver as the computing methods; any ambiguity or unknown term
    # (poly(), splines, a name with two possible sources) is unverifiable.
    cols <- tryCatch(lapply(labels, .design_column, data = dat),
                     error = function(e) e)
    if (inherits(cols, "error")) {
      # Each caller names its own remedy: there is no formula interface for
      # parallel mediators.
      why <- conditionMessage(cols)
      # sub() stops on a label with invalid bytes.
      if (!validEnc(why)) why <- iconv(why, "ASCII", "ASCII", sub = "byte")
      why <- sub("Use the formula interface( \\([^)]*\\))? or r", "R", why)
      why <- sub(" Use the formula interface.", "", why, fixed = TRUE)
      return(na(paste0("the ", what, " design cannot be rebuilt from the stored data (", why, ")")))
    }
    X <- do.call(cbind, c(if (has_int) list(rep(1, nrow(dat))), cols))
    if (is.null(X)) X <- matrix(numeric(0), nrow(dat), 0)
    colnames(X) <- c(if (has_int) "(Intercept)", labels)
  }
  y <- dat[[response]]
  if (binomial && is.factor(y)) y <- as.numeric(y != levels(y)[1L])
  y <- as.numeric(y)
  ok <- stats::complete.cases(X) & !is.na(y)
  X <- X[ok, , drop = FALSE]
  y <- y[ok]
  nm <- paste0(prefix, colnames(X))
  if (!all(nm %in% names(extract@estimates))) {
    return(na(paste0("the ", what, " coefficients do not match the rebuilt design")))
  }
  if (anyNA(extract@estimates[nm])) {
    return(na(paste0("the ", what, " model has unestimated (aliased) coefficients")))
  }
  # Rank is judged as glm() judges it (the formula interface fits with glm()):
  # lm.fit()'s default tolerance, 1e-7, rejects a full-rank design that is only
  # nearly collinear, such as a cubic in calendar year. On such a design one
  # least-squares pass and glm()'s iterations round differently, so a Gaussian
  # equation agrees when either algorithm reproduces it.
  # A converged binary refit that only warns (fitted probabilities of 0 or 1)
  # is still compared; separation is checked elsewhere.
  compare <- function(refit) {
    fit <- tryCatch(suppressWarnings(refit), error = function(e) NULL)
    .refit_compare(extract, eq, fit, X, y, nm, strict = strict)
  }
  if (!gaussian) return(compare(stats::glm.fit(X, y, family = family)))
  res <- compare(stats::lm.fit(X, y, tol = 1e-11))
  if (isTRUE(res$status)) return(res)
  # The identity link, whatever the extract says: another link does not agree.
  again <- compare(stats::glm.fit(X, y, family = stats::gaussian()))
  if (isTRUE(again$status)) again else res
}

#' @rdname refit-check
#' @param fit The unweighted refit from `lm.fit()` or `glm.fit()`, or `NULL`.
#' @param X,y,nm The design, the response and the coefficient names of the refit.
#' @return `.refit_compare()`: the list that `.refit_equation()` returns.
#' @keywords internal
.refit_compare <- function(extract, eq, fit, X, y, nm, strict = FALSE) {
  na <- function(reason) list(status = NA, reason = reason, vcov_agrees = NA)
  what <- if (eq == "m") "mediator" else "outcome"
  gaussian <- .is_gaussian(if (eq == "m") extract@family_m else extract@family_y)
  if (is.null(fit) || anyNA(fit$coefficients) || fit$rank < ncol(X) ||
      (!gaussian && !isTRUE(fit$converged))) {
    return(na(paste0("the ", what, " equation could not be refitted")))
  }
  cf <- fit$coefficients
  want <- unname(extract@estimates[nm])
  mismatch <- list(status = FALSE, vcov_agrees = NA,
                   reason = paste0("the ", what, " model's refitted coefficients differ from the extract"))
  # Tolerances follow the units of the data: a coefficient is compared on the
  # scale of its column, and a Gaussian equation on the spread of its response
  # (floored at 1e-4 of its root mean square), so a fit is judged alike in any
  # units. A binary equation's coefficients are on the link scale.
  cscale <- sqrt(colMeans(X^2))
  cscale[!is.finite(cscale) | cscale == 0] <- 1
  yscale <- if (gaussian) max(stats::sd(y), 1e-4 * sqrt(mean(y^2))) else 1
  if (!is.finite(yscale) || yscale == 0) yscale <- 1
  if (!isTRUE(all(abs(cf - want) * cscale <= 1e-6 * pmax(yscale, abs(cf) * cscale)))) {
    return(mismatch)
  }
  vf <- chol2inv(fit$qr$qr[seq_len(fit$rank), seq_len(fit$rank), drop = FALSE])
  vf <- vf[order(fit$qr$pivot), order(fit$qr$pivot), drop = FALSE]
  if (gaussian) {
    sd_fit <- sqrt(sum(fit$residuals^2) / (length(y) - fit$rank))
    sd_want <- if (eq == "m") extract@sigma_m else extract@sigma_y
    if (length(sd_want) != 1L || !is.finite(sd_want) ||
        abs(sd_fit - sd_want) > 1e-6 * max(sd_want, 1e-6 * yscale)) {
      mismatch$reason <- paste0("the ", what, " model's refitted residual SD differs from the extract")
      return(mismatch)
    }
    vf <- sd_fit^2 * vf
  }
  V <- extract@vcov
  vcov_agrees <- if (!is.null(rownames(V)) && all(nm %in% rownames(V))) {
    # The strict check scales each element by its own SEs: the variance of an
    # intercept far from the data must not hide an edited path variance.
    size <- if (isTRUE(strict)) outer(sqrt(diag(vf)), sqrt(diag(vf))) else max(abs(vf))
    isTRUE(all(abs(vf - V[nm, nm, drop = FALSE]) <= 1e-6 * size))
  } else NA
  if (isTRUE(strict) && !isTRUE(vcov_agrees)) {
    if (is.na(vcov_agrees)) return(na(paste0("the ", what, " covariance block cannot be matched")))
    mismatch$reason <- paste0("the ", what, " model's covariance differs from the model-based one")
    return(mismatch)
  }
  # Outside the strict path a Gaussian covariance is not compared (a robust
  # covariance is allowed); a binary mismatch only warns (spec Q3).
  if (gaussian && !isTRUE(strict)) vcov_agrees <- NA
  list(status = TRUE, reason = NA_character_, vcov_agrees = vcov_agrees,
       names = nm, se = sqrt(diag(vf)))
}

#' Name a logical column that shares its coefficient label with another column
#'
#' A logical column `L` gives the coefficient `LTRUE` (or `LFALSE` without an
#' intercept). When the data also hold a numeric or logical column of that
#' name, the refit uses that column, which may be why it disagrees (#223). An
#' extract with a saved design does not rebuild its columns, so it gets no hint.
#' Only a plain logical column is recognized, not a term such as `C > 0` or `factor(L)`.
#' @rdname refit-check
#' @param reason The reason of the check; only a disagreement of the refitted
#'   coefficients or residual SDs can come from a wrong column.
#' @param formula Also offer the formula interface as a remedy.
#' @return `.refit_name_hint()`: a sentence to append to a stop, or `""`.
#' @keywords internal
.refit_name_hint <- function(extract, reason = "refitted", formula = FALSE) {
  if (!grepl("refitted", reason, fixed = TRUE)) return("")
  dat <- extract@data
  if (!is.data.frame(dat) || !is.null(attr(extract, "probmed_design", exact = TRUE))) return("")
  labels <- c(unlist(extract@mediator_predictors), extract@outcome_predictors)
  labels <- labels[validEnc(labels)]
  labels <- unique(gsub("`", "", unlist(strsplit(labels, ":", fixed = TRUE)), fixed = TRUE))
  source <- sub("(TRUE|FALSE)$", "", labels)
  is_col <- function(nm, test) nm %in% names(dat) && test(dat[[nm]])
  hit <- source != labels & vapply(source, is_col, logical(1), test = is.logical) &
    vapply(labels, is_col, logical(1), test = function(v) is.numeric(v) || is.logical(v))
  if (!any(hit)) return("")
  label <- labels[hit][1L]
  paste0(" The column name `", label, "` may be the cause: the logical column `", source[hit][1L],
         "` has a coefficient of the same name, and the refit used the column `", label,
         "`. Rename one of the two columns and fit the models again",
         if (formula) ", or use the formula interface of pmed()", " (GitHub #223).")
}

#' What medfit recorded about each fitted equation
#'
#' `.equation_record()` reads medfit's property `equations` (medfit 0.27.0 or later). The property is
#' looked up in the object, not in the installed medfit: an extract may have been saved under another
#' version. The attribute `probmed_equations` replaces it when `.xm_as_mediation()` could not store it.
#' What is not recorded is unknown, never "plain". The record is not evaluated or checked against the
#' data, and it does not see later edits, so the refit check stays.
#' @rdname refit-check
#' @return `.equation_record()`: a list with one entry per equation, named `m` (or `m1`, `m2`, ... for
#'   parallel mediators) and `y`. Each entry holds `label` (a phrase that names the equation), `weighted`
#'   and `offset` (`TRUE`, `FALSE`, or `NA` when unknown), `rows` (the number of fitted rows, or `NA`), `design` (`TRUE` when the design is recorded),
#'   and `terms`, `contrasts` and `xlevels`. With `design = TRUE`, `contrasts = NULL` means that the
#'   equation has no factor; with `design = FALSE` all three are `NULL` and unknown. Weights within 1e-8 of 1
#'   count as none, because `n * w / sum(w)` rounds. An offset counts as none only when it is exactly 0
#'   in every row, because it has the units of the response.
#' @keywords internal
.equation_record <- function(extract) {
  eqs <- if (S7::prop_exists(extract, "equations")) extract@equations
  if (is.null(eqs)) eqs <- attr(extract, "probmed_equations", exact = TRUE)
  meds <- if (S7::S7_inherits(extract, medfit::ParallelMediationData)) extract@mediators
  # medfit numbers the mediator equations only when there are two or more.
  keys <- c(if (length(meds) > 1L) paste0("m", seq_along(meds)) else "m", "y")
  labels <- c(if (length(meds)) paste0("the model of mediator `", meds, "`") else "the mediator model",
              "the outcome model")
  present <- function(flag, values, none, tol) {
    if (isTRUE(flag)) return(!.all_near(values, none, tol))
    if (isFALSE(flag)) FALSE else NA
  }
  read <- function(key, label) {
    eq <- if (is.list(eqs)) eqs[[key, exact = TRUE]]
    if (!is.list(eq)) eq <- list()
    design <- inherits(eq[["terms"]], "terms")
    list(
      label = label,
      weighted = present(eq[["weighted"]], eq[["weights"]], 1, 1e-8),
      offset = present(eq[["has_offset"]], eq[["offset"]], 0, 0),
      # medfit's `data_rows` can be missing; the names of the fitted rows are not.
      rows = if (length(eq[["row_names"]])) length(eq[["row_names"]]) else NA_integer_,
      design = design,
      terms = if (design) eq[["terms"]],
      contrasts = if (design) eq[["contrasts"]],
      xlevels = if (design) eq[["xlevels"]]
    )
  }
  stats::setNames(Map(read, keys, labels), keys)
}

#' Are all values within `tol` of `target`? (`FALSE` for missing values or no numbers)
#' @rdname refit-check
#' @param values Numeric vector, or `NULL`.
#' @param target,tol Numbers.
#' @keywords internal
.all_near <- function(values, target, tol) {
  is.numeric(values) && length(values) > 0L && isTRUE(all(abs(values - target) <= tol))
}

#' Weights and offsets in medfit's record
#' @rdname refit-check
#' @return `.recorded_fit()`: a list with `found`, a phrase that names an equation with weights or an
#'   offset, or `NULL`; and `plain`, `TRUE` only when every equation is recorded without them.
#' @keywords internal
.recorded_fit <- function(extract) {
  eqs <- .equation_record(extract)
  for (eq in eqs) {
    if (isTRUE(eq$weighted)) return(list(found = paste(eq$label, "was fitted with weights"), plain = FALSE))
    if (isTRUE(eq$offset)) return(list(found = paste(eq$label, "was fitted with an offset"), plain = FALSE))
  }
  plain <- vapply(eqs, function(eq) isFALSE(eq$weighted) && isFALSE(eq$offset), logical(1))
  list(found = NULL, plain = all(plain))
}

#' Stop when medfit recorded weights or an offset
#' @rdname refit-check
#' @param caller The function named in the message.
#' @keywords internal
.recorded_fit_stop <- function(extract, caller = "pmed()") {
  found <- .recorded_fit(extract)$found
  if (!is.null(found)) {
    stop(caller, " cannot use this extract: ", found, ", as medfit recorded. Only unweighted fits ",
         "without an offset are supported (the trial counts of a two-column binomial response are ",
         "weights too). Fit the models again without them (GitHub #209).", call. = FALSE)
  }
  invisible(NULL)
}

#' Stop on a refit mismatch (before any computation)
#' @rdname refit-check
#' @param check The list from `.refit_agreement()`.
#' @keywords internal
.refit_stop <- function(check, extract) {
  if (isFALSE(check$status)) {
    stop("pmed() cannot use this extract: ", check$reason, ". An unweighted refit ",
         "of the stored data does not reproduce it (weights, an offset, a `subset`, ",
         "models fitted to different rows, non-default contrasts, a function such ",
         "as log() redefined when the model was fitted, or an edited extract?). ",
         "Use the formula ",
         "interface of pmed(), which fits both models itself (GitHub #209).",
         .refit_name_hint(extract, check$reason),
         call. = FALSE)
  }
  invisible(check)
}

#' Warn about an unverifiable extract (after the computation succeeded, so a
#' later guard's error is not preceded by a warning)
#' @rdname refit-check
#' @keywords internal
.refit_warn <- function(check, extract) {
  plain <- .recorded_fit(extract)$plain
  if (is.na(check$status)) {
    if (plain) {
      warning("pmed() could not check this extract against its stored data: ", check$reason,
              ". medfit recorded no offset and no weights other than 1. The formula interface of pmed() ",
              "checks this (GitHub #209).", .response_note(extract), call. = FALSE)
    } else {
      warning("pmed() could not check this extract for weights or an offset: ",
              check$reason, ". The estimate assumes unweighted fits without offsets; ",
              "the formula interface of pmed() checks this (GitHub #209).",
              .response_note(extract), call. = FALSE)
    }
  } else if (isFALSE(check$vcov_agrees)) {
    warning("The covariance matrix of a binary equation differs from its model-based ",
            "covariance (a robust covariance", if (!plain) ", or weights", "?). Coefficients agree, so ",
            "pmed() continues; check the fit if no robust covariance was intended ",
            "(GitHub #209).", call. = FALSE)
  }
  invisible(check)
}

#' Say that a transformed mediator could not be excluded (#247)
#'
#' Without medfit's record of the mediator equation, only the refit tells `M ~ X` from `log(M) ~ X`. When
#' that cannot run either, the note names each such mediator. An SEM names its response and needs no note.
#' @rdname refit-check
#' @return `.response_note()`: a sentence that starts with a space, or `NULL`.
#' @keywords internal
.response_note <- function(extract) {
  if (any(extract@source_package %in% c("lavaan", "medfit"))) return(NULL)
  parallel <- S7::S7_inherits(extract, medfit::ParallelMediationData)
  mediators <- if (parallel) extract@mediators else extract@mediator
  eqs <- .equation_record(extract)
  open <- mediators[vapply(seq_along(mediators), function(j) {
    if (eqs[[j]]$design) return(FALSE)
    refit <- tryCatch(.refit_equation(if (parallel) .parallel_view(extract, j) else extract, "m")$status,
                      error = function(e) NA)
    !isTRUE(refit)
  }, logical(1))]
  if (!length(open)) return(NULL)
  one <- length(open) == 1L
  paste0(" pmed() also could not check that the mediator model", if (one) " was" else "s were",
         " fitted for ", .and_names(open), if (one) " itself" else " themselves", " and not for a transformed mediator such as log(",
         open[1L], "). If it was, P_med is wrong. Extract the models again with medfit 0.27.0 or later, which records this ",
         "(GitHub #247).")
}

#' Say when the nonparametric bootstrap's refit gives another P_med than the SEM extract (#219, #243)
#'
#' The bootstrap refits each equation by unweighted least squares with a free intercept. Weights, a
#' fixed intercept or path, or a residual covariance are not carried over. The refit is reported
#' when its paths alone, at its own residual SDs, or its paths and residual SDs together move P_med by
#' more than 0.01, the limit used for correlated parallel mediators. A difference in the SDs counts only when
#' it stays above the limit with the variances of maximum likelihood, which divides by n.
#' @keywords internal
.sem_refit_note <- function(extract, design, x_ref, x_value) {
  if (!.is_gaussian_sem(extract)) return(NULL)
  part <- function(D, y, col) {
    fit <- stats::lm.fit(D, y)
    if (fit$rank < ncol(D) || nrow(D) <= ncol(D)) return(NULL)
    list(est = fit$coefficients[[col]], v = sum(fit$residuals^2) / (nrow(D) - ncol(D)))
  }
  m <- part(design$m, as.numeric(extract@data[[extract@mediator]]), extract@treatment)
  y <- part(design$y, as.numeric(extract@data[[extract@outcome]]), extract@mediator)
  if (is.null(m) || is.null(y)) return(NULL)
  p <- function(a, b, vm = m$v, vy = y$v) {
    stats::pnorm(a * b * .contrast(x_ref, x_value) / sqrt(2 * (b^2 * vm + vy)))
  }
  far <- function(own) is.finite(own) && abs(own - p(m$est, y$est)) > 0.01
  number <- function(v) if (length(v) == 1L && is.finite(v)) as.numeric(v) else NA_real_
  sds <- c(number(extract@sigma_m), number(extract@sigma_y))
  # An SD that the extract lacks is taken from the refit.
  vars <- ifelse(is.na(sds), c(m$v, y$v), sds^2)
  by_paths <- far(p(extract@a_path, extract@b_path))
  # The SDs are named when the paths alone do not explain the difference. Maximum likelihood divides by n
  # and not by the residual degrees of freedom, which alone is not a reason to warn.
  own <- p(extract@a_path, extract@b_path, vars[1L], vars[2L])
  n <- nrow(design$m)
  ml <- p(m$est, y$est, m$v * (n - ncol(design$m)) / n, y$v * (n - ncol(design$y)) / n)
  by_sds <- !by_paths && far(own) && abs(own - ml) > 0.01
  if (!by_paths && !by_sds) return(NULL)
  g <- function(v) format(v, digits = 4)
  sd_text <- function(v) if (by_sds) paste0(", with residual SDs of ", paste(ifelse(is.na(v), "unknown", vapply(v, g, "")), collapse = " and "))
  paste0("The nonparametric bootstrap refits both equations by unweighted least squares with free intercepts, and its ",
         "draws use those refits. On the full data the refit gives a = ", g(m$est), " and b = ", g(y$est),
         sd_text(sqrt(c(m$v, y$v))), "; the extract has a = ", g(extract@a_path), " and b = ", g(extract@b_path),
         sd_text(sds), ". Check whether the paths are in ",
         "the same units (standardized = TRUE gives other units) and whether the SEM used sampling weights, fixed terms ",
         "or residual covariances (GitHub #219, #243).")
}
