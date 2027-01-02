#' Closed-form joint P_med for parallel mediators (Gaussian).
#'
#' For k parallel mediators with treatment fixed at the treated level for both
#' potential outcomes, `Y_t - Y_c ~ N(delta * sum(a*b), 2*sum(b^2*Vm) + 2*Vy)`,
#' so the joint P_med is `Phi(delta*sum(a*b) / sqrt(2*sum(b^2*Vm) + 2*Vy))`. That is for independent mediator
#' residuals; with their correlation matrix `r`, `sum(b^2*Vm)` becomes `v'rv` with `v = b*sigma_m`.
#' Recovers the single-mediator formula at k = 1.
#'
#' @param a_vec,b_vec Length-k path vectors (X -> Mj, Mj -> Y).
#' @param sigma_m_vec Length-k mediator residual SDs.
#' @param sigma_y Outcome residual SD (scalar).
#' @param delta Treatment contrast `x_value - x_ref`.
#' @param r Correlation matrix of the mediator residuals; `NULL` for independent ones.
#' @param through Variance of the outcome through the mediators' residuals, when it is drawn and not computed.
#' @return Scalar joint P_med in `[0, 1]`.
#' @keywords internal
.pmed_parallel_closed <- function(a_vec, b_vec, sigma_m_vec, sigma_y, delta, r = NULL,
                                  through = .mediator_variance(b_vec, sigma_m_vec, r)) {
  num <- delta * sum(a_vec * b_vec)
  den <- sqrt(2 * through + 2 * sigma_y^2)
  as.numeric(stats::pnorm(num / den))
}

#' Variance of the outcome through the mediators' residuals
#' @inheritParams .pmed_parallel_closed
#' @keywords internal
.mediator_variance <- function(b_vec, sigma_m_vec, r = NULL) {
  if (is.null(r)) return(sum(b_vec^2 * sigma_m_vec^2))
  v <- b_vec * sigma_m_vec
  max(0, sum(v * (r %*% v)))
}

#' Require a Gaussian parallel extract (finite residual SDs present).
#'
#' `ParallelMediationData` carries no `family_*` slots, so the Gaussian
#' indicator is "all `sigma_mediators` and `sigma_y` present and finite". A
#' non-Gaussian GLM fit leaves these NA/empty. Caveat: a lavaan-sourced extract
#' computes a residual SD for any variable under normal theory, so a binary /
#' ordinal mediator fit that way could slip past this heuristic -- callers must
#' ensure mediators and outcome are genuinely continuous-Gaussian. The durable
#' fix is family slots on the medfit ParallelMediationData container.
#'
#' @keywords internal
.pmed_parallel_require_gaussian <- function(extract) {
  sm <- extract@sigma_mediators
  sy <- extract@sigma_y
  ok <- !is.null(sm) && length(sm) > 0 && all(is.finite(sm)) &&
    !is.null(sy) && length(sy) > 0 && all(is.finite(sy))
  if (!ok) {
    stop("Parallel P_med currently supports a Gaussian outcome and mediators ",
      "only. This `ParallelMediationData` lacks finite residual SDs ",
      "(`sigma_mediators` / `sigma_y`), which indicates a non-Gaussian fit. ",
      "Non-Gaussian parallel mediation is blocked pending family slots in ",
      "medfit's ParallelMediationData.",
      call. = FALSE
    )
  }
  invisible(NULL)
}

#' Dispatch parallel (joint) P_med by inference method.
#'
#' @keywords internal
.pmed_compute_parallel <- function(extract, x_ref, x_value, method,
                                   n_boot, ci_level, seed, ...) {
  # One Gaussian-only check for every method, ahead of the reproducibility check (which reads
  # the residual SDs): a non-Gaussian fit must get the Gaussian-only message, not a refit error.
  .pmed_parallel_require_gaussian(extract)
  .recorded_fit_stop(extract)
  # Models that would be computed wrongly (#247).
  .extract_stops(extract)
  # A hand-built X*M covariate, before the checks that can stop or warn for another reason (#219).
  .product_column_stop(extract)
  .with_preserved_rng(.parallel_terms_stop(extract))
  .latent_covariance_stop(extract)
  .sem_standardized_stop(extract, method)
  .standardized_units_message(extract)
  # Checks that rebuild a design do not move the random-number stream (#223).
  # Once, for the estimate, the draws and the warnings (tasks/SPEC-correlated-mediators-2026-12-30.md).
  .partial_covariances_stop(extract)
  from_data <- .with_preserved_rng(.parallel_covariance(extract))
  # A stated 0 replaces the covariance of the data, which then serves the warning only. Other statements: `.model_covariance()`.
  stated <- .stated_zero_covariance(extract)
  covariance <- if (stated) .stated_covariance(extract) else .model_covariance(extract, from_data)
  .with_preserved_rng(.inaccurate_fit_stop(extract, x_ref, x_value, covariance$r))
  if (method %in% c("nonparametric_bootstrap", "mbco")) {
    .with_preserved_rng(.pmed_parallel_require_reproducible(extract, method))
  }
  if (method == "nonparametric_bootstrap" && identical(covariance$source, "model") && !is.null(extract@data)) {
    stop("method = \"nonparametric_bootstrap\" refits each model by least squares, which does not keep the residual covariances that ",
         "this model holds or ties. Use method = \"parametric_bootstrap\".", call. = FALSE)
  }
  # Every method: the plug-in and the parametric bootstrap read stored coefficients, so a
  # weighted fit would otherwise pass unseen (#218).
  refit <- .parallel_refit_stop(.with_preserved_rng(.parallel_refit_agreement(extract)), extract)
  res <- switch(method,
    plugin = .pmed_parallel_plugin(
      extract, x_ref, x_value, ..., covariance = covariance
    ),
    parametric_bootstrap = .pmed_parallel_parametric_boot(
      extract, x_ref, x_value, n_boot, ci_level, seed, ..., covariance = covariance
    ),
    nonparametric_bootstrap = .pmed_parallel_nonparametric_boot(
      extract, x_ref, x_value, n_boot, ci_level, seed, ..., covariance = covariance
    ),
    # Deterministic, but it rebuilds the designs.
    mbco = .with_preserved_rng(.pmed_parallel_mbco(
      extract, x_ref, x_value, ci_level = ci_level, ...
    ))
  )
  res <- .with_preserved_rng(.pmed_parallel_residual_check(res, extract, x_ref, x_value, from_data, covariance))
  .parallel_refit_warn(refit, extract)
  res@diagnostics <- c(res@diagnostics, list(
    refit_verified = refit$status, refit_reason = refit$reason,
    refit_recorded = .recorded_fit(extract)$plain, evaluator = "exact"
  ))
  .attach_nie(res, extract, x_ref, x_value)
}

#' Stop for model terms that the joint closed form cannot represent
#'
#' The closed form moves each mediator by its `a` path and the outcome by its `b` paths only.
#' Another function of the treatment in a mediator model, a function of a mediator in the
#' outcome model, or one mediator in another's model carries part of the effect outside those
#' paths, so P_med would be wrong. A function of the treatment in the outcome model cancels.
#' @keywords internal
.parallel_terms_stop <- function(extract) {
  tx <- extract@treatment
  meds <- extract@mediators
  data <- extract@data
  # The treatment is a coefficient label, such as `armB`, `factor(arm)1` or `log(dose)`: a term that
  # uses the variable behind it counts too, except the main effects of the treatment's other levels.
  tx_vars <- c(tx, .coef_label_vars(tx, data))
  tx_factor <- .label_factor(tx, data)
  # Without data, the linear contrast `o.L` of an ordered treatment is known by its name only.
  if (is.null(data) && endsWith(tx, ".L")) {
    tx_vars <- c(tx_vars, paste0(sub("[.]L$", "", tx), c("", ".Q")))
  }
  # Labels that use `vars` other than as a main effect.
  transformed <- function(labels, vars) {
    # A hand-built extract may hold no labels; the refit check reports that.
    if (!is.character(labels)) return(character(0))
    labels <- setdiff(labels, c("(Intercept)", tx, meds))
    # Without data, a treatment label such as `hyhi-dose` cannot be parsed: match its text.
    joined <- rep(FALSE, length(labels))
    if (is.null(data) && tx %in% vars) {
      joined <- startsWith(labels, paste0(tx, ":")) | endsWith(labels, paste0(":", tx))
    }
    labels[joined | vapply(labels, function(lab) {
      any(.coef_label_vars(lab, data) %in% vars) && !any(.label_factor(lab, data) %in% tx_factor)
    }, logical(1))]
  }
  # A term that lm() left out as aliased (an NA coefficient) carries no effect.
  fitted_terms <- function(labels, prefix) {
    if (!is.character(labels)) return(labels)
    est <- extract@estimates
    aliased <- names(est)[is.na(est)]
    labels[!paste0(prefix, labels) %in% aliased]
  }
  quoted <- function(x) paste0("`", x, "`")
  bad <- character(0)
  for (j in seq_along(extract@mediator_predictors)) {
    labels <- fitted_terms(extract@mediator_predictors[[j]], paste0("m", j, "_"))
    hit <- c(intersect(labels, meds), transformed(labels, c(tx_vars, meds)))
    if (length(hit)) bad <- c(bad, paste(quoted(hit), "in the model of", quoted(meds[j])))
  }
  hit <- transformed(fitted_terms(extract@outcome_predictors, "y_"), meds)
  if (length(hit)) bad <- c(bad, paste(quoted(hit), "in the outcome model"))
  if (length(bad)) {
    stop("pmed() does not support these terms in a parallel model: ", paste(bad, collapse = ", "),
         ". They carry part of the effect outside the a and b paths, so P_med would be wrong. Use ",
         "the treatment and the mediators untransformed, and no mediator as a predictor of another; ",
         "covariates may be transformed.",
         if (endsWith(tx, ".L") && !tx %in% names(data)) {
           " For an ordered treatment `o`, refit with `factor(o, ordered = FALSE)`."
         },
         if (is.null(data)) {
           paste0(" This extract stores no data, so a factor level can look like a term: pass `data` ",
                  "to extract_mediation().")
         }, call. = FALSE)
  }
  invisible(TRUE)
}

#' Variables used by the model term behind a coefficient label
#'
#' The label is read by `.label_parts()`, so a name inside a factor level does not count. A component
#' that cannot be read from the data is judged by its text.
#' @keywords internal
.coef_label_vars <- function(label, data = NULL) {
  unique(unlist(lapply(.label_parts(label, data, asNamespace("stats")), `[[`, "vars")))
}

#' @rdname dot-coef_label_vars
#' @keywords internal
.label_factor <- function(label, data) {
  # The factor whose level the whole label names: a column, or a call such as `factor(arm)`.
  parts <- .label_parts(label, data, asNamespace("stats"))
  if (length(parts) != 1L) return(NULL)
  if (!is.null(parts[[1L]]$factor)) return(parts[[1L]]$factor)
  # Indicators of two values of one variable, `I(arm == "a")` and `I(arm == "b")`, are never both 1.
  expr <- .parse_label(sub("TRUE$", "", label))
  repeat {
    head <- if (is.call(expr)) as.character(expr[[1L]])[1L] else ""
    if (length(expr) == 2L && head %in% c("I", "(", "as.numeric", "as.integer") ||
        head == "ifelse" && identical(as.list(expr)[3:4], list(1, 0))) {
      expr <- expr[[2L]]
    } else if (head == "*" && identical(expr[[2L]], 1)) {
      expr <- expr[[3L]]
    } else {
      break
    }
  }
  if (head %in% c("==", "%in%") && is.symbol(expr[[2L]]) && !is.language(expr[[3L]])) {
    return(paste(expr[[2L]], "=="))
  }
  # A call that was not evaluated is known by its name.
  lead <- .leading_call(label)
  if (is.null(lead) || is.data.frame(data) && .is_plain_call(lead)) return(NULL)
  suffix <- .byte_text(label, nchar(lead, "bytes") + 1L)
  head <- .parse_label(lead)[[1L]]
  if (is.call(head)) head <- head[[length(head)]]
  is_factor <- grepl("^(factor|as.factor|ordered|cut|relevel|reorder|droplevels|as.character|interaction|C|fct_.*)$",
                     as.character(head)[1L])
  if (is_factor && nzchar(suffix) && !grepl("^([.][LQC]|\\^[0-9]+)$", suffix)) lead
}

#' @rdname label-parts
#' @keywords internal
.leading_call <- function(text) {
  # The first complete call.
  for (end in which(charToRaw(text) == charToRaw(")"))) {
    lead <- .byte_text(text, 1L, end)
    if (is.call(.parse_label(lead))) return(lead)
  }
  NULL
}

#' @rdname label-parts
#' @keywords internal
.parse_label <- function(text) tryCatch(str2lang(text), error = function(e) NULL)

#' @rdname label-parts
#' @param text,from,to A string and byte positions in it: a level may hold bytes that are not valid text.
#' @keywords internal
.byte_text <- function(text, from, to = nchar(text, "bytes")) {
  if (from > to) return("")
  out <- rawToChar(charToRaw(text)[from:to])
  Encoding(out) <- Encoding(text)
  out
}

#' @rdname label-parts
#' @keywords internal
.first_component <- function(label) {
  # The text before the first `:` outside brackets, `backticks` and quoted arguments. Brackets of
  # either kind count, because the interval `(0.8,2.6]` closes with the other one.
  bytes <- charToRaw(label)
  bytes[bytes >= as.raw(128)] <- charToRaw("x")
  ch <- rawToChar(bytes, multiple = TRUE)
  depth <- 0L
  quote <- ""
  # The `::` of `stats::poly(X, 2)` is not a join.
  i <- max(0L, attr(regexpr("^[[:alnum:].]+:::?[[:alnum:]._]+[(]", paste(ch, collapse = "")), "match.length") - 1L)
  while (i < length(ch)) {
    i <- i + 1L
    if (nzchar(quote)) {
      if (ch[i] == "\\") i <- i + 1L else if (ch[i] == quote) quote <- ""
    } else if ((ch[i] == "`" || ch[i] == "\"" && depth > 0L) && ch[i] %in% ch[-seq_len(i)]) {
      quote <- ch[i]
    } else if (ch[i] %in% c("(", "[")) {
      depth <- depth + 1L
    } else if (ch[i] %in% c(")", "]")) {
      depth <- depth - 1L
    } else if (ch[i] == ":" && depth <= 0L) {
      return(.byte_text(label, 1L, i - 1L))
    }
  }
  label
}

#' @rdname dot-coef_label_vars
#' @keywords internal
.label_component_vars <- function(part) {
  # The pattern functions below stop on invalid bytes.
  if (!validEnc(part)) part <- iconv(part, "ASCII", "ASCII", sub = ".")
  # `X > 0TRUE`, `C > XTRUE`; but a column named `XTRUE` keeps its name.
  bare <- sub("(TRUE|FALSE)$", "", part)
  if (is.call(.parse_label(bare))) part <- bare
  # Text right after a call is a level or a column suffix (`factor(G)>X`, `poly(X, 2)1`), unless it
  # can continue the expression: R writes `log(C) > X` with spaces.
  lead <- .leading_call(part)
  if (!is.null(lead) && !grepl("^[[:space:](^$@/[]", substring(part, nchar(lead) + 1L))) part <- lead
  # The longest leading text that parses: `cut(X, 3)(0.8,2.6]`.
  closing <- gregexpr(")", part, fixed = TRUE)[[1L]]
  for (end in c(nchar(part), rev(closing[closing > 0L]))) {
    text <- substr(part, 1L, end)
    expr <- .parse_label(text)
    if (is.null(expr)) next
    # Arithmetic outside a call is formula syntax, so `Gpre-X` is a level of `G` and `factor(X)-1`
    # a level of `factor(X)`: only the leading operand is a model expression.
    level <- FALSE
    while (is.call(expr) && as.character(expr[[1L]])[1L] %in% c("+", "-", "*", "/", "^")) {
      expr <- expr[[2L]]
      level <- TRUE
    }
    # `factor(G)(M)` is level `(M)`.
    if (is.call(expr) && is.call(expr[[1L]]) &&
        as.character(expr[[1L]][[1L]])[1L] %in%
          c("factor", "as.factor", "ordered", "droplevels", "relevel", "reorder", "interaction", "cut")) {
      expr <- expr[[1L]]
    }
    if (is.symbol(expr)) return(if (level) character(0) else as.character(expr))
    # `Ga (M)` is level `a (M)` of `G`: a deparsed call has no space before its parenthesis.
    if (is.call(expr) && is.symbol(expr[[1L]]) && grepl("^[[:alnum:]._]+ +\\(", text)) next
    return(all.vars(expr))
  }
  character(0)
}

#' Refit agreement check for parallel extracts (#218)
#'
#' A parallel extract is k single-mediator extracts that share one outcome equation, so each
#' mediator's view goes through `.refit_agreement()` (#209). A mismatch in any view outranks an
#' unverifiable one. The parametric bootstrap draws from the aliases `a{j}` and `b{j}`, so these
#' and their covariance block must equal the structural coefficients they copy.
#'
#' @param extract A `medfit::ParallelMediationData`.
#' @return A list with `status` (`TRUE` agrees, `FALSE` does not, `NA` cannot be checked) and
#'   `reason`.
#' @name parallel-refit-check
#' @keywords internal
.parallel_refit_agreement <- function(extract) {
  pkg <- extract@source_package
  if (!is.character(pkg) || length(pkg) != 1L || !startsWith(pkg, "stats") %in% TRUE) {
    return(list(status = NA, reason = paste0("extracts from \"", paste(pkg, collapse = ""),
                                             "\" are not checked")))
  }
  if (!is.data.frame(extract@data) || nrow(extract@data) == 0L) {
    return(list(status = NA, reason = "the extract stores no data"))
  }
  k <- length(extract@mediators)
  alias <- .pmed_parallel_coef_names(extract)
  alias <- c(alias$a, alias$b)
  source <- c(paste0("m", seq_len(k), "_", extract@treatment), paste0("y_", extract@mediators))
  est <- extract@estimates
  V <- extract@vcov
  unnamed <- list(status = NA, reason = paste0("the extract does not store named coefficients and ",
                                               "covariances for every equation"))
  if (is.null(names(est))) return(unnamed)
  # Every equation has at least one predictor, so an empty list means it was left out.
  preds <- c(extract@mediator_predictors, list(extract@outcome_predictors))
  if (any(lengths(preds) == 0L) || !all(vapply(preds, is.character, logical(1)))) {
    return(list(status = NA, reason = "the extract does not store the predictors of every equation"))
  }
  cov_missing <- FALSE
  # A missing alias has its own stop in the parametric bootstrap.
  if (all(c(alias, source) %in% names(est))) {
    bad <- alias[!(unname(est[alias]) == unname(est[source])) %in% TRUE]
    if (length(bad)) {
      if (is.na(est[[bad[1L]]])) {
        return(list(status = FALSE, reason = paste0("the `", bad[1L],
          "` estimate is missing (collinear predictors?)")))
      }
      return(list(status = FALSE, reason = paste0("the `", bad[1L],
        "` estimate differs from the coefficient it copies")))
    }
  }
  if (all(c(alias, source) %in% rownames(V)) && all(c(alias, source) %in% colnames(V))) {
    v_alias <- unname(V[alias, alias, drop = FALSE])
    v_source <- unname(V[source, source, drop = FALSE])
    # Scale each element by its own SDs: one large-scale mediator must not hide the others.
    sds <- sqrt(abs(diag(v_source)))
    # An element missing from both copies cannot be compared; from one copy only, it is an edit.
    gap <- !is.finite(v_source)
    same <- abs(v_alias - v_source) <= 1e-8 * outer(sds, sds)
    cov_missing <- any(gap)
    if (!identical(gap, !is.finite(v_alias)) || !all(same, na.rm = TRUE)) {
      return(list(status = FALSE, reason = paste0("the covariance of the `a` and `b` estimates ",
        "differs from that of the coefficients they copy")))
    }
  }
  prefixes <- c(paste0("m", seq_len(k), "_"), "y_")
  has_equation <- vapply(prefixes, function(p) any(startsWith(names(est), p)), logical(1))
  if (!all(has_equation) || !all(names(est) %in% rownames(V)) || !all(names(est) %in% colnames(V))) {
    return(unnamed)
  }
  checks <- lapply(seq_len(k), function(j) {
    chk <- .refit_agreement(.parallel_view(extract, j))
    if (!isTRUE(chk$status) && startsWith(chk$reason, "the mediator ")) {
      chk$reason <- paste0(chk$reason, " (mediator `", extract@mediators[j], "`)")
    }
    chk
  })
  for (chk in checks) if (isFALSE(chk$status)) return(chk[c("status", "reason")])
  for (chk in checks) if (is.na(chk$status)) return(chk[c("status", "reason")])
  if (cov_missing) {
    return(list(status = NA, reason = "covariances of the `a` and `b` estimates are missing"))
  }
  list(status = TRUE, reason = NA_character_)
}

#' @rdname parallel-refit-check
#' @param j Index of the mediator.
#' @keywords internal
.parallel_view <- function(extract, j) {
  prefix <- paste0("m", j, "_")
  all_nm <- names(extract@estimates)
  nm_m <- all_nm[startsWith(all_nm, prefix)]
  keep <- c(nm_m, all_nm[startsWith(all_nm, "y_")])
  nm <- c(paste0("m_", vapply(nm_m, .byte_text, "", nchar(prefix) + 1L)), keep[-seq_along(nm_m)])
  medfit::MediationData(
    a_path = extract@a_paths[j], b_path = extract@b_paths[j], c_prime = extract@c_prime,
    estimates = stats::setNames(extract@estimates[keep], nm),
    vcov = `dimnames<-`(extract@vcov[keep, keep, drop = FALSE], list(nm, nm)),
    sigma_m = extract@sigma_mediators[j], sigma_y = extract@sigma_y,
    family_m = stats::gaussian(), family_y = stats::gaussian(),
    treatment = extract@treatment, mediator = extract@mediators[j], outcome = extract@outcome,
    mediator_predictors = extract@mediator_predictors[[j]],
    outcome_predictors = extract@outcome_predictors,
    # The check reads neither `n_obs` nor `converged`, which a hand-built extract may lack.
    data = extract@data, n_obs = nrow(extract@data), converged = TRUE,
    source_package = extract@source_package
  )
}

#' @rdname parallel-refit-check
#' @param check The list from `.parallel_refit_agreement()`.
#' @keywords internal
.parallel_refit_stop <- function(check, extract) {
  if (isFALSE(check$status)) {
    stop("pmed() cannot use this parallel extract: ", check$reason, ". An unweighted refit of the ",
         "stored data does not reproduce it (weights, an offset, a `subset`, models fitted to ",
         "different rows, non-default contrasts, a transformed response such as log(Y), a function ",
         "such as log() redefined when the model was fitted, or an edited extract?). Weighted P_med ",
         "is not supported; refit every model with lm() without weights on the same complete rows, ",
         "with a transformed response stored as its own column of `data` (GitHub #218).",
         .refit_name_hint(extract, check$reason), call. = FALSE)
  }
  invisible(check)
}

#' @rdname parallel-refit-check
#' @keywords internal
.parallel_refit_warn <- function(check, extract) {
  if (is.na(check$status) && .recorded_fit(extract)$plain) {
    warning("pmed() could not check this parallel extract against its stored data: ",
            check$reason, ". medfit recorded no offset and no weights other than 1 (GitHub #218).",
            .response_note(extract), call. = FALSE)
  } else if (is.na(check$status)) {
    warning("pmed() could not check this parallel extract for weights or an offset: ",
            check$reason, ". The estimate assumes unweighted fits without offsets (GitHub #218).",
            .response_note(extract), call. = FALSE)
  }
  invisible(check)
}

#' Refit the parallel models from `extract@data` as the bootstrap and MBCO do.
#'
#' @return A list with `m` (mediator fits) and `y` (outcome fit), or an error string.
#' @keywords internal
.pmed_parallel_refit <- function(extract) {
  data <- extract@data
  meds <- extract@mediators
  k <- length(meds)
  tryCatch({
    m <- lapply(seq_len(k), function(j) {
      preds <- setdiff(extract@mediator_predictors[[j]], "(Intercept)")
      stats::lm(.label_formula(preds, meds[j], data), data)
    })
    preds_y <- setdiff(extract@outcome_predictors, "(Intercept)")
    list(m = m, y = stats::lm(.label_formula(preds_y, extract@outcome, data), data))
  }, error = function(e) conditionMessage(e))
}

#' Require that refitting from `extract@data` reproduces the supplied fit.
#'
#' The nonparametric bootstrap and MBCO rebuild unweighted least-squares models with
#' intercepts from the data. A fit that used weights, no intercept, another estimator, or
#' predictors that cannot be rebuilt from the data would otherwise get intervals for a
#' different model. MBCO always puts the treatment in the outcome model, so it also needs
#' the treatment among the supplied outcome predictors.
#'
#' @keywords internal
.pmed_parallel_require_reproducible <- function(extract, method) {
  if (is.null(extract@data)) return(invisible(NULL))  # the caller reports missing data
  tx <- extract@treatment
  what <- if (method == "mbco") "MBCO" else "the nonparametric bootstrap"
  if (method == "mbco" && !tx %in% extract@outcome_predictors) {
    stop("MBCO fits the treatment in the outcome model, but the supplied outcome model has no ",
         "treatment term (`", tx, "`), so it would refit a different model. Use another method.",
         call. = FALSE)
  }
  # Both refit with an intercept. With centered variables the check below cannot see a fit without one, but the
  # resamples and the limits would differ. SEM fits often have none on record.
  known <- names(extract@estimates)
  equations <- c(paste0("m", seq_along(extract@mediators), "_"), "y_")
  has <- function(name) any(startsWith(known, name))
  if (startsWith(as.character(extract@source_package)[1L], "stats") %in% TRUE && !is.null(known) &&
        any(vapply(equations, has, NA) & !paste0(equations, "(Intercept)") %in% known)) {
    stop("Method \"", method, "\" refits the models with an intercept, but a model was fitted without an intercept. Fit every ",
         "model with one.",
         # Only when they accept this fit (#218).
         if (!isFALSE(.parallel_refit_agreement(extract)$status)) {
           " Use method = \"plugin\" or \"parametric_bootstrap\" for this fit."
         }, call. = FALSE)
  }
  fits <- .pmed_parallel_refit(extract)
  if (is.character(fits)) {
    stop("Cannot rebuild the parallel models from `extract@data` for ", what, " (", fits,
         "). The fit's predictors must be columns of the data.", call. = FALSE)
  }
  meds <- extract@mediators
  a_re <- vapply(fits$m, function(fm) unname(stats::coef(fm)[tx]), numeric(1))
  b_re <- vapply(meds, function(m) unname(stats::coef(fits$y)[m]), numeric(1))
  given <- c(extract@a_paths, extract@b_paths)
  refit <- c(a_re, b_re)
  # Per-path relative tolerance with a floor at 1e-3 of the path's natural scale (outcome
  # units per mediator unit for b, mediator units per treatment unit for a), so the check
  # does not depend on the measurement units of any variable.
  data <- extract@data
  sd_col <- function(v) stats::sd(data[[v]], na.rm = TRUE)
  scale <- c(vapply(meds, function(m) sd_col(m) / sd_col(tx), numeric(1)),
             vapply(meds, function(m) sd_col(extract@outcome) / sd_col(m), numeric(1)))
  tol <- 1e-4 * pmax(abs(given), abs(refit), 1e-3 * scale, na.rm = TRUE)
  # The residual SDs must match too: slopes alone do not fix the model, because a changed
  # outcome scale (or weights constant within treatment groups) leaves OLS slopes untouched
  # while changing the residual variance the estimand uses. Accept any variance in
  # [RSS / n, RSS / (n - p)] widened by a relative 1e-3, as the single-mediator MBCO refit does:
  # that covers the lm (n - p), lavaan ML (n) and lavaan Wishart and EQS (n - 1) conventions. A
  # lavaan GLS parallel fit (overidentified: the residual covariance is fixed at 0) can fall
  # outside it and stop.
  sigma_ok <- function(given_sd, fit) {
    .resid_sd_in_band(given_sd, stats::deviance(fit), stats::nobs(fit), length(stats::coef(fit)))
  }
  sigma_match <- all(vapply(seq_along(meds), function(j) sigma_ok(extract@sigma_mediators[j], fits$m[[j]]), logical(1))) &&
    sigma_ok(extract@sigma_y, fits$y)
  slopes_ok <- !anyNA(refit) && all(abs(refit - given) <= tol)
  if (!slopes_ok || !sigma_match) {
    # The slopes match but a residual SD does not: name the known cause of that pattern.
    hint <- if (slopes_ok) {
      paste0(" The a and b paths match but a residual SD lies outside the accepted band; this is the ",
             "pattern of a lavaan `estimator = \"GLS\"` parallel fit (its mediator residual variances ",
             "absorb the sample residual correlation) or of weights that are constant within treatment groups.")
    } else {
      ""
    }
    stop("Refitting unweighted least-squares models from `extract@data` does not reproduce the ",
         "supplied a and b paths and residual SDs, so ", what, " would give intervals for a different model ",
         "(for example the fit used weights, no intercept, another estimator or a function such as ",
         "log() redefined when the model was fitted).", hint, .refit_name_hint(extract),
         # Name the other methods only when they accept this fit (#218).
         if (!isFALSE(.parallel_refit_agreement(extract)$status)) {
           " Use method = \"plugin\" or \"parametric_bootstrap\" for this fit."
         }, call. = FALSE)
  }
  invisible(NULL)
}

#' Record how the mediator residuals were treated, and warn where that matters
#'
#' The user's model decides; the notes say what was assumed and what the data show (tasks/SPEC-0.14.0-2027-01-01.md).
#'
#' * `"mbco"` assumes uncorrelated residuals. It warns when P_med with the correlation differs by more than 0.01, and when its
#'   interval is probably too narrow.
#' * A covariance stated as 0 is used. One warning, for either reason: P_med with the observed correlation differs by more than 0.01 and the
#'   correlation is beyond chance (`.zero_test()`); or the interval uses the 0 and is probably too narrow. The second happens also where
#'   P_med does not move, as without an effect of the treatment. A 0 that the data cannot confirm gives its own short warning.
#' * Without any covariance (`ok` is `FALSE`) every method takes the residuals as uncorrelated and warns (GitHub #247).
#' * The default method warns when it keeps the robust standard errors of an SEM, or a matrix that assumes an unstated 0.
#' @param from_data From `.parallel_covariance()`.
#' @param used The covariance that the method used: `from_data`, or from `.stated_covariance()` or `.model_covariance()`.
#' @keywords internal
.pmed_parallel_residual_check <- function(res, extract, x_ref, x_value, from_data = .parallel_covariance(extract),
                                          used = from_data) {
  if (is.null(from_data)) return(res)
  boot <- res@method == "parametric_bootstrap"
  mbco <- res@method == "mbco"
  stated <- isTRUE(used$stated)
  pairs <- .covariance_record(extract)
  open <- if (!is.null(pairs)) pairs[!pairs$said, ]
  has_open <- !is.null(open) && nrow(open) > 0L
  draws <- if (boot) list(draw_matrix = if (is.null(used$draw_matrix)) "extract" else used$draw_matrix)
  record <- function(...) {
    res@diagnostics <- c(res@diagnostics, list(parallel = c(list(...), draws, if (has_open) list(unstated_pairs = .pair_lines(open)))))
    res
  }
  delta <- .contrast(x_ref, x_value)
  closed <- function(r) .pmed_parallel_closed(extract@a_paths, extract@b_paths, extract@sigma_mediators, extract@sigma_y, delta, r)
  largest <- function(r) max(abs(r[upper.tri(r)]))
  interval <- delta != 0 && any(is.finite(c(res@ci_lower, res@ie_ci_lower)))
  wider <- function(se) sprintf(paste0(
    "The interval is probably too narrow: with the correlation the standard error of the indirect effect would be %.0f%% larger."
  ), 100 * (se[["ratio"]] - 1))
  signal <- function(class, text) {
    warning(structure(class = c(class, "warning", "condition"), list(message = paste(text, collapse = " "), call = NULL)))
  }

  if (!stated && !used$ok) {
    # medfit after 0.31.0 stores a covariance of the a paths, and an SEM can have one.
    nm <- paste0("a", seq_along(extract@mediators))
    in_draws <- boot && any(extract@vcov[nm, nm][upper.tri(diag(length(nm)))] != 0, na.rm = TRUE)
    warning("pmed() could not check whether the mediator residuals are correlated (", used$reason,
            "). ", if (in_draws) {
              paste0("P_med assumes that they are independent; the draws of the a paths use the covariance matrix of the ",
                     "extract, where these are correlated. If the residuals are correlated")
            } else {
              "It assumes that they are independent; if they are not"
            }, ", P_med and its interval can be wrong. Include the ",
            "data in the extract, enter transformed covariates as columns of the data, or fit the equations with lm() (GitHub #247).", call. = FALSE)
    return(record(residual_correlation_checked = FALSE, reason = used$reason, residual_covariance = "independent"))
  }

  if (mbco && !stated) {
    r <- used$r
    values <- list(residual_correlation_checked = TRUE, max_abs_residual_correlation = largest(r),
                   estimate_with_residual_correlation = closed(r), estimate_independent_residuals = closed(NULL))
    se <- if (isTRUE(from_data$ok)) .parallel_se_ratio(extract, from_data) else c(ratio = NA_real_, z = NA_real_)
    # Only where there is an interval, and without a contrast there is nothing to widen. NA: it could not be computed.
    narrow <- interval && se[["ratio"]] > 1.05 && se[["z"]] > 2.33
    res <- do.call(record, c(values, list(
      residual_covariance = "independent", se_ratio = se[["ratio"]], interval_too_narrow = narrow
    )))
    p <- c(values$estimate_with_residual_correlation, values$estimate_independent_residuals)
    moved <- is.finite(p[1L]) && abs(p[1L] - p[2L]) > 0.01
    if (moved || isTRUE(narrow)) {
      signal("probmed_parallel_correlated_residuals", c(
        sprintf("Mediator residuals are correlated (largest |r| = %.2f), and \"mbco\" assumes that they are independent.", largest(r)),
        if (moved) sprintf("With the observed correlation the plugin P_med would be %.3f instead of %.3f.", p[1L], p[2L]),
        if (isTRUE(narrow)) wider(se),
        "Use method = \"parametric_bootstrap\" or \"nonparametric_bootstrap\". See `@diagnostics$parallel`."
      ))
    }
    return(res)
  }

  # Which pairs are stated as 0, by position.
  k <- length(extract@mediators)
  held <- if (!is.null(pairs)) pairs[pairs$held & pairs$status %in% "zero", ]
  zeros <- if (stated) {
    which(upper.tri(diag(k)), arr.ind = TRUE)
  } else if (identical(used$source, "model") && NROW(held)) {
    cbind(held$i, held$j)
  }
  source <- if (stated) "stated_zero" else if (is.null(used$source)) "data" else if (used$source == "fitted") "model" else used$source

  if (is.null(zeros)) {
    values <- list(residual_correlation_checked = TRUE, max_abs_residual_correlation = largest(used$r),
                   estimate_with_residual_correlation = closed(used$r), estimate_independent_residuals = closed(NULL),
                   residual_covariance = source)
    lines <- if (has_open) {
      sprintf("The model does not state %s. To state a pair, write its line to estimate the covariance, or %s to hold it at 0.",
              paste0("`", .pair_lines(open), "`", collapse = ", "), paste0("`", .pair_lines(open, "0*"), "`", collapse = ", "))
    }
    if (identical(used$source, "fitted")) {
      signal("probmed_unstated_covariance", c(
        "The correlation of the mediators' residuals is not available from the data, so P_med uses the values of the fitted model,",
        "where a pair that the model does not state has a covariance of 0.", lines
      ))
    } else if (boot && isTRUE(used$recorded) && source == "data" && isTRUE(.ordinary_errors(extract))) {
      # Maximum likelihood builds the 0 into its standard errors. Other estimators can have the correlation in the matrix.
      nm <- paste0("a", seq_len(k))
      R <- suppressWarnings(stats::cov2cor(extract@vcov[nm, nm]))
      if (isTRUE(all(abs(R[cbind(open$i, open$j)]) < 0.01))) {
        signal("probmed_unstated_covariance", c(
          "P_med uses the correlation of the mediators' residuals in the data, but the standard errors of the fit, which the interval uses, assume a covariance of 0 for a pair that the model does not state.", lines
        ))
      }
    } else if (boot && !isTRUE(used$recorded) && identical(used$draw_matrix, "extract")) {
      .robust_se_warning(stated = !is.null(pairs) && !has_open)
    }
    return(do.call(record, values))
  }

  # The matrix of an SEM that least squares reproduces, but not its standard errors.
  if (boot && isTRUE(used$sem) && !anyNA(used$df) && identical(used$draw_matrix, "extract")) .robust_se_warning(stated = TRUE)
  names_of <- paste(extract@mediators[zeros[, 1L]], "~~", extract@mediators[zeros[, 2L]])
  observed <- .observed_correlation(extract, from_data)
  if (is.null(observed$r)) {
    signal("probmed_unchecked_zero_covariance", paste0(
      "The residual covariance of 0 was used as stated. The data could not confirm it: ", observed$reason, "."
    ))
    return(record(residual_correlation_checked = FALSE, reason = observed$reason, residual_covariance = source, zero_pairs = names_of,
                  max_abs_residual_correlation = if (!stated) largest(used$r)))
  }
  r <- observed$r[zeros]
  p_used <- closed(used$r)
  shown <- if (stated) diag(k) else used$r
  shown[zeros] <- shown[zeros[, 2:1, drop = FALSE]] <- r
  p_shown <- closed(.nearest_correlation(shown))
  p_value <- .zero_test(observed, zeros)
  ordinary <- !isFALSE(.ordinary_errors(extract))
  # Separate fits have a 0 between their paths with any standard errors. Robust ones of an SEM hold the covariance of the data.
  uses_zero <- mbco || (boot && (!isTRUE(used$sem) || (ordinary && identical(used$draw_matrix, "least_squares"))))
  se <- if (stated && isTRUE(from_data$ok)) .parallel_se_ratio(extract, from_data) else c(ratio = NA_real_, z = NA_real_)
  narrow <- uses_zero && interval && se[["ratio"]] > 1.05 && se[["z"]] > 2.33
  moved <- is.finite(p_shown) && abs(p_shown - p_used) > 0.01 && p_value < 0.05
  if (moved || isTRUE(narrow)) {
    signal("probmed_stated_zero_covariance", c(
      sprintf("The model states that the residuals of %s are uncorrelated, and the 0 was used. In the data their correlation is %s%.2f%s.",
              if (stated) "the mediators" else paste0("`", names_of, "`", collapse = ", "),
              if (length(r) > 1L) "up to " else "", r[which.max(abs(r))],
              if (ordinary && p_value < 0.05) ", more than chance explains" else ""),
      if (moved) sprintf("With it, the plugin P_med would be %.3f instead of %.3f.", p_shown, p_used),
      if (isTRUE(narrow)) wider(se),
      if (!ordinary) "The test behind this message does not count clusters or weights."
    ))
  }
  record(residual_correlation_checked = TRUE, max_abs_residual_correlation = if (stated) max(abs(r)) else largest(used$r),
         estimate_with_residual_correlation = p_shown, estimate_independent_residuals = closed(NULL), residual_covariance = source,
         zero_pairs = names_of, zero_test_p = p_value, se_ratio = if (uses_zero) se[["ratio"]], interval_too_narrow = narrow)
}

#' @rdname dot-pmed_parallel_residual_check
#' @keywords internal
.robust_se_warning <- function(stated = FALSE) {
  warning(structure(class = c("probmed_parallel_robust_se", "warning", "condition"), list(message = paste0(
    "The SEM fit has robust, clustered or bootstrap standard errors, or ones that pmed() does not recognize. The interval ",
    "uses them as they are.", if (!stated) {
      paste0(" They can be wrong when the model leaves out the residual covariances of the mediators: include them, as in ",
             "`M1 ~~ M2`.")
    }
  ), call = NULL)))
}

#' Standard error of the indirect effect with correlated mediator residuals, relative to the one of MBCO
#'
#' Delta method. The covariance of the `a` paths of two mediators is that of their errors times `w_i' w_j`, where
#' `a_j = w_j' M_j`. MBCO takes it as 0.
#' @param extract A `medfit::ParallelMediationData`.
#' @param covariance From `.parallel_covariance()`.
#' @return `ratio` of the standard errors, and `z`: the added variance divided by its standard deviation when the errors
#'   are independent, so that chance correlations do not count. The paths count as fixed in it, so a cutoff for `z` is a
#'   rule of thumb. `NA` when they cannot be computed.
#' @keywords internal
.parallel_se_ratio <- function(extract, covariance) {
  none <- c(ratio = NA_real_, z = NA_real_)
  tryCatch({
    k <- nrow(covariance$r)
    prep <- .mbco_prep_parallel(extract, 0, 1)
    M <- qr.resid(prep$qr_Dy, prep$M)
    R_b <- stats::cov2cor(chol2inv(qr.R(qr(sweep(M, 2L, sqrt(colSums(M^2)), "/"), tol = 0))))
    # Shares of the standard error, on a scale where squares neither overflow nor vanish.
    from_a <- prep$b_hat * prep$a_se
    from_b <- prep$a_hat * prep$b_se
    size <- max(abs(c(from_a, from_b)))
    from_a <- from_a / size
    from_b <- from_b / size
    up <- upper.tri(diag(k))
    used <- sum(from_a^2) + sum(from_b * R_b %*% from_b)
    pairs <- outer(from_a, from_a) * covariance$cos_w
    diag(pairs) <- 0
    if (all(pairs == 0)) return(c(ratio = 1, z = 0))
    added <- 2 * sum((pairs * covariance$r)[up])
    out <- c(ratio = sqrt((used + added) / used), z = added / sqrt(2 * sum(pairs^2 / covariance$shared)))
    if (all(is.finite(out))) out else none
  }, error = function(e) none, warning = function(e) none)
}

#' Plugin (point estimate only) for parallel joint P_med.
#'
#' @keywords internal
.pmed_parallel_plugin <- function(extract, x_ref, x_value, ..., covariance = NULL) {
  a_vec <- extract@a_paths
  b_vec <- extract@b_paths
  delta <- .contrast(x_ref, x_value)
  est <- .pmed_parallel_closed(
    a_vec, b_vec, extract@sigma_mediators, extract@sigma_y, delta, covariance$r
  )
  ie_est <- sum(a_vec * b_vec)

  PmedResult(
    estimate = est,
    ci_lower = NA_real_,
    ci_upper = NA_real_,
    ci_level = NA_real_,
    method = "plugin",
    n_boot = NA_integer_,
    boot_estimates = numeric(0),
    ie_estimate = ie_est,
    ie_ci_lower = NA_real_,
    ie_ci_upper = NA_real_,
    ie_boot_estimates = numeric(0),
    x_ref = x_ref,
    x_value = x_value,
    source_extract = extract,
    converged = TRUE
  )
}

#' Names of the structural coefficients (a_j, b_j) in the parallel estimates
#' vector / vcov. Uses the structural aliases `a{j}` / `b{j}`, which BOTH the
#' lm/glm and lavaan medfit extractors expose (with full vcov rows) -- unlike the
#' source-specific `m{j}_<tx>` / `y_<mediator_j>` names, which exist only in the
#' lm/glm extractor and would break the parametric bootstrap on a lavaan extract.
#'
#' @keywords internal
.pmed_parallel_coef_names <- function(extract) {
  k <- length(extract@mediators)
  list(
    a = paste0("a", seq_len(k)),
    b = paste0("b", seq_len(k))
  )
}

#' Parametric bootstrap for parallel joint P_med.
#'
#' Draws the structural coefficient block `(a_1..a_k, b_1..b_k)` from
#' `N(estimates, V)` and evaluates the closed-form kernel per draw. `V` comes from
#' `.parallel_covariance()`. The residual variances are drawn too (`.draw_mediator_variance()`), because P_med of a strong
#' effect depends on them about as much as on the paths. With a stated covariance of 0 the matrix has
#' zeros between the mediators, except for an SEM with robust or bootstrap standard errors, and each variance gets its own draw
#' (`.residual_sd_plan()`). An SEM that least squares does not reproduce keeps its own matrix, and with medfit's record of the variances
#' they are drawn from it together with the paths (`.recorded_positions()`, `.draw_recorded_variance()`). Without a
#' covariance, the draws use the extract's matrix, independent residuals and fixed variances, as in 0.12.0.
#'
#' @keywords internal
.pmed_parallel_parametric_boot <- function(extract, x_ref, x_value,
                                           n_boot, ci_level, seed, ..., covariance = NULL) {
  if (!is.null(seed)) set.seed(seed)
  if (!requireNamespace("MASS", quietly = TRUE)) {
    stop("Package 'MASS' needed for parametric bootstrap. ",
      "Install with: install.packages('MASS')",
      call. = FALSE
    )
  }

  nm <- .pmed_parallel_coef_names(extract)
  all_nm <- c(nm$a, nm$b)
  missing <- setdiff(all_nm, rownames(extract@vcov))
  if (length(missing)) {
    stop("Parallel parametric bootstrap: structural coefficients not found in ",
      "the extract's vcov: ", paste(missing, collapse = ", "), ". ",
      "Use method = \"nonparametric_bootstrap\" or \"mbco\".",
      call. = FALSE
    )
  }
  mu <- extract@estimates[all_nm]
  known <- isTRUE(covariance$ok)
  Sigma <- if (known) covariance$V
  # NULL also when the extract's matrix lacks names: its own message follows.
  if (is.null(Sigma)) Sigma <- extract@vcov[all_nm, all_nm, drop = FALSE]
  # The matrix of an SEM can have them: by rounding, or with robust standard errors.
  if (isTRUE(covariance$stated) && !covariance$sem && any(Sigma[nm$a, nm$a][upper.tri(diag(length(nm$a)))] != 0, na.rm = TRUE)) {
    stop("The extract states a residual covariance of 0, but its covariance matrix has correlated a paths. It was ",
         "edited or put together by hand. Extract again with `residual_cov`.", call. = FALSE)
  }

  sm <- extract@sigma_mediators
  # An SEM whose matrix the draws use: with medfit's record its variances are drawn together with the paths.
  plan <- if (isTRUE(covariance$recorded)) {
    .residual_sd_plan(extract, rep(NA_real_, length(sm) + 1L))
  } else if (isTRUE(covariance$stated)) {
    .residual_sd_plan(extract, if (covariance$sem) covariance$df)
  }
  from_fit <- !is.null(.residual_params(extract))
  at <- if (isTRUE(covariance$recorded) && from_fit) {
    .recorded_positions(extract, plan, covariance)
  } else {
    unlist(lapply(plan, function(p) p$at), use.names = FALSE)
  }
  # Variances that share one parameter can share its entry.
  at <- unique(at)
  moved <- NULL
  if (length(at)) {
    of <- c(match(all_nm, rownames(extract@vcov)), at)
    theta <- .draw_coefs(n_boot, c(mu, stats::setNames(extract@estimates[at], at)), unname(extract@vcov[of, of]))
    moved <- theta[, as.character(at), drop = FALSE]
  } else {
    theta <- .draw_coefs(n_boot, mu, Sigma)
  }

  sy <- rep(extract@sigma_y, n_boot)
  if (isTRUE(covariance$stated)) {
    # Independent residuals: each variance has its own degrees of freedom, from medfit's record of the fit or, for an SEM,
    # from least squares.
    sds <- do.call(cbind, .draw_residual_sds(plan, n_boot, moved))
    through <- rowSums(theta[, nm$b, drop = FALSE]^2 * sds[, seq_along(sm), drop = FALSE]^2)
    sy <- sds[, length(sm) + 1L]
    .fixed_residual_sd_warning(plan, sem = covariance$sem, known = from_fit)
  } else if (isTRUE(covariance$recorded) && from_fit) {
    through <- .draw_recorded_variance(theta[, nm$b, drop = FALSE], sm, covariance, extract, plan, moved)
    sy <- .draw_residual_sds(plan["y"], n_boot, moved)$y
    plan[seq_along(sm)] <- .held_together(plan[seq_along(sm)], covariance$source)
    .fixed_residual_sd_warning(plan, sem = TRUE, known = TRUE)
    if (!identical(covariance$source, "data")) .bound_covariance_warning(extract)
  } else if (isTRUE(covariance$recorded)) {
    # A record without standard errors by position for the variances: these and the correlation stay fixed.
    v <- sweep(theta[, nm$b, drop = FALSE], 2L, sm, "*")
    through <- pmax(0, rowSums((v %*% covariance$r) * v))
    .fixed_residual_sd_warning(plan, sem = TRUE)
  } else if (known) {
    through <- .draw_mediator_variance(theta[, nm$b, drop = FALSE], sm, covariance)
    if (is.na(covariance$df_y)) {
      .fixed_residual_sd_warning(list(y = list(reason = "the extract does not show how many rows this model was fitted to")))
    } else {
      sy <- sy * sqrt(stats::rchisq(n_boot, covariance$df_y) / covariance$df_y)
    }
  }
  delta <- .contrast(x_ref, x_value)

  boot_estimates <- rep(NA_real_, n_boot)
  ie_boot_estimates <- rep(NA_real_, n_boot)
  reasons <- rep("ok", n_boot)
  for (i in seq_len(n_boot)) {
    a_vec <- theta[i, nm$a]
    b_vec <- theta[i, nm$b]
    est <- if (known) {
      .pmed_parallel_closed(a_vec, b_vec, sm, sy[i], delta, through = through[i])
    } else {
      .pmed_parallel_closed(a_vec, b_vec, sm, sy[i], delta)
    }
    ie <- sum(a_vec * b_vec)
    if (!is.finite(est) || !is.finite(ie)) {
      reasons[i] <- "nonfinite"
      next
    }
    boot_estimates[i] <- est
    ie_boot_estimates[i] <- ie
  }

  .pmed_parallel_boot_result(
    boot_estimates, ie_boot_estimates, reasons, ci_level, n_boot,
    "parametric_bootstrap", x_ref, x_value, extract, covariance
  )
}

#' Nonparametric bootstrap for parallel joint P_med.
#'
#' Resamples rows, refits the k mediator models and the outcome model, and
#' evaluates the closed-form kernel per resample.
#'
#' @keywords internal
.pmed_parallel_nonparametric_boot <- function(extract, x_ref, x_value,
                                              n_boot, ci_level, seed, ..., covariance = NULL) {
  if (!is.null(seed)) set.seed(seed)

  data <- extract@data
  if (is.null(data)) {
    stop("Data is required for nonparametric bootstrap.", call. = FALSE)
  }
  n <- nrow(data)
  tx <- extract@treatment
  meds <- extract@mediators
  out <- extract@outcome
  k <- length(meds)

  med_forms <- lapply(seq_len(k), function(j) {
    preds <- setdiff(extract@mediator_predictors[[j]], "(Intercept)")
    .label_formula(preds, meds[j], data)
  })
  preds_y <- setdiff(extract@outcome_predictors, "(Intercept)")
  form_y <- .label_formula(preds_y, out, data)

  delta <- .contrast(x_ref, x_value)
  boot_estimates <- rep(NA_real_, n_boot)
  ie_boot_estimates <- rep(NA_real_, n_boot)
  reasons <- rep("ok", n_boot)
  for (i in seq_len(n_boot)) {
    idx <- sample.int(n, n, replace = TRUE)
    bd <- data[idx, , drop = FALSE]
    fits <- tryCatch(
      list(m = lapply(med_forms, function(f) stats::lm(f, bd)),
           y = stats::lm(form_y, bd)),
      error = function(e) NULL
    )
    if (is.null(fits)) {
      reasons[i] <- "fit_error"
      next
    }
    cy <- stats::coef(fits$y)
    a_vec <- vapply(fits$m, function(fm) unname(stats::coef(fm)[tx]), numeric(1))
    b_vec <- vapply(meds, function(m) unname(cy[m]), numeric(1))
    # An aliased treatment or mediator coefficient is NA: the resample lost the
    # variation the estimand needs (for example, no treated row survived).
    # Any aliased coefficient (a collinear covariate too) means the resample no
    # longer identifies the requested adjustment model.
    if (anyNA(c(a_vec, b_vec)) ||
        anyNA(unlist(lapply(c(fits$m, list(fits$y)), stats::coef)))) {
      reasons[i] <- "rank_loss"
      next
    }
    sm_vec <- vapply(fits$m, function(fm) stats::sigma(fm), numeric(1))
    sy_b <- stats::sigma(fits$y)
    r_b <- if (isTRUE(covariance$ok) && !isTRUE(covariance$stated)) {
      designs <- lapply(fits$m, .fit_design)
      .mediator_correlation(designs, length(unique(idx[match(designs[[1L]]$rows, rownames(bd))])))$r
    }
    est <- if (anyNA(r_b)) NA_real_ else .pmed_parallel_closed(a_vec, b_vec, sm_vec, sy_b, delta, r_b)
    ie <- sum(a_vec * b_vec)
    if (!is.finite(est) || !is.finite(ie) || any(sm_vec <= 0) || sy_b <= 0) {
      reasons[i] <- "nonfinite"
      next
    }
    boot_estimates[i] <- est
    ie_boot_estimates[i] <- ie
  }

  .pmed_parallel_boot_result(
    boot_estimates, ie_boot_estimates, reasons, ci_level, n_boot,
    "nonparametric_bootstrap", x_ref, x_value, extract, covariance
  )
}

#' Assemble a bootstrap `PmedResult` (shared by both parallel bootstraps).
#'
#' Follows the single-mediator completion rule: a draw is valid when its fits
#' and estimates are finite, and the percentile interval is reported only when
#' at least 99% of the requested draws are valid. Otherwise the bounds are `NA`,
#' `converged` is `FALSE`, and the point estimate is the plugin value, because
#' failed resamples can select a biased subset of the draws. `reasons` holds
#' one of `"ok"`, `"fit_error"`, `"rank_loss"` or `"nonfinite"` per draw.
#'
#' @keywords internal
.pmed_parallel_boot_result <- function(boot_estimates, ie_boot_estimates,
                                       reasons, ci_level, n_boot, method,
                                       x_ref, x_value, extract, covariance = NULL) {
  valid <- reasons == "ok"
  n_valid <- sum(valid)
  if (n_valid == 0L) {
    stop(method, " produced no valid draws out of ", n_boot, " (failures: ",
         paste(names(table(reasons)), table(reasons), sep = " = ", collapse = ", "),
         "); the design cannot be bootstrapped.", call. = FALSE)
  }
  complete <- n_valid >= ceiling(0.99 * n_boot)
  alpha <- 1 - ci_level
  probs <- c(alpha / 2, 1 - alpha / 2)
  if (complete) {
    ci <- stats::quantile(boot_estimates[valid], probs = probs, names = FALSE)
    ie_ci <- stats::quantile(ie_boot_estimates[valid], probs = probs, names = FALSE)
    estimate <- mean(boot_estimates[valid])
    ie_estimate <- mean(ie_boot_estimates[valid])
    status <- "ok"
    endpoint_status <- c(lower = "percentile", upper = "percentile")
  } else {
    ci <- ie_ci <- c(NA_real_, NA_real_)
    plug <- .pmed_parallel_plugin(extract, x_ref, x_value, covariance = covariance)
    estimate <- plug@estimate
    ie_estimate <- plug@ie_estimate
    status <- "bootstrap_incomplete"
    endpoint_status <- c(lower = "failed", upper = "failed")
  }
  point_method <- if (complete) "bootstrap" else "plugin"
  failures <- table(factor(reasons[!valid],
    levels = c("fit_error", "rank_loss", "nonfinite")))

  PmedResult(
    estimate = estimate,
    ci_lower = ci[1],
    ci_upper = ci[2],
    ci_level = ci_level,
    method = method,
    n_boot = as.integer(n_boot),
    boot_estimates = boot_estimates,
    ie_estimate = ie_estimate,
    ie_ci_lower = ie_ci[1],
    ie_ci_upper = ie_ci[2],
    ie_boot_estimates = ie_boot_estimates,
    x_ref = x_ref,
    x_value = x_value,
    source_extract = extract,
    converged = complete,
    diagnostics = list(
      interval_status = status,
      endpoint_status = endpoint_status,
      n_requested = as.integer(n_boot),
      n_valid = as.integer(n_valid),
      completion_rule = 0.99,
      failures = stats::setNames(as.integer(failures), names(failures)),
      point_method = point_method
    )
  )
}
