#' Sensitivity Result for an Indirect-to-Total Ratio
#'
#' @description
#' S7 result for the sensitivity of an indirect-to-total effect ratio to an
#' additive bias in its numerator. It stores the original ratio, the ratio on
#' the bias grid, and the bias needed to make the indirect effect zero or to
#' reach a specified ratio threshold.
#'
#' @param p_med Numeric: the point estimate `indirect / total` (b = 0).
#' @param indirect Numeric: the indirect (mediated) component, the numerator.
#' @param total Numeric: the total effect, the denominator.
#' @param bias_grid Numeric: the grid of numerator biases `b` evaluated.
#' @param p_med_bias Numeric: ratio at each `b`, i.e. `(indirect + b)/total`.
#' @param tipping_indirect Numeric: bias `b` at which `indirect + b = 0`
#'   (the indirect effect vanishes).
#' @param tipping_threshold Numeric: bias `b` at which the ratio hits
#'   `threshold`; `NA` if not requested.
#' @param threshold Numeric: the ratio target used for `tipping_threshold`
#'   (`NA` if not requested).
#' @param evalue Numeric: optional E-value summary (length-2: estimate and CI
#'   bound) from the \pkg{EValue} package; `numeric(0)` if not computed.
#' @param scale Character: label of the ratio scale (e.g. `"Delta"`,
#'   `"incremental"`); free text supplied by the caller.
#' @param call Call: the originating call.
#'
#' @seealso [pmed_sensitivity()]
#' @export
PmedSensitivity <- S7::new_class(
  "PmedSensitivity", package = "probmed",
  properties = list(
    p_med = S7::class_numeric,
    indirect = S7::class_numeric,
    total = S7::class_numeric,
    bias_grid = S7::class_numeric,
    p_med_bias = S7::class_numeric,
    tipping_indirect = S7::class_numeric,
    tipping_threshold = S7::new_property(class = S7::class_numeric, default = NA_real_),
    threshold = S7::new_property(class = S7::class_numeric, default = NA_real_),
    evalue = S7::new_property(class = S7::class_numeric, default = numeric(0)),
    scale = S7::new_property(class = S7::class_character, default = NA_character_),
    call = S7::new_property(class = S7::class_any, default = NULL)
  ),
  validator = function(self) {
    if (length(self@total) && abs(self@total) < 1e-12) {
      return("total (denominator) is ~0: P_med is undefined.")
    }
    if (length(self@bias_grid) != length(self@p_med_bias)) {
      return("bias_grid and p_med_bias must have equal length.")
    }
    NULL
  }
)

#' Extract `(indirect, total)` from a `P_med`-family result.
#'
#' Internal generic so each paper's result class can plug in. The default
#' handles any list / object exposing `indirect`+`total` (or `IIE`+`OE`)
#' components. Returns a length-2 numeric `c(indirect, total)`.
#' @noRd
.pmed_components <- function(object) {
  if (S7::S7_inherits(object, PmedResult)) {
    stop("`pmed_sensitivity()` works on an indirect-to-total ratio, not on a ",
         "`PmedResult`. For the probability P_med, use ",
         "`pmed_probability_sensitivity()`. For a ratio, pass `indirect=` and ",
         "`total=`.", call. = FALSE)
  }
  ## Generic S4/S7 with IIE/OE or indirect/total properties.
  get_one <- function(obj, names) {
    for (nm in names) {
      val <- tryCatch(methods::slot(obj, nm), error = function(e) NULL)
      if (is.null(val)) val <- tryCatch(obj[[nm]], error = function(e) NULL)
      if (!is.null(val)) return(as.numeric(val)[1])
    }
    NULL
  }
  ind <- get_one(object, c("indirect", "IIE", "iie", "nie", "NIE"))
  tot <- get_one(object, c("total", "OE", "oe", "te", "TE"))
  if (is.null(ind) || is.null(tot)) {
    stop("Cannot extract indirect/total components. Pass `indirect=` and `total=` ",
         "directly, or supply an object exposing them.", call. = FALSE)
  }
  c(indirect = ind, total = tot)
}

#' Additive Bias Sensitivity for an Indirect-to-Total Ratio
#'
#' @description
#' For a mean-based proportion mediated, this function adds a specified bias
#' `b` to the indirect effect while holding the total effect fixed. It reports
#' `(indirect + b) / total` over the bias grid and the bias needed to make the
#' indirect effect zero or bring the ratio to a user-specified threshold.
#'
#' @details
#' The additive bias model applies to a mean-based indirect-to-total ratio
#' supplied as components. Bias `b` is an additive shift in numerator units.
#' It does not specify a confounding model.
#' `tipping_indirect` is the bias that brings the indirect effect to zero.
#' `tipping_threshold` is the bias that brings the ratio to `threshold`.
#' For an indirect effect of 0.30 and a total effect of 0.50, the biases
#' are -0.30 for a zero indirect effect and -0.05 for a ratio of 0.50.
#'
#' To explore unmeasured mediator-outcome confounding for the tie-adjusted
#' probability from [pmed()], use [pmed_probability_sensitivity()] with
#' `method = "residual_correlation"`. A crossing there gives the unitless
#' residual correlation `rho` at which the probability reaches its target.
#' See [probmed-sensitivity].
#'
#' The optional E-value summary (`evalue = TRUE`) applies only when `indirect` is a
#' log risk ratio: pass log risk ratios and `scale = "log_rr"`. A mean difference has
#' no E-value, because the figure changes with the measurement units, so the call
#' stops otherwise. It needs the \pkg{EValue} package (Suggests).
#'
#' @param object An object exposing indirect and total effect components. Ignored if both `indirect` and `total`
#'   are supplied directly.
#' @param indirect,total Numeric: supply the components directly instead of (or
#'   to override) extraction from `object`.
#' @param bias_grid Numeric: numerator biases `b` to evaluate. Default spans
#'   `+/- |indirect|` on an 11-point grid.
#' @param threshold Numeric or `NA`: a ratio value whose tipping bias to
#'   report (e.g. `0` to ask "how much bias makes the share vanish"). Default
#'   `NA` (skip).
#' @param evalue Logical: also compute an \pkg{EValue} E-value summary if the
#'   package is installed (default `FALSE`). Requires log risk-ratio components
#'   and `scale = "log_rr"`.
#' @param se Numeric or `NA`: standard error of `indirect`, used only for the
#'   E-value CI bound when `evalue = TRUE`.
#' @param scale Character: label for the `P_med` scale (free text), except that
#'   `"log_rr"` declares log risk-ratio components, which `evalue = TRUE` requires.
#' @param ... Unused.
#'
#' @return A [PmedSensitivity] object.
#'
#' @examples
#' ## From mean-based effect components:
#' pmed_sensitivity(indirect = 0.30, total = 0.50, threshold = 0.50)
#'
#' @family sensitivity analyses
#' @export
pmed_sensitivity <- function(object = NULL, indirect = NULL, total = NULL,
                             bias_grid = NULL, threshold = NA_real_,
                             evalue = FALSE, se = NA_real_,
                             scale = NA_character_, ...) {
  if (is.null(indirect) || is.null(total)) {
    comp <- .pmed_components(object)
    if (is.null(indirect)) indirect <- unname(comp[["indirect"]])
    if (is.null(total))    total    <- unname(comp[["total"]])
  }
  indirect <- as.numeric(indirect)[1]
  total <- as.numeric(total)[1]
  if (!is.finite(total) || abs(total) < 1e-12) {
    stop("total (denominator) is ~0 or non-finite: the ratio is undefined.", call. = FALSE)
  }

  p_med <- indirect / total

  if (is.null(bias_grid)) {
    span <- max(abs(indirect), .Machine$double.eps)
    bias_grid <- seq(-span, span, length.out = 11L)
  }
  bias_grid <- as.numeric(bias_grid)
  p_med_bias <- (indirect + bias_grid) / total

  ## Tipping bias: indirect + b = 0  =>  b = -indirect.
  tipping_indirect <- -indirect

  ## Tipping bias for a P_med threshold:  (indirect + b)/total = thr
  ##   => b = thr * total - indirect.
  tipping_threshold <- NA_real_
  if (!is.na(threshold)) {
    tipping_threshold <- threshold * total - indirect
  }

  ev <- numeric(0)
  if (isTRUE(evalue)) {
    ## An E-value is defined for a risk ratio. A mean difference has no E-value: its figure
    ## changes when only the measurement units change (0.3/0.5 versus 30/50). Require the
    ## caller to declare a log risk-ratio indirect effect.
    if (!identical(tolower(gsub("[^A-Za-z0-9]", "", as.character(scale))), "logrr")) {
      stop("`evalue = TRUE` needs `indirect` on the log risk-ratio scale: pass log risk ratios ",
           "and `scale = \"log_rr\"`. A mean difference has no E-value, because its value ",
           "changes with the measurement units.", call. = FALSE)
    }
    if (!is.finite(indirect) || abs(indirect) > log(1e6)) {
      stop("`indirect` = ", format(indirect), " is not a plausible log risk ratio (exp() = ",
           format(exp(indirect), digits = 3), "). It looks like a mean difference; an E-value ",
           "needs a log risk ratio.", call. = FALSE)
    }
    if (abs(indirect) > log(1000)) {
      # Classed so a script can escalate it (`options(warn = 2)` or a handler): above RR 1000 a
      # mean difference mistaken for a log risk ratio is the more likely reading.
      warning(structure(
        class = c("probmed_large_risk_ratio", "warning", "condition"),
        list(message = paste0("`indirect` = ", format(indirect), " is a risk ratio of ",
                              format(exp(indirect), digits = 3), ". Check that it is a log ",
                              "risk ratio, not a mean difference; an E-value for a mean ",
                              "difference is meaningless."),
             call = NULL)
      ))
    }
    if (!requireNamespace("EValue", quietly = TRUE)) {
      warning("Package 'EValue' not installed; skipping E-value summary.",
              call. = FALSE)
    } else {
      est <- exp(indirect)
      lo <- if (is.finite(se)) exp(indirect - 1.96 * se) else NA
      hi <- if (is.finite(se)) exp(indirect + 1.96 * se) else NA
      tab <- tryCatch(
        EValue::evalues.RR(est = est, lo = lo, hi = hi),
        error = function(e) {
          warning("E-value calculation failed: ", conditionMessage(e), call. = FALSE)
          NULL
        })
      if (!is.null(tab)) {
        # The bound that matters is the interval limit closer to the null (RR = 1): the lower
        # limit for a harmful effect, the upper limit for a protective one.
        bound <- if (est >= 1) "lower" else "upper"
        ev <- c(point = unname(tab["E-values", "point"]), lower = unname(tab["E-values", bound]))
      }
    }
  }

  PmedSensitivity(
    p_med = p_med, indirect = indirect, total = total,
    bias_grid = bias_grid, p_med_bias = p_med_bias,
    tipping_indirect = tipping_indirect,
    tipping_threshold = tipping_threshold,
    threshold = as.numeric(threshold),
    evalue = ev, scale = as.character(scale),
    call = match.call()
  )
}

#' @export
S7::method(print, PmedSensitivity) <- function(x, ...) {
  lbl <- if (!is.na(x@scale)) paste0(" [", x@scale, "]") else ""
  cat("Indirect-to-total ratio: additive numerator-offset sensitivity", lbl, "\n", sep = "")
  cat("  ", .sens_header(x), "\n", sep = "")
  cat(sprintf("  Ratio = %.3f  (indirect=%.3f / total=%.3f)\n",
              x@p_med, x@indirect, x@total))
  cat(sprintf("  Tipping bias (indirect -> 0): b = %.3f\n", x@tipping_indirect))
  if (!is.na(x@tipping_threshold)) {
    cat(sprintf("  Tipping bias (ratio -> %.3f): b = %.3f\n",
                x@threshold, x@tipping_threshold))
  }
  rng <- range(x@p_med_bias)
  cat(sprintf("  Ratio over bias grid (b in numerator units) [%.3f, %.3f]: [%.3f, %.3f]\n",
              min(x@bias_grid), max(x@bias_grid), rng[1], rng[2]))
  if (length(x@evalue)) {
    cat(sprintf("  E-value for RR = exp(indirect) = %.3f (declared log_rr): point = %.3f",
                exp(x@indirect), x@evalue[["point"]]))
    if ("lower" %in% names(x@evalue) && is.finite(x@evalue[["lower"]])) {
      cat(sprintf(", CI bound = %.3f", x@evalue[["lower"]]))
    }
    cat("\n")
  }
  invisible(x)
}
