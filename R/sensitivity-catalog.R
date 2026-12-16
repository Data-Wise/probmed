# Sensitivity catalog: one table that says, for every sensitivity analysis, what it
# varies, what it holds, which estimand it targets, which parameter it uses and what
# kind of evidence it gives. The spec lives in the research repository.
#
# Keys are mechanism names, never bare assumption numbers: the numbers are
# paper-scoped and collide (the gauge paper's A4 is "no exposure-induced M-Y
# confounding", pmed.qmd's A4 is positivity). Numbers appear only as display
# aliases in the crosswalk. Nothing is stored on a result: the row is looked up
# from the result's class and its `@method`.
#
# The computation fields of an existing id (estimand, relaxes, held, parameter,
# domain, null_value) are frozen: a changed computation gets a new id. The test
# file tests/testthat/_sens_ids.txt guards this.

#' Mechanisms a sensitivity analysis can vary or hold
#' @keywords internal
#' @noRd
.sens_vocab <- function() {
  data.frame(
    mechanism = c("residual_correlation", "cross_world_mediator",
                  "cross_world_outcome", "unmodeled_offset", "positivity",
                  "measurement", "parametric"),
    definition = c(
      "Unmeasured mediator-outcome confounding indexed by residual correlation",
      "Dependence between the two potential mediators M(1) and M(0) given covariates",
      "Dependence between the two cross-world outcome errors given the mediators",
      "An additive offset on the numerator of a ratio; no explicit confounding model",
      "Overlap of the treatment arms (and of mediator support) given covariates",
      "Misclassification or measurement error in the exposure or the mediator",
      "Functional-form or distributional model assumptions (Gaussian, additive, no interaction)"
    ),
    stringsAsFactors = FALSE
  )
}

#' Related assumption labels in display order, bundled without source files
#' @keywords internal
#' @noRd
.sens_crosswalk <- function() {
  data.frame(
    mechanism = c("residual_correlation", "residual_correlation",
                  "cross_world_mediator", "cross_world_outcome", "positivity"),
    source = "pmed.qmd", # manuscript file the anchors are checked against
    source_name = "P_med paper", # what users see
    label = c("A1(ii)", "A2", "A5(i)", "A5(ii)", "A4"),
    anchor = c("asm-a1", "asm-a2", "asm-a5", "asm-a5", "asm-a4"),
    revised = "2026-12-13",
    stringsAsFactors = FALSE
  )
}

#' Display text for an estimand key
#' @keywords internal
#' @noRd
.sens_estimand_label <- function(key) {
  lab <- c(pmed_def1 = "P_med (Definition 1)",
           ratio_share = "indirect/total ratio",
           nie_nde = "NIE and NDE")
  out <- unname(lab[key])
  ifelse(is.na(out), key, out)
}

#' The catalog table (internal)
#' @keywords internal
#' @noRd
.sens_catalog <- function() {
  row <- function(id, fun, method = NA_character_, package = "probmed",
                  status = "available", estimand = NA_character_,
                  applies_to = NA_character_, relaxes = NA_character_,
                  held = NA_character_, parameter = NA_character_,
                  domain = NA_character_, null_value = NA_character_,
                  null_returns = NA_character_, outputs = NA_character_,
                  evidence_kind = "scenario", offset_model = FALSE) {
    data.frame(id = id, fun = fun, method = method, package = package,
               status = status, estimand = estimand, applies_to = applies_to,
               relaxes = relaxes, held = held, parameter = parameter,
               domain = domain, null_value = null_value,
               null_returns = null_returns, outputs = outputs,
               evidence_kind = evidence_kind, offset_model = offset_model,
               stringsAsFactors = FALSE)
  }
  rbind(
    row("pmed_sensitivity", "pmed_sensitivity", estimand = "ratio_share",
        applies_to = "mean_ratio", relaxes = "unmodeled_offset",
        parameter = "b", domain = "real (numerator units)", null_value = "0",
        null_returns = "ratio", outputs = "tipping;trace;evalue",
        offset_model = TRUE),
    row("pmed_probability_sensitivity:residual_correlation",
        "pmed_probability_sensitivity", "residual_correlation",
        estimand = "pmed_def1", applies_to = "pmed",
        relaxes = "residual_correlation",
        held = "cross_world_mediator;cross_world_outcome",
        parameter = "rho", domain = "(-1, 1)", null_value = "0",
        null_returns = "plug_in_pmed", outputs = "tipping;trace;range"),
    row("pmed_probability_sensitivity:gaussian_cross_world",
        "pmed_probability_sensitivity", "gaussian_cross_world",
        estimand = "pmed_def1", applies_to = "pmed",
        relaxes = "cross_world_mediator;cross_world_outcome",
        held = "residual_correlation", parameter = "rho_m;rho_y",
        domain = "[-1, 1]^2", null_value = "0;0",
        null_returns = "plug_in_pmed", outputs = "tipping;trace;range;class_a_range"),
    row("medrobust::bound_ne", "bound_ne", package = "medrobust",
        status = "external", estimand = "nie_nde", relaxes = "measurement",
        parameter = "sn0;sp0;psi_sn;psi_sp",
        domain = "[0, 1];[0, 1];(0, Inf);(0, Inf)",
        outputs = "bounds;falsification", evidence_kind = "bounds")
  )
}

#' Catalog of Sensitivity Analyses
#'
#' @description
#' A table of the sensitivity analyses of the mediationverse, one row each, that
#' says what the analysis **varies** (`relaxes`), what it **holds** (`held`), which
#' estimand it targets, which parameter and domain it uses, what it returns at the
#' null value, and what kind of evidence it gives (`evidence_kind`). Use it to
#' find the analysis for a mechanism or an estimand. Analyses in other packages appear with
#' `status = "external"`.
#'
#' Use `relaxes = "residual_correlation"` to find the analysis of unmeasured
#' mediator-outcome confounding. Its parameter `rho` is the correlation between
#' the unobserved structural errors in the mediator and outcome equations.
#' The analyst supplies scenarios for `rho`. See [pmed_probability_sensitivity()].
#'
#' Mechanism keys are names such as `residual_correlation` and
#' `cross_world_outcome`, not assumption numbers: the numbers belong to a paper and
#' collide across papers (see [sensitivity_info()] for the display aliases).
#'
#' @param relaxes `NULL` or one mechanism key: keep the rows that vary it.
#' @param estimand `NULL` or one estimand key (for example `"pmed_def1"`).
#'
#' @return A data frame, one row per analysis, with columns `id`, `fun`,
#'   `method`, `package`, `status` (`"available"` or
#'   `"external"`), `estimand`, `applies_to` (the estimand generics it covers),
#'   `relaxes`, `held` (`;`-separated mechanism keys), `parameter`, `domain`,
#'   `null_value`, `null_returns`, `outputs` (including `class_a_range` for
#'   `gaussian_cross_world`), `evidence_kind` (`"scenario"` or
#'   `"bounds"`) and `offset_model` (`TRUE` when the analysis is an additive offset
#'   with no explicit confounding model). The result also carries the class
#'   `probmed_sensitivity_catalog`, which only changes how the full table prints;
#'   it is still a data frame.
#'
#' @seealso [sensitivity_info()], [probmed-sensitivity]
#' @family sensitivity analyses
#'
#' @examples
#' sensitivity_catalog()
#' # Which analysis varies the cross-world outcome coupling?
#' sensitivity_catalog(relaxes = "cross_world_outcome")
#' @export
sensitivity_catalog <- function(relaxes = NULL, estimand = NULL) {
  one <- function(x, nm) {
    if (!is.null(x) && !(is.character(x) && length(x) == 1L && !is.na(x))) {
      stop("`", nm, "` must be NULL or a single string.", call. = FALSE)
    }
  }
  one(relaxes, "relaxes")
  one(estimand, "estimand")
  cat <- .sens_catalog()
  # An unknown key returns zero rows, as before, and says which keys exist.
  if (!is.null(relaxes) && !(relaxes %in% .sens_vocab()$mechanism)) {
    message("No sensitivity analysis varies `", relaxes, "`. Mechanism keys: ",
            paste(.sens_vocab()$mechanism, collapse = ", "), ".")
  }
  if (!is.null(estimand) && !(estimand %in% cat$estimand)) {
    message("No sensitivity analysis targets `", estimand, "`. Estimand keys: ",
            paste(unique(stats::na.omit(cat$estimand)), collapse = ", "), ".")
  }
  keep <- rep(TRUE, nrow(cat))
  if (!is.null(relaxes)) {
    keep <- keep & vapply(strsplit(cat$relaxes, ";", fixed = TRUE),
                          function(v) relaxes %in% v, logical(1))
  }
  if (!is.null(estimand)) keep <- keep & (cat$estimand %in% estimand)
  out <- cat[keep, , drop = FALSE]
  rownames(out) <- NULL
  class(out) <- c("probmed_sensitivity_catalog", class(out))
  out
}

#' Print the sensitivity catalog compactly
#'
#' The catalog has 16 columns, which wrap badly in a console. The print method
#' shows the columns that identify an analysis; the object is still a data frame
#' with every column.
#' @param x A [sensitivity_catalog()] result.
#' @param ... Unused.
#' @keywords internal
#' @noRd
#' @export
print.probmed_sensitivity_catalog <- function(x, ...) {
  # Compact view only for the full catalog; a column or row subset prints as chosen.
  if (!identical(names(x), names(.sens_catalog()))) return(NextMethod())
  cols <- intersect(c("id", "estimand", "relaxes", "parameter", "status"), names(x))
  plain <- as.data.frame(x)
  print(plain[, cols, drop = FALSE], row.names = FALSE, right = FALSE)
  cat("Showing ", length(cols), " of ", ncol(plain), " columns; use as.data.frame(x) ",
      "or names(x) for all of them.\n", sep = "")
  invisible(x)
}

#' The catalog id of a sensitivity result, from its class (and `@method`)
#' @keywords internal
#' @noRd
.sens_id <- function(x) {
  if (S7::S7_inherits(x, PmedProbabilitySensitivity)) {
    return(paste0("pmed_probability_sensitivity:", x@method))
  }
  if (S7::S7_inherits(x, PmedSensitivity)) return("pmed_sensitivity")
  stop("`x` carries no sensitivity metadata: it is not a probmed sensitivity result.", call. = FALSE)
}

#' Display text of a `;`-separated mechanism list with paper-scoped aliases
#' @keywords internal
#' @noRd
.sens_display <- function(keys, refs = .sens_crosswalk()) {
  if (is.na(keys)) return(NA_character_)
  parts <- strsplit(keys, ";", fixed = TRUE)[[1L]]
  refs$shown <- trimws(if (is.null(refs$source_name)) refs$source else refs$source_name)
  refs$label <- trimws(refs$label)
  valid <- nzchar(refs$shown, keepNA = TRUE) & nzchar(refs$label, keepNA = TRUE)
  paste(vapply(parts, function(k) {
    i <- which(valid & refs$mechanism == k)
    if (!length(i)) return(k)
    pairs <- unique(refs[i, c("shown", "label"), drop = FALSE])
    labels <- paste(pairs$shown, pairs$label)
    if (anyDuplicated(labels)) labels <- paste(pairs$shown, pairs$label, sep = ": ")
    paste0(k, " (", paste(labels, collapse = ", "), ")")
  }, character(1)), collapse = ", ")
}

#' Describe a Sensitivity Result
#'
#' @description
#' Returns one catalog row for the result. The display columns list each
#' distinct source and label once per mechanism, in catalog order. The
#' labels are bundled with the package. Mechanisms without labels display
#' their key alone. Use the original keys for filtering.
#'
#' For `residual_correlation`, A1(ii) concerns mediator-outcome exchangeability
#' within treatment arms and A2 concerns cross-world independence. These are
#' related assumptions. The analysis varies one parameter, `rho`, to explore
#' unmeasured mediator-outcome confounding.
#'
#' @param x A [PmedSensitivity] or a [PmedProbabilitySensitivity].
#'
#' @return A one-row data frame with the columns of [sensitivity_catalog()] plus
#'   `estimand_label`, `relaxes_display` and `held_display`. An error, never a
#'   guess, if `x` is not a sensitivity result.
#'
#' @seealso [sensitivity_catalog()]
#' @family sensitivity analyses
#'
#' @examples
#' sensitivity_info(pmed_sensitivity(indirect = 0.3, total = 0.5))
#' @export
sensitivity_info <- function(x) {
  id <- .sens_id(x)
  cat <- .sens_catalog()
  row <- cat[cat$id == id, , drop = FALSE]
  if (nrow(row) != 1L) {
    stop("The catalog has no row for `", id, "`.", call. = FALSE)
  }
  row$estimand_label <- .sens_estimand_label(row$estimand)
  row$relaxes_display <- .sens_display(row$relaxes)
  row$held_display <- .sens_display(row$held)
  rownames(row) <- NULL
  row
}

#' One header line for print methods, from the catalog row
#' @keywords internal
#' @noRd
.sens_header <- function(x) {
  i <- sensitivity_info(x)
  rel <- i$relaxes_display
  if (isTRUE(i$offset_model)) rel <- paste0(rel, "; no explicit confounding model")
  held <- if (is.na(i$held_display)) "" else paste0(" | Held at evaluation: ", i$held_display)
  paste0("Estimand: ", i$estimand_label, " | Relaxes: ", rel, held)
}

#' Sensitivity Analyses in probmed
#'
#' @description
#' probmed has several sensitivity analyses. They answer different questions, so
#' tell them apart by what they **vary**, what they **hold**, which **estimand**
#' they target and what kind of **evidence** they give. [sensitivity_catalog()]
#' lists them; [sensitivity_info()] describes the one that produced a result.
#'
#' | Function | Estimand | Varies | Parameter |
#' |---|---|---|---|
#' | [pmed_sensitivity()] | indirect/total ratio | additive numerator offset | `b` |
#' | [pmed_probability_sensitivity()] `"residual_correlation"` | P_med |unmeasured mediator-outcome confounding| `rho` |
#' | [pmed_probability_sensitivity()] `"gaussian_cross_world"` | P_med | cross-world couplings | `rho_m`, `rho_y` |
#'
#' The package medrobust bounds effects under
#' differential misclassification (a different mechanism and a different kind of
#' evidence: bounds, not scenarios).
#'
#' @section Reading thresholds:
#' [pmed_sensitivity()] reports additive bias `b` in numerator units.
#' `tipping_indirect` brings the indirect effect to zero. `tipping_threshold`
#' brings the indirect-to-total ratio to the requested ratio target.
#'
#' For [pmed_probability_sensitivity()], `threshold` targets the tie-adjusted
#' probability for the chosen outcome order (default target 0.5). The
#' residual correlation `rho` indexes unmeasured mediator-outcome confounding.
#' A crossing gives the unitless correlation at which the probability reaches
#' the target. The Gaussian cross-world method instead reports pairs of
#' correlations that reach the target for the supplied `rho_m` values, if any.
#'
#' @section Probability ranges:
#' For `gaussian_cross_world`, `range_evaluated` covers the evaluated grid,
#' `range_attainable` covers the Gaussian dependence family and
#' `range_class_a` covers class A. Crossings refer to the Gaussian family only.
#' These ranges describe sensitivity to assumptions, without sampling uncertainty.
#'
#' @section Assumption labels:
#' [sensitivity_info()] displays related assumption labels with their sources.
#' A label can mean different things in different sources. Filter the catalog
#' by mechanism key even when several labels apply.
#'
#' @name probmed-sensitivity
#' @aliases probmed-sensitivity
#' @family sensitivity analyses
#' @seealso [sensitivity_catalog()], [sensitivity_info()]
NULL
