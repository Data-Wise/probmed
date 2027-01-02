#' Which residual covariance of the mediators an SEM extract gives
#'
#' The mediators covary or not by the user's model. medfit records what a lavaan or `fit_sem()` model says about each pair
#' (`extract@residual_cov`, medfit after 0.31.0). All pairs come from one source, never from two
#' (tasks/SPEC-0.14.0-2027-01-01.md):
#'
#' * every pair stated: the model's values (each as 0: `.stated_covariance()`);
#' * a pair left out and none held at a value: the data. Where least squares reproduces the fit, `.parallel_covariance()` has the
#'   correlation; otherwise medfit's `sample_correlation`. Without one (FIML), the fitted values, with a warning;
#' * a pair left out and another one held at 0 or a number: a stop, because the rest of the model would be a guess.
#' @param extract A `medfit::ParallelMediationData`.
#' @return `.covariance_record()`: `NULL` without a record of an SEM fit. Else the record's `pairs` with `i` and `j`, the positions of
#'   the mediators, `said`, whether the model says something about the pair (a latent cause can, without the line), and `held`,
#'   whether it holds the pair at 0 or another number.
#' @name model-covariance
#' @keywords internal
NULL

#' @rdname model-covariance
#' @keywords internal
.covariance_record <- function(extract) {
  pairs <- if (S7::prop_exists(extract, "residual_cov")) extract@residual_cov$pairs
  if (startsWith(as.character(extract@source_package)[1L], "stats") %in% TRUE || !is.data.frame(pairs) ||
      nrow(pairs) != choose(length(extract@mediators), 2)) {
    return(NULL)
  }
  i <- match(pairs$m1, extract@mediators)
  j <- match(pairs$m2, extract@mediators)
  if (anyNA(c(i, j))) return(NULL)
  pairs$i <- i
  pairs$j <- j
  pairs$said <- pairs$stated %in% TRUE | pairs$status %in% c("estimated", "fixed")
  pairs$held <- pairs$said & pairs$status %in% c("zero", "fixed")
  pairs
}

#' @rdname model-covariance
#' @param pairs From `.covariance_record()`.
#' @keywords internal
.pair_lines <- function(pairs, zero = "") paste0(pairs$m1, " ~~ ", zero, pairs$m2)

#' @rdname model-covariance
#' @details `.partial_covariances_stop()` is the stop.
#' @keywords internal
.partial_covariances_stop <- function(extract) {
  pairs <- .covariance_record(extract)
  if (is.null(pairs) || !any(pairs$held) || all(pairs$said)) return(invisible(NULL))
  open <- pairs[!pairs$said, ]
  stop(structure(class = c("probmed_partial_covariances", "error", "condition"), list(message = paste0(
    "The model holds the residual covariance of some pairs of mediators at a value and does not mention others. Add a line for each: ",
    paste0("`", .pair_lines(open), "`", collapse = ", "), " to estimate it, or with `0*`, as in `", .pair_lines(open[1L, ], "0*"),
    "`, to hold it at 0."
  ), call = NULL)))
}

#' @rdname model-covariance
#' @details `.latent_covariance_stop()`: a latent variable that several mediators load on adds to their residual variances. The extract's
#'   residual SDs leave that part out, so P_med would be wrong. The record's `reason` names it.
#' @keywords internal
.latent_covariance_stop <- function(extract) {
  record <- .residual_params(extract)
  if (!is.null(record)) {
    tab <- record$table
    hit <- tab[tab$latent & (tab$lhs == tab$rhs), ]
    if (!NROW(hit)) return(invisible(NULL))
    # Of two mediators: a covariance of a mediator and the outcome is not identified beside the path.
    several <- tab[tab$latent & tab$lhs != tab$rhs & tab$rhs != extract@outcome, ]
    stop(structure(class = c("probmed_latent_covariance", "error", "condition"), list(message = paste0(
      "In this model latent variables add to the residual variance of ", paste0("`", hit$lhs, "`", collapse = ", "),
      ". The extract's residual SDs do not include that part, so P_med would be wrong. If a latent variable has no other role in the ",
      "model, leave it out", if (NROW(several)) {
        paste0(" and write the residual covariance instead, as in `", several$lhs[1L], " ~~ ", several$rhs[1L], "`")
      }, "."
    ), call = NULL)))
  }
  pairs <- if (S7::S7_inherits(extract, medfit::ParallelMediationData)) .covariance_record(extract)
  hit <- if (!is.null(pairs)) pairs[grepl("latent variables add", pairs$reason), ]
  if (!NROW(hit)) return(invisible(NULL))
  stop(structure(class = c("probmed_latent_covariance", "error", "condition"), list(message = paste0(
    "In this model latent variables add to the residual covariance of ", paste0("`", .pair_lines(hit), "`", collapse = ", "),
    ". The extract's residual SDs do not include them, so P_med would be wrong. If a latent variable has no other role in the model, ",
    "write the covariance of the mediators instead, as in `", .pair_lines(hit[1L, ]), "`."
  ), call = NULL)))
}

#' @rdname model-covariance
#' @param from_data From `.parallel_covariance()`.
#' @return `.model_covariance()`: `from_data`, or a list like it with `recorded = TRUE`: the correlation matrix `r` is the one of the
#'   record, and the draws use the covariance matrix of the fit, also for the covariances where medfit's record has their place
#'   (`.draw_recorded_variance()`). `source` is `"model"`, `"data"` or `"fitted"`.
#' @keywords internal
.model_covariance <- function(extract, from_data) {
  pairs <- .covariance_record(extract)
  if (is.null(pairs)) return(from_data)
  matrix_of <- function(values) {
    r <- diag(nrow = length(extract@mediators))
    r[cbind(pairs$i, pairs$j)] <- r[cbind(pairs$j, pairs$i)] <- values
    r
  }
  recorded <- function(values, source) {
    if (!all(is.finite(values))) {
      reason <- unique(pairs$reason[!is.finite(values)])
      reason <- reason[!is.na(reason) & nzchar(reason)]
      if (!length(reason)) reason <- "medfit's record has no correlation for some pairs"
      return(list(ok = FALSE, reason = paste(reason, collapse = "; "), r = NULL))
    }
    list(ok = TRUE, reason = NA_character_, r = .nearest_correlation(matrix_of(values)), recorded = TRUE, source = source,
         draw_matrix = "extract")
  }
  if (all(pairs$said)) {
    # Equal where the model restricts nothing, apart from the tolerance with which least squares reproduces the fit; then the
    # variances can be drawn. A larger difference shows covariances that the model ties to each other.
    same <- isTRUE(from_data$ok) && !any(pairs$held) && all(is.finite(pairs$correlation)) &&
      max(abs(from_data$r - matrix_of(pairs$correlation))) < 0.01
    return(if (same) from_data else recorded(pairs$correlation, "model"))
  }
  # Too few degrees of freedom, or residuals that are only rounding error: no correlation to use.
  if (isTRUE(from_data$ok) || isTRUE(from_data$undefined)) return(from_data)
  if (all(is.finite(pairs$sample_correlation))) recorded(pairs$sample_correlation, "data") else recorded(pairs$correlation, "fitted")
}

#' @rdname model-covariance
#' @details `.observed_correlation()` checks the pairs stated as 0. It needs the mediators' predictors in the data only, not a fit that
#'   least squares reproduces: constraints, weights and another estimator move the fit, and standardization changes its units.
#' @return `.observed_correlation()`: a list with `r` and `shared` of `.mediator_correlation()`, or the `reason` why not.
#' @keywords internal
.observed_correlation <- function(extract, from_data) {
  if (isTRUE(from_data$ok)) return(from_data[c("r", "shared")])
  no <- function(reason) list(r = NULL, reason = reason)
  data <- extract@data
  if (is.null(data)) return(no("the extract has no data"))
  pairs <- .covariance_record(extract)
  if (is.null(pairs)) return(no(from_data$reason))
  if (!all(is.finite(pairs$sample_correlation))) return(no("the fit has no sample correlation, as with missing values"))
  out <- tryCatch(suppressWarnings({
    forms <- lapply(seq_along(extract@mediators), function(j) {
      .label_formula(setdiff(extract@mediator_predictors[[j]], "(Intercept)"), extract@mediators[j], data)
    })
    used <- intersect(unique(c(unlist(lapply(forms, all.vars)), extract@outcome, extract@outcome_predictors)), names(data))
    data <- data[stats::complete.cases(data[used]), , drop = FALSE]
    .mediator_correlation(lapply(forms, function(f) .fit_design(stats::lm(f, data))))
  }), error = function(e) NULL)
  if (is.null(out)) return(no("the mediator models could not be rebuilt from the data"))
  if (!all(is.finite(out$r))) return(no("too few residual degrees of freedom"))
  out[c("r", "shared")]
}

#' @rdname model-covariance
#' @details `.zero_test()` tests all zeros together: the sum of `T r^2` against a chi-square distribution with one degree of freedom for
#'   each pair, where `T` is the number of residual degrees of freedom that the two models share. It rejected true zeros in 3.4% to
#'   5.5% of simulated data sets with 20 to 300 rows; the likelihood-ratio test in up to 13%.
#' @param observed From `.observed_correlation()`.
#' @param at Two-column matrix: the positions of the pairs.
#' @keywords internal
.zero_test <- function(observed, at) {
  stats::pchisq(sum(observed$shared[at] * observed$r[at]^2), nrow(at), lower.tail = FALSE)
}

#' @rdname model-covariance
#' @details `.ordinary_errors()`: does medfit's record name ordinary standard errors, those that follow from the model? `NA` without a
#'   record. Sampling weights and clusters come with robust ones in lavaan. `lm()` and `glm()` fits have `"n - p"` or `"model-based"`;
#'   the other labels there are `"HC3"` and `"custom vcov_fun"`.
#' @keywords internal
.ordinary_errors <- function(extract) {
  label <- if (S7::prop_exists(extract, "residual_cov")) extract@residual_cov$se_label
  if (is.null(label)) NA else label %in% c("n - p", "model-based") || grepl("^se = \"(standard|model)\"", label)
}

#' @rdname model-covariance
#' @details `.standardized_parallel()` recognizes a standardized lavaan extract with several mediators. medfit's record (`residual_params`) says it. Without it: `residual_cov`
#'   keeps `covariance` in the units of the data while the residual SDs are standardized: an exact sign. When no pair has a
#'   correlation, the `a` paths and the mediators' residual SDs must be five times closer to least squares on the standardized columns
#'   than on the columns, and more than 1% away from the latter. What neither shows counts as raw, as with columns that
#'   have an SD of about 1.
#' @return `.standardized_parallel()`: `TRUE` or `FALSE`.
#' @keywords internal
.standardized_parallel <- function(extract) {
  record <- .residual_params(extract)
  if (!is.null(record)) return(record$standardized)
  pairs <- .covariance_record(extract)
  some <- if (!is.null(pairs)) pairs[is.finite(pairs$correlation) & pairs$correlation != 0 & is.finite(pairs$covariance), ]
  if (NROW(some)) {
    sm <- extract@sigma_mediators
    return(any(abs(some$covariance / (sm[some$i] * sm[some$j]) / some$correlation - 1) > 1e-6))
  }
  data <- extract@data
  if (is.null(data)) return(FALSE)
  # The mediator equations only: lavaan standardizes the outcome by the SD that the model implies, which a 0 between correlated
  # mediators changes.
  units <- tryCatch(.with_preserved_rng(suppressWarnings(vapply(seq_along(extract@mediators), function(j) {
    fit <- stats::lm(.label_formula(setdiff(extract@mediator_predictors[[j]], "(Intercept)"), extract@mediators[j], data), data)
    sd_n <- function(v) sqrt(mean((v - mean(v))^2))
    a <- stats::coef(fit)[[extract@treatment]]
    s <- sd_n(stats::resid(fit))
    y <- sd_n(stats::model.response(fit$model))
    c(a, s, a * sd_n(stats::model.matrix(fit)[, extract@treatment]) / y, s / y)
  }, numeric(4)))), error = function(e) NULL)
  if (is.null(units) || !all(is.finite(units))) return(FALSE)
  given <- rbind(extract@a_paths, extract@sigma_mediators)
  # The paths of the columns to the last digits: raw, even with residual SDs that the model fixes. Columns that share one SD, such as
  # T scores, have the same paths on both scales, and then the residual SDs must be the standardized ones.
  if (max(abs(given[1L, ] - units[1L, ])) <= 1e-6 * max(abs(units[1L, ]))) {
    return(max(abs(given[2L, ] - units[2L, ])) > 0.01 * max(units[2L, ]) && max(abs(given - units[3:4, ])) <= 1e-4)
  }
  off <- function(rows) max(abs(given - units[rows, ])) / max(abs(units[rows, ]))
  off(1:2) > 0.01 && off(3:4) < off(1:2) / 5
}
