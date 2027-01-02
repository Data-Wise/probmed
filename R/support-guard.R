#' Supported-model guard for single-mediator P_med
#'
#' The core draws Gaussian responses (identity link) or Bernoulli responses
#' (logit or probit link) and nothing else. Fitting a GLM is not the same as
#' being able to generate its response law, so every other family, link and
#' non-additive structure is rejected here, before any random draw.
#'
#' @name support-guard
#' @keywords internal
NULL

#' Is a (family, link) pair one the core can simulate?
#' @keywords internal
.supported_family <- function(family) {
  if (is.null(family)) return(TRUE)
  fam <- family$family
  link <- family$link
  (identical(fam, "gaussian") && identical(link, "identity")) ||
    (identical(fam, "binomial") && link %in% c("logit", "probit"))
}

#' Is the inverse link the standard one of the link's name?
#'
#' The fit and the simulation use `family$linkinv`; the NIE goes by the name of the link. A Gaussian
#' side never uses the inverse link.
#' @keywords internal
.standard_inverse_link <- function(family) {
  if (.is_gaussian(family)) return(TRUE)
  eta <- seq(-30, 30, by = 0.25)
  standard <- stats::make.link(family$link)$linkinv(eta)
  isTRUE(tryCatch(max(abs(family$linkinv(eta) - standard)) <= 1e-8, error = function(e) FALSE))
}

#' Describe a family for an error message
#' @keywords internal
.family_label <- function(family) {
  if (is.null(family)) return("gaussian(identity)")
  paste0(family$family, "(", family$link, ")")
}

#' Model terms that involve a variable other than as its own main effect
#'
#' Returns the term labels (e.g. `"X:M"`, `"I(M^2)"`, `"log(X)"`) that mention
#' any of `vars` without being exactly one of them. For the terms of a formula, which are R code;
#' `.offending_columns()` reads the coefficient names of an extract.
#' @keywords internal
.offending_terms <- function(labels, vars) {
  labels <- setdiff(labels, "(Intercept)")
  bad <- vapply(labels, function(lab) {
    if (lab %in% vars) return(FALSE)
    used <- tryCatch(all.vars(str2lang(lab)), error = function(e) lab)
    any(used %in% vars)
  }, logical(1))
  labels[bad]
}

#' Model-matrix columns that use the treatment or the mediator beyond a main effect
#'
#' An extract holds coefficient names, not terms, and a name such as `X:factor(G)b` is not R code
#' (GitHub #233). The names are read by `.label_parts()`, so text from a factor level does not count
#' as a variable. A name that cannot be read, or that has two readings, is flagged when the treatment
#' or mediator label is one of its `:`-separated pieces, or when the text after a `:` uses one of their
#' variables. Another level of the treatment's own factor
#' is a main effect.
#' Reading a name can evaluate a term, so callers wrap this in `.with_preserved_rng()`.
#' @param extract A medfit extract with one mediator.
#' @param labels Coefficient names of one equation, without the `m_` or `y_` prefix.
#' @param levels Accept a name such as `G1:X` when `G` has a level `1:X`? With other contrasts that name
#'   is column `G1` times `X`, so `FALSE` flags it; see `.unverified_level_stop()`.
#' @return The names in `labels` that are not supported.
#' @keywords internal
.offending_columns <- function(extract, labels, levels = TRUE) {
  tx <- extract@treatment
  med <- extract@mediator
  data <- extract@data
  labels <- setdiff(labels, c("(Intercept)", tx, med))
  vars <- c(tx, med, .own_label_vars(tx, data), .own_label_vars(med, data))
  # Without data, the linear contrast `o.L` of an ordered treatment is known by its name only.
  if (is.null(data) && endsWith(tx, ".L")) {
    vars <- c(vars, paste0(sub("[.]L$", "", tx), c("", ".Q")))
  }
  tx_factor <- .label_factor(tx, data)
  bad <- vapply(labels, function(lab) {
    unread <- any(vapply(.label_parts(lab, data, asNamespace("stats")), function(part) {
      part$clash || (is.null(part$value) && is.null(part$factor) && !part$term)
    }, logical(1)))
    joined <- any(vapply(c(tx, med), function(v) {
      grepl(paste0(":", v, ":"), paste0(":", lab, ":"), fixed = TRUE)
    }, logical(1)))
    # An open bracket in a level hides the rest of the label, so the text after each `:` is read too.
    at <- gregexpr(":", lab, fixed = TRUE)[[1L]]
    after <- vapply(at[at > 0L], function(i) substring(lab, i + 1L), "")
    behind <- any(unlist(lapply(after, .coef_label_vars)) %in% vars)
    if ((unread || !levels) && (joined || behind)) return(TRUE)
    if (any(.label_factor(lab, data) %in% tx_factor)) return(FALSE)
    any(.coef_label_vars(lab, data) %in% vars)
  }, logical(1))
  labels[bad]
}

#' Variables behind the treatment or mediator label
#'
#' A stored column `m1` also reads as level `1` of a stored factor `m`. The factor counts only when the
#' column is constant within each of its levels, as a dummy column `armB` of `arm` is.
#' @keywords internal
.own_label_vars <- function(label, data) {
  vars <- .coef_label_vars(label, data)
  column <- if (is.data.frame(data)) data[[label]]
  if (is.null(column)) return(vars)
  Filter(function(v) {
    level <- data[[v]]
    !(is.factor(level) || is.character(level) || is.logical(level)) ||
      !anyDuplicated(unique(stats::na.omit(data.frame(level, column)))$level)
  }, vars)
}

#' What to do about an unsupported term, for the messages of both extract paths
#' @keywords internal
.unsupported_advice <- paste0(
  " Covariates may be transformed or interact with each other, but not with the treatment or the ",
  "mediator. If a listed term is only a factor level, rename the level, or store a factor made in ",
  "the formula as a column of `data`."
)

#' Reject missing values in the user's data before any model is fitted
#'
#' Newer medfit extractions keep only the rows a fit used, so a later check on
#' the extracted data cannot see the missing rows (and the two models can be
#' fitted to different samples). The check therefore runs on the data the
#' caller passed, using the variables named in either formula.
#' @keywords internal
.check_formula_data_complete <- function(formula_y, formula_m, data) {
  if (!is.data.frame(data)) return(invisible(TRUE))
  used <- intersect(unique(c(all.vars(formula_y), all.vars(formula_m))),
                    names(data))
  incomplete <- used[vapply(data[used], anyNA, logical(1))]
  if (length(incomplete)) {
    stop("pmed() found missing values in the model variables (",
         paste0("`", incomplete, "`", collapse = ", "),
         "). Use complete cases before fitting; the bootstrap would ",
         "otherwise resample rows the fit dropped.", call. = FALSE)
  }
  invisible(TRUE)
}

#' Require each formula's response to be a column of the data
#'
#' The computing methods read the mediator and the outcome from the stored data
#' by name, so a transformed response (`log(Y) ~ ...`), `d$Y ~ ...` or a
#' variable from the calling environment would be refitted on the wrong column
#' or not found (GitHub #216). The response must be a name, backticked or not,
#' of a column of `data`.
#' @keywords internal
.check_formula_responses <- function(formula_y, formula_m, data) {
  if (!is.data.frame(data)) return(invisible(TRUE))
  for (role in c("outcome", "mediator")) {
    f <- if (role == "outcome") formula_y else formula_m
    lhs <- if (length(f) == 3L) f[[2L]] else NULL
    if (!is.name(lhs) || !as.character(lhs) %in% names(data)) {
      stop("pmed() needs the ", role, " (`", paste(deparse(lhs), collapse = " "),
           "`) as a column of `data`. Add the transformed variable to `data` and use its ",
           "name in the formula.", call. = FALSE)
    }
  }
  invisible(TRUE)
}

#' Reject structures a formula would fit but the core cannot represent
#'
#' Called by the formula method before any model is fitted. The literal
#' labels `X:M` or `M:X` (treatment and mediator) are accepted on the outcome
#' side only, and only for a Gaussian (identity) mediator and outcome; the
#' mediator formula still rejects every interaction. Covariate interactions
#' and transformed treatment/mediator terms stay unsupported.
#' @keywords internal
.check_supported_formulas <- function(formula_y, formula_m, treatment, mediator,
                                      family_y = stats::gaussian(),
                                      family_m = stats::gaussian()) {
  vars <- c(treatment, mediator)
  xm_labels <- c(paste0(treatment, ":", mediator), paste0(mediator, ":", treatment))
  labels_y <- attr(stats::terms(formula_y), "term.labels")
  bad_y <- setdiff(.offending_terms(labels_y, vars), xm_labels)
  if (any(labels_y %in% xm_labels)) {
    .check_xm_families(family_y, family_m, labels_y[labels_y %in% xm_labels][1L])
  }
  bad_m <- .offending_terms(attr(stats::terms(formula_m), "term.labels"), vars)
  if (!is.null(attr(stats::terms(formula_y), "offset")) ||
      !is.null(attr(stats::terms(formula_m), "offset"))) {
    stop("pmed() does not support `offset()` terms: the calculation ",
         "would ignore them.", call. = FALSE)
  }
  bad <- c(bad_m, bad_y)
  if (length(bad)) {
    stop(
      "pmed() supports additive single-mediator models only: the treatment `",
      treatment, "` and mediator `", mediator, "` must enter as main effects. ",
      "Unsupported term(s): ", paste0("`", unique(bad), "`", collapse = ", "),
      ". Covariate interactions and transformed treatment/mediator terms are ",
      "not implemented; a treatment-by-mediator term (`", xm_labels[1L], "`) is ",
      "accepted on the outcome side for Gaussian models.",
      call. = FALSE
    )
  }
  invisible(TRUE)
}

#' Validate an extracted single-mediator model before computation
#'
#' Checks the response families and links, the term structure, and that every
#' coefficient was estimated (rank deficiency leaves aliased coefficients `NA`).
#' @keywords internal
.check_supported_extract <- function(extract, method = NULL) {
  if (anyDuplicated(extract@mediator_predictors) ||
      anyDuplicated(extract@outcome_predictors) || anyDuplicated(names(extract@estimates))) {
    stop("Extract has duplicate model columns. Rename the conflicting variables.", call. = FALSE)
  }
  for (side in c("mediator", "outcome")) {
    family <- if (side == "mediator") extract@family_m else extract@family_y
    if (!.supported_family(family)) {
      stop(
        "pmed() does not support a ", .family_label(family), " ", side,
        ". Supported: gaussian(identity), binomial(logit), binomial(probit). ",
        "Count, ordinal and other families are not implemented.",
        call. = FALSE
      )
    }
    if (!.standard_inverse_link(family)) {
      stop("The ", side, " model's family is called ", .family_label(family), ", but its inverse link is not the ",
           "standard one of that name. Fit the model with ", family$family, "(\"", family$link, "\").", call. = FALSE)
    }
  }
  if (.needs_standardization(extract) && is.null(extract@data)) {
    # Covariates do not cancel under a nonlinear link; standardizing over
    # them needs the analysis rows.
    stop("pmed() needs the source data to standardize over covariates (",
         paste0("`", .covariate_terms(extract), "`", collapse = ", "),
         ") with a binary mediator or outcome.", call. = FALSE)
  }
  # The treatment-by-mediator label is accepted only on an extract carrying the
  # marker; a plain extract listing it would silently drop the d * h term.
  marker <- attr(extract, "probmed_xm", exact = TRUE)
  bad_y <- .with_preserved_rng(.offending_columns(extract, extract@outcome_predictors))
  if (!is.null(marker)) {
    # Another label would let a covariate's coefficient act as the interaction.
    xm <- c(paste0(extract@treatment, ":", extract@mediator),
            paste0(extract@mediator, ":", extract@treatment))
    if (!marker$label %in% intersect(xm, extract@outcome_predictors) ||
        !paste0("y_", marker$label) %in% names(extract@estimates)) {
      stop("The treatment-by-mediator marker does not match the extract's ",
           "outcome terms.", call. = FALSE)
    }
    bad_y <- setdiff(bad_y, marker$label)
  }
  bad <- c(.with_preserved_rng(.offending_columns(extract, extract@mediator_predictors)), bad_y)
  if (length(bad)) .unsupported_stop(bad)
  if (!extract@treatment %in% extract@mediator_predictors ||
      !extract@mediator %in% extract@outcome_predictors) {
    stop(
      "pmed() needs the treatment as a predictor of the mediator and the ",
      "mediator as a predictor of the outcome.",
      call. = FALSE
    )
  }
  .check_supported_data(extract, method = method)
  .stop_aliased(extract)
  invisible(TRUE)
}

#' Does an extract hold paths or residual SDs on another scale than its estimates?
#'
#' Two signs that do not depend on labels, the estimator or the data:
#'
#' * medfit gives the names `a`, `b` and `c_prime` (`a1`, `b1`, ...) an exact copy of the covariance row of the path they
#'   stand for. That row finds the path under any label. In a standardized extract it has another value. Parameters
#'   tied by a constraint can share a row too, so it counts only when no parameter with that row has the value.
#' * No residual SD belongs to an estimate, although the extract has at least as many labels left that can name the
#'   residual variances. When a model fixes all its residual variances, those labels are missing. A label is left when
#'   no path of the indirect or direct effect has its covariance row and value, and there must be more of them than
#'   covariate paths without a name such as `M~C`. A label's spelling says nothing: `m_2` can name a variance.
#'
#' Values alone are not compared across parameters: an unrelated one can match by chance. What stays hidden: a model
#' whose paths are all exactly 0 or all have medfit's own names, and whose variances are labeled, some of them fixed or
#' together with as many fixed covariate paths, and a variance label that contains `~`. What stops although it is right:
#' a model that fixes all its residual variances and labels as many intercepts or covariances; the message says what to do.
#' @param sds The residual SDs of the extract.
#' @keywords internal
.hidden_standardized <- function(extract, sds) {
  est <- extract@estimates
  V <- extract@vcov
  nm <- names(est)
  if (is.null(nm) || !identical(dim(V), rep(length(est), 2L)) || !(is.null(rownames(V)) || identical(rownames(V), nm))) return(FALSE)
  parallel <- S7::S7_inherits(extract, medfit::ParallelMediationData)
  meds <- if (parallel) extract@mediators else extract@mediator
  own <- if (parallel) paste0(rep(c("a", "b"), each = length(meds)), seq_along(meds)) else c("a", "b")
  # A parameter tied to a path by its label repeats the name.
  paths <- nm %in% c(own, "c_prime") & !duplicated(nm)
  labels <- !paths & !grepl("~", nm, fixed = TRUE)
  for (i in which(paths)) {
    same <- setdiff(which(apply(V, 1L, function(row) identical(unname(row), unname(V[i, ])))), i)
    equal <- abs(est[same] - est[i]) <= 1e-8 * abs(est[same])
    if (isTRUE(V[i, i] > 0) && length(same) && !any(equal, na.rm = TRUE)) return(TRUE)
    labels[same[equal %in% TRUE]] <- FALSE
  }
  covariates <- function(y, x) paste0(y, "~", setdiff(x, c(extract@treatment, meds)), recycle0 = TRUE)
  m_predictors <- if (parallel) extract@mediator_predictors else list(extract@mediator_predictors)
  slots <- c(unlist(Map(covariates, meds, m_predictors)), covariates(extract@outcome, extract@outcome_predictors))
  sds <- sds[is.finite(sds)]
  length(sds) > 0L && sum(labels) >= length(sds) && sum(labels) > sum(!slots %in% nm) &&
    !any(vapply(sds, function(s) any(abs(est - s^2) <= 1e-8 * s^2, na.rm = TRUE), NA))
}

#' Stop for a standardized lavaan extract (#241)
#'
#' `medfit::extract_mediation(standardized = TRUE)` puts standardized paths and residual SDs in the
#' slots but keeps the raw residual variances, covariance matrix and data. Every method except the
#' plug-in would mix the two scales. The extract has no flag for this, so the stored residual
#' variances (`M~~M`) are compared with the residual SD slots. Labels replace these names; then
#' `.hidden_standardized()` looks further. A single-mediator extract also shows it by lacking `m_<treatment>`.
#' medfit after 0.30.0 standardizes the estimates and the covariance matrix too; then nothing is mixed.
#' @param extract A `MediationData` or `ParallelMediationData` extract.
#' @keywords internal
.sem_standardized_stop <- function(extract, method) {
  if (identical(method, "plugin") || !identical(extract@source_package, "lavaan")) {
    return(invisible(NULL))
  }
  parallel <- S7::S7_inherits(extract, medfit::ParallelMediationData)
  est <- stats::setNames(as.numeric(extract@estimates), names(extract@estimates))
  meds <- if (parallel) extract@mediators else extract@mediator
  sds <- list(if (parallel) extract@sigma_mediators else extract@sigma_m, extract@sigma_y)
  sds <- lapply(sds, function(s) if (is.null(s)) NA_real_ else as.numeric(s))
  vars <- c(meds, extract@outcome)
  # A slot of the wrong length cannot be matched to its variances.
  sds <- c(rep_len(if (length(sds[[1L]]) == length(meds)) sds[[1L]] else NA_real_, length(meds)),
           sds[[2L]][1L])
  # medfit's record has the variances by position, whatever their names, and says on which scale the extract is. An extract that
  # was edited can still be on two.
  tab <- .residual_params(extract)$table
  marked <- !is.null(tab)
  at <- if (marked) tab$position[match(paste(vars, vars), paste(tab$lhs, tab$rhs))] else match(paste0(vars, "~~", vars), names(est))
  stored <- unname(est[at])
  mixed <- any(abs(stored - sds^2) > 1e-8 * abs(stored), na.rm = TRUE)
  hidden <- !marked && !mixed && .hidden_standardized(extract, sds)
  advice <- paste0(
    "Use method = \"plugin\", or standardize the columns before fitting the model and extract ",
    "with standardized = FALSE (GitHub #241)."
  )
  if (hidden) {
    advice <- paste0(advice, " If it was made with standardized = FALSE, remove the labels from the model.")
  }
  if (mixed || hidden) {
    stop("This lavaan extract has standardized coefficients, but its data and covariance matrix ",
         "are not standardized, so method = \"", method, "\" would mix two scales. ", advice,
         call. = FALSE)
  }
  if (parallel && .standardized_parallel(extract)) {
    stop("This lavaan extract has standardized coefficients and several mediators, so method = \"", method, "\" cannot give a right ",
         "interval: standardized paths and residual SDs move together, and the draws do not. For the same P_med with an interval, ",
         "extract without `standardized = TRUE` and multiply the contrast by the SD of the treatment, as in ",
         "`x_ref = 0, x_value = sd(", extract@treatment, ")`. method = \"plugin\" works (GitHub #241).", call. = FALSE)
  }
  if (!parallel) {
    want <- c(paste0("m_", extract@treatment), paste0("y_", extract@mediator))
    # The default method also draws the direct path.
    if (method == "parametric_bootstrap") want <- c(want, paste0("y_", extract@treatment))
    lost <- want[!want %in% names(est)]
    if (length(lost)) {
      stop("This lavaan extract has no coefficient named `", lost[1L], "`, as when it was made ",
           "with standardized = TRUE or has a latent or ordered variable, so method = \"", method,
           "\" cannot use it. ", advice, call. = FALSE)
    }
    # A label of the model can have such a name and belong to another parameter.
    for (i in 1:2) if (!.same_parameter(extract, c("a", "b")[i], want[i])) {
      stop("In this lavaan extract the label `", want[i], "` names another parameter than the path from `",
           c(extract@treatment, extract@mediator)[i], "`. pmed() looks up the path under that name. Use another label in the model.",
           call. = FALSE)
    }
    if (method != "parametric_bootstrap" && .standardized_single(extract)) {
      stop("This lavaan extract has standardized coefficients, but method = \"", method, "\" refits the data, which are not ",
           "standardized. Use method = \"parametric_bootstrap\" or \"plugin\", or standardize the columns before fitting the model ",
           "and extract with standardized = FALSE (GitHub #241).", call. = FALSE)
    }
  }
  invisible(NULL)
}

#' @rdname dot-sem_standardized_stop
#' @param alias,name Two names of the estimates.
#' @return `.same_parameter()`: do both have the same value and covariance row? `TRUE` when one is not stored.
#' @keywords internal
.same_parameter <- function(extract, alias, name) {
  est <- extract@estimates
  V <- extract@vcov
  nm <- c(alias, name)
  if (!all(nm %in% names(est)) || !all(nm %in% rownames(V)) || anyNA(est[nm])) return(TRUE)
  row <- abs(V[alias, ] - V[name, ]) <= 1e-6 * sqrt(abs(V[alias, alias]) * abs(diag(V)))
  abs(est[[alias]] - est[[name]]) <= 1e-8 * max(abs(est[nm])) && all(row, na.rm = TRUE)
}

#' @rdname dot-sem_standardized_stop
#' @details With medfit 0.31.0 or later nothing in a standardized extract is mixed, and a one-mediator extract with the labels
#'   `m_X` and `y_M` passes. The methods that refit the data then need `.standardized_single()`. medfit adds the names
#'   `m_X`, `y_M` and `y_X` after `c_prime` to a raw extract only. When the model itself has all three as labels, the
#'   data decide: are the paths closer to least squares on the columns or on the standardized columns? Not exactly,
#'   because weights and constraints move them.
#' @return `.standardized_single()`: `TRUE` or `FALSE`, for a one-mediator lavaan extract.
#' @keywords internal
.standardized_single <- function(extract) {
  record <- .residual_params(extract)
  if (!is.null(record)) return(record$standardized)
  nm <- names(extract@estimates)
  at <- match(paste0(c("m_", "y_", "y_"), c(extract@treatment, extract@mediator, extract@treatment)), nm)
  if (any(at > match("c_prime", nm), na.rm = TRUE)) return(FALSE)
  if (anyNA(at)) return(TRUE)
  data <- extract@data
  # How much closer the path is to the standardized slope, in logarithms.
  closer <- function(given, y, x, predictors) {
    fit <- stats::lm(.label_formula(setdiff(predictors, "(Intercept)"), y, data), data)
    ratio <- given / stats::coef(fit)[[x]]
    scale <- stats::sd(stats::model.matrix(fit)[, x]) / stats::sd(stats::model.response(fit$model))
    if (is.finite(ratio) && ratio > 0) abs(log(ratio)) - abs(log(ratio / scale)) else 0
  }
  score <- tryCatch(.with_preserved_rng(suppressWarnings(
    closer(extract@a_path, extract@mediator, extract@treatment, extract@mediator_predictors) +
      closer(extract@b_path, extract@outcome, extract@mediator, extract@outcome_predictors)
  )), error = function(e) 0)
  score > 1e-3
}

#' Stop when a Gaussian model has no residual SD
#'
#' With both SDs taken as 0, each simulated P_med would be 0 or 1. A pooled object from missingmed
#' has neither SD. An SD of 0 is a value and passes; a binary model needs none.
#' @param extract A `MediationData` extract.
#' @keywords internal
.residual_sd_stop <- function(extract) {
  ok <- function(s) length(s) == 1L && is.numeric(s) && is.finite(s) && s >= 0
  bad <- c(mediator = .is_gaussian(extract@family_m) && !ok(extract@sigma_m),
           outcome = .is_gaussian(extract@family_y) && !ok(extract@sigma_y))
  if (!any(bad)) return(invisible(NULL))
  stop("pmed() needs the residual SD of the ", paste(names(bad)[bad], collapse = " and "),
       if (all(bad)) " models" else " model", ", but the extract has no valid ",
       paste0("`", c("sigma_m", "sigma_y")[bad], "`", collapse = ", "), ". An object pooled over ",
       "imputations keeps none, and pmed() cannot use it. Otherwise extract again from the ",
       "fitted models, or use the formula interface.", call. = FALSE)
}

#' @keywords internal
.unsupported_stop <- function(bad, why = NULL) {
  stop(
    "pmed() supports additive single-mediator models only. Unsupported ",
    "term(s): ", paste0("`", unique(bad), "`", collapse = ", "), ".", why, .unsupported_advice,
    call. = FALSE
  )
}

#' Stop when only a refit could tell a factor level from an interaction
#'
#' `G1:X` is level `1:X` of `G`, or with other contrasts column `G1` times `X`. A refit that agrees
#' settles it. Without one, the name counts as an interaction (GitHub #233).
#' @param extract An additive extract that passed `.check_supported_extract()`.
#' @param check The list from `.refit_agreement()`.
#' @keywords internal
.unverified_level_stop <- function(extract, check) {
  if (!is.na(check$status)) return(invisible(NULL))
  labels <- union(extract@mediator_predictors, extract@outcome_predictors)
  bad <- .with_preserved_rng(.offending_columns(extract, labels, levels = FALSE))
  if (length(bad)) {
    .unsupported_stop(bad, paste0(" The name may be a factor level or an interaction, and pmed() could ",
                                  "not refit the model to tell: ", check$reason, ". Rename the ",
                                  "level, or use the formula interface."))
  }
  invisible(NULL)
}

#' Stop for coefficients that a rank-deficient fit left unestimated
#' @keywords internal
.stop_aliased <- function(extract) {
  est <- extract@estimates
  model_coefs <- est[grepl("^(m|y)_", names(est))]
  if (anyNA(model_coefs)) {
    stop(
      "pmed() found unestimated (aliased) coefficients: ",
      paste0("`", names(model_coefs)[is.na(model_coefs)], "`", collapse = ", "),
      ". The design is rank deficient.",
      call. = FALSE
    )
  }
  invisible(TRUE)
}

#' Stop when the pairs behind the model bootstrap's estimate cannot be counted
#'
#' It simulates `100 * n_sim` pairs.
#' @keywords internal
.pair_count_stop <- function(n_sim, method) {
  most <- .Machine$integer.max %/% 100L
  if (method == "model_bootstrap" && n_sim > most) {
    stop("method = \"model_bootstrap\" simulates 100 * n_sim pairs for its estimate; `n_sim` can be at most ", most, ".",
         call. = FALSE)
  }
  invisible(NULL)
}

#' Validate the numerical controls shared by every method
#' @keywords internal
.check_controls <- function(x_ref, x_value, n_boot, ci_level, seed, n_sim,
                            method) {
  scalar_num <- function(x) is.numeric(x) && length(x) == 1L && is.finite(x)
  count <- function(x) scalar_num(x) && x >= 1 && x == round(x)
  if (!scalar_num(x_ref) || !scalar_num(x_value)) {
    stop("`x_ref` and `x_value` must be single finite numbers.", call. = FALSE)
  }
  if (method %in% c("parametric_bootstrap", "nonparametric_bootstrap",
                    "model_bootstrap") &&
      !(count(n_boot) && n_boot >= 2)) {
    stop("`n_boot` must be a single whole number of at least 2 for bootstrap ",
         "methods.", call. = FALSE)
  }
  if (!count(n_sim)) {
    stop("`n_sim` must be a single positive whole number.", call. = FALSE)
  }
  if (!scalar_num(ci_level) || ci_level <= 0 || ci_level >= 1) {
    stop("`ci_level` must be a single number strictly between 0 and 1.",
         call. = FALSE)
  }
  if (!is.null(seed) && !scalar_num(seed)) {
    stop("`seed` must be NULL or a single finite number.", call. = FALSE)
  }
  invisible(TRUE)
}

#' Covariates the model uses beyond the treatment and mediator
#' @keywords internal
.covariate_terms <- function(extract) {
  vars <- c(extract@treatment, extract@mediator, "(Intercept)")
  unique(c(setdiff(extract@mediator_predictors, vars),
           setdiff(extract@outcome_predictors, vars)))
}

#' Data-level checks: missing rows, variable types, binary responses
#'
#' The nonparametric bootstrap resamples `extract@data`, so rows a model fit
#' dropped for missingness would come back; and a binomial response that is not
#' coded 0/1 (proportions, successes/failures) cannot be simulated as Bernoulli.
#' @keywords internal
.check_supported_data <- function(extract, method = NULL) {
  data <- extract@data
  if (is.null(data)) return(invisible(TRUE))
  labels <- c(extract@mediator_predictors, extract@outcome_predictors)
  labels <- setdiff(labels, "(Intercept)")
  saved <- attr(extract, "probmed_design", exact = TRUE)
  used <- if (is.list(saved)) saved$variables
  if (is.null(used)) {
    used <- unique(c(extract@treatment, extract@mediator, extract@outcome,
                     unlist(lapply(labels, .label_vars, data = data))))
  }
  used <- intersect(used, names(data))
  if (anyNA(data[, used, drop = FALSE])) {
    stop("pmed() found missing values in the model variables (",
         paste0("`", used[vapply(data[used], anyNA, logical(1))], "`",
                collapse = ", "),
         "). Use complete cases before fitting; the bootstrap would ",
         "otherwise resample rows the fit dropped.", call. = FALSE)
  }
  for (v in c(extract@treatment, extract@mediator)) {
    # A latent mediator has no observed column; the plug-in uses fitted paths.
    if (identical(method, "plugin") && identical(v, extract@mediator) &&
          .is_gaussian(extract@family_m) && .is_gaussian(extract@family_y) &&
          !v %in% names(data)) next
    if (!is.numeric(data[[v]]) && !is.logical(data[[v]])) {
      stop("pmed() needs a numeric `", v, "` (code a binary variable as 0/1).",
           call. = FALSE)
    }
  }
  sides <- list(list(fam = extract@family_m, var = extract@mediator),
                list(fam = extract@family_y, var = extract@outcome))
  for (sd in sides) {
    if (!.is_gaussian(sd$fam)) {
      y <- data[[sd$var]]
      if (!is.null(y) && !(is.numeric(y) || is.logical(y))) {
        stop("Binary responses must be numeric or logical and coded 0/1. ",
             "Convert factor labels explicitly before fitting.", call. = FALSE)
      }
      if (!is.null(y) && !all(y %in% c(0, 1))) {
        stop("pmed() simulates a binomial `", sd$var, "` as Bernoulli and ",
             "needs it coded 0/1; proportions and successes/failures are not ",
             "supported.", call. = FALSE)
      }
    }
  }
  invisible(TRUE)
}

#' Say that a standardized extract has its contrast in standard deviations
#'
#' The default contrast, 0 to 1, is then one standard deviation of the treatment, not one group against the other. Only
#' medfit's record (`residual_params`) tells.
#' @param extract An extract with one or several mediators.
#' @return `NULL`, after a message of the class `probmed_standardized_units` for a standardized extract.
#' @keywords internal
.standardized_units_message <- function(extract) {
  if (isTRUE(.residual_params(extract)$standardized)) {
    message(structure(class = c("probmed_standardized_units", "message", "condition"), list(message = paste0(
      "This extract is standardized: `x_ref` and `x_value` count standard deviations of `", extract@treatment, "`, not its own units. ",
      "For two groups coded 0 and 1, extract without `standardized = TRUE`.\n"
    ), call = NULL)))
  }
  invisible(NULL)
}
