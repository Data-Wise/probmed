#' S3 Class Wrappers for S7
#'
#' @description
#' S7 wrappers for S3 classes used in method dispatch
#'
#' @format An internal S7 wrapper for the \code{lm} class.
#' @keywords internal
lm_class <- S7::new_S3_class("lm")

#' @keywords internal
glm_class <- S7::new_S3_class("glm")

#' @keywords internal
lavaan_class <- S7::new_S3_class("lavaan") # Placeholder if needed, but we use dynamic S4

#' @keywords internal
mediate_class <- S7::new_S3_class("mediate")


# NOTE: MediationExtract has been replaced by medfit::MediationData
# probmed now depends on medfit for the core mediation data structure.
# This allows sharing infrastructure across the mediationverse ecosystem.

#' P_med Result Class
#'
#' @description
#' S7 class for P_med computation results.
#'
#' @param estimate Numeric: P_med point estimate
#' @param ci_lower Numeric: lower bound of confidence interval
#' @param ci_upper Numeric: upper bound of confidence interval
#' @param ci_level Numeric: confidence level (e.g., 0.95)
#' @param method Character: inference method used
#' @param n_boot Integer: number of bootstrap samples (NA if not bootstrap)
#' @param boot_estimates Numeric vector: bootstrap distribution (empty if not bootstrap)
#' @param ie_estimate Numeric: coefficient product `a * b` on the fitted models' scales.
#'   In additive linear models the indirect effect for the specified contrast
#'   is `a * b` times `(x_value - x_ref)`. With nonlinear links the product generally
#'   differs from the natural indirect effect on the response scale.
#' @param ie_ci_lower Numeric: lower bound of the product's confidence interval
#' @param ie_ci_upper Numeric: upper bound of the product's confidence interval
#' @param ie_boot_estimates Numeric vector: bootstrap distribution of the coefficient product
#' @param x_ref Numeric: reference treatment value
#' @param x_value Numeric: treatment value for contrast
#' @param source_extract medfit::MediationData or medfit::ParallelMediationData object: source of the estimates
#' @param converged Logical: did computation converge
#' @param diagnostics List: method-specific numerical interval diagnostics and
#'   the outcome of the refit check of [pmed()]: `refit_verified` (`TRUE`, or
#'   `NA` when the check could not run), `refit_reason`, `refit_vcov_agrees` and
#'   `refit_recorded` (`TRUE` when medfit recorded no offset and no weights other than 1).
#'   `evaluator` says how P_med was computed, `"exact"` or `"simulate"`, and, except for `"mbco"`
#'   and several mediators, `n_sim` is the number of simulated pairs (`NA` when exact).
#'   Results saved by versions before 0.9.0 have no `evaluator`; theirs were simulated, except for
#'   `"mbco"` and several mediators. For the parametric bootstrap with one mediator, `residual_sd` says for each Gaussian
#'   equation, `m` and `y`, whether its residual SD was `"drawn"` or `"fixed"` (since 0.13.0). With several mediators,
#'   `diagnostics$parallel` says how the residual correlation of the mediators was used: `residual_covariance` is `"data"`,
#'   `"model"` (the covariances of a lavaan or `medfit::fit_sem()` model), `"stated_zero"` (the model states a 0 for every pair) or
#'   `"independent"` (for `"mbco"` without stated zeros; else with the `reason` why the correlation is not available), and `draw_matrix`
#'   names the covariance matrix the default method drew from. `unstated_pairs` are the pairs that the model does not mention,
#'   `zero_pairs` those it holds at 0, and `zero_test_p` is the p-value of the test that compares these with the data.
#' @param call Call object: original function call
#' @param nie_estimate Numeric: natural indirect effect on the response scale,
#'   `E[Y(x, M(x))] - E[Y(x, M(x*))]`, for the contrast `x_value` against `x_ref`: a risk
#'   difference for a binary outcome, in the outcome's units for a Gaussian one. With an
#'   `X:M` term the outcome model holds the treatment at the level set by `outcome_treatment`.
#'   Results saved by versions before 0.8.0 do not have the `nie_*` properties.
#' @param nie_ci_lower,nie_ci_upper Numeric: bounds of its confidence interval; `NA` when no
#'   interval is reported. `diagnostics$nie` holds the `status` and, when a method that gives
#'   intervals reports none, the `reason`. The plug-in never has an interval: its status is `"none"`,
#'   with no reason. Parallel MBCO before 0.12.0 never reported one (GitHub #248). The article "Choosing a confidence
#'   interval" shows how often these intervals contain the true value in simulated data.
#' @param nie_boot_estimates Numeric vector: its bootstrap distribution, `NA` for a draw that is
#'   not valid (empty if not bootstrap)
#'
#' @export
PmedResult <- S7::new_class(
  "PmedResult",
  package = "probmed",
  properties = list(
    # Point estimate
    estimate = S7::class_numeric,

    # Confidence interval
    ci_lower = S7::class_numeric,
    ci_upper = S7::class_numeric,
    ci_level = S7::class_numeric,

    # Inference method
    method = S7::class_character,
    n_boot = S7::new_property(
      class = S7::class_integer,
      default = NA_integer_
    ),

    # Bootstrap distribution (if applicable)
    boot_estimates = S7::new_property(
      class = S7::class_numeric,
      default = numeric(0)
    ),

    # Coefficient product
    ie_estimate = S7::new_property(class = S7::class_numeric, default = NA_real_),
    ie_ci_lower = S7::new_property(class = S7::class_numeric, default = NA_real_),
    ie_ci_upper = S7::new_property(class = S7::class_numeric, default = NA_real_),
    ie_boot_estimates = S7::new_property(
      class = S7::class_numeric,
      default = numeric(0)
    ),

    # Treatment contrast
    x_ref = S7::class_numeric,
    x_value = S7::class_numeric,

    # Source information (medfit::MediationData object)
    source_extract = S7::class_any,

    # Computation details
    converged = S7::class_logical,
    diagnostics = S7::new_property(class = S7::class_list, default = list()),
    call = S7::new_property(class = S7::class_any, default = NULL),

    # Natural indirect effect; last, so that positional construction does not shift
    nie_estimate = S7::new_property(class = S7::class_numeric, default = NA_real_),
    nie_ci_lower = S7::new_property(class = S7::class_numeric, default = NA_real_),
    nie_ci_upper = S7::new_property(class = S7::class_numeric, default = NA_real_),
    nie_boot_estimates = S7::new_property(
      class = S7::class_numeric,
      default = numeric(0)
    )
  ),
  validator = function(self) {
    # An S7 validator returns the value of its LAST expression, so independent
    # if-blocks silently discard all but the final check's message. Accumulate
    # every hard-invalidity message and return them together. (`estimate`
    # outside [0,1] is a soft concern -- degenerate but not structurally
    # invalid -- so it stays a warning, not a validation error.)
    if (self@estimate < 0 || self@estimate > 1) {
      warning("P_med outside [0,1]. Check model specification.")
    }

    errors <- character(0)
    if (!is.na(self@ci_lower) && !is.na(self@ci_upper) &&
        self@ci_lower > self@ci_upper) {
      errors <- c(errors, "ci_lower must be <= ci_upper")
    }
    if (!is.na(self@ci_level) && (self@ci_level <= 0 || self@ci_level >= 1)) {
      errors <- c(errors, "ci_level must be in (0, 1)")
    }
    if (isTRUE(.nie(self, "nie_ci_lower") > .nie(self, "nie_ci_upper"))) {
      errors <- c(errors, "nie_ci_lower must be <= nie_ci_upper")
    }
    if (length(errors)) errors else NULL
  }
)
