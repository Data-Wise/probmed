# ==============================================================================
# Plots of pmed_probability_sensitivity(): what is drawn, as data; the conversion to
# medfit's plot class; and the older base-graphics drawing for a medfit without it.
# Spec: tasks/SPEC-sensitivity-plots-2026-12-27.md. The plot() and autoplot() methods are in
# sensitivity-probability.R, because they need the class defined there.
# ==============================================================================

.pps_plot_types <- c("trace", "contour", "range")

#' Complete rectangular grid of Method 2 scenarios for `contour`
#' @keywords internal
.pps_regular_grid <- function(sc) {
  xs <- sort(unique(sc$rho_m))
  ys <- sort(unique(sc$rho_y))
  n <- length(xs) * length(ys)
  ok <- length(xs) >= 2L && length(ys) >= 2L && nrow(sc) == n &&
    nrow(unique(sc[c("rho_m", "rho_y")])) == n
  if (!ok) {
    stop("`type = \"contour\"` needs a regular grid: every `rho_m` x `rho_y` ",
         "combination (at least two values each) must appear exactly once in ",
         "`scenarios`.", call. = FALSE)
  }
  z <- matrix(NA_real_, length(xs), length(ys))
  z[cbind(match(sc$rho_m, xs), match(sc$rho_y, ys))] <- sc$p_med
  list(x = xs, y = ys, z = z)
}

#' Padded y or x limits that never collapse to a point
#' @keywords internal
.pps_limits <- function(v) {
  r <- range(v, finite = TRUE)
  w <- diff(r)
  if (w < 1e-8) return(r + c(-0.05, 0.05))
  r + c(-0.05, 0.05) * w
}

# Title and subtitle of each method and type. "The two draws" are the mediator and outcome
# error of the two compared outcomes, beyond the covariates (see the help page of the plot).
.pps_titles <- list(
  residual_correlation = list(
    trace = c("P_med under unmeasured mediator-outcome confounding",
              "Varies the error correlation. Keeps assumption A5 (independent draws)."),
    range = c("Range of P_med under unmeasured confounding",
              "Varies the error correlation. Keeps assumption A5 (independent draws).")
  ),
  gaussian_cross_world = list(
    trace = c("P_med if the two draws are correlated",
              "Varies one correlation, the other is 0. Relaxes assumption A5."),
    contour = c("P_med if the two draws are correlated",
                "Varies both correlations. Relaxes assumption A5."),
    range = c("Range of P_med if the two draws are dependent",
              "Gaussian: correlated. Class A: any, with joint A2. Both relax A5.")
  )
)

#' Threshold line of the contour plot, cut at the border of the grid
#'
#' The level set is the straight line `u + w = v` with `u = 2 (b sM)^2 (1 - rho_m)`,
#' `w = 2 s^2 (1 - rho_y)` and `v = (a b Delta / z)^2`. The square loses the sign, so a line
#' exists only if `z` and `a b Delta` have the same sign; otherwise `v` belongs to the level
#' `1 - threshold`. The stored crossings have one point per `rho_m` of the grid, which is too
#' few for a steep line.
#'
#' @param x A [PmedProbabilitySensitivity] object of the cross-world method.
#' @param xlim,ylim Ranges of `rho_m` and `rho_y` in the grid.
#' @return A data frame `x`, `y`: two rows for a line, one if it meets the grid only in a
#'   corner, none otherwise.
#' @keywords internal
.pps_threshold_line <- function(x, xlim, ylim) {
  p <- x@diagnostics$params
  mu <- p$a * p$b * x@contrast$Delta
  z <- stats::qnorm(x@threshold)
  if (identical(x@outcome_order, "lower")) z <- -z
  none <- data.frame(x = numeric(), y = numeric())
  if (mu == 0 || z == 0 || sign(z) != sign(mu)) return(none)
  k_m <- 2 * (p$b * p$sM)^2
  k_y <- 2 * p$s^2
  v <- (mu / z)^2
  u <- k_m * (1 - rev(xlim))
  w <- k_y * (1 - rev(ylim))
  lo <- max(u[1], v - w[2])
  hi <- min(u[2], v - w[1])
  tol <- 1e-9 * max(v, u[2], w[2])
  if (!is.finite(v) || lo > hi + tol) return(none)
  ends <- c(hi, lo)
  line <- data.frame(x = pmin(pmax(1 - ends / k_m, xlim[1]), xlim[2]),
                     y = pmin(pmax(1 - (v - ends) / k_y, ylim[1]), ylim[2]))
  ## one corner: both ends agree in both correlations, whatever the sizes of k_m and k_y
  if (max(abs(diff(line$x)), abs(diff(line$y))) <= 1e-9) line[1L, ] else line
}

#' Color limits of the contour plot and the note that explains them
#'
#' With the default grid one corner has `P_med` 1 or 0. On the full scale 90% of the cells
#' would then look alike, so the scale follows the bulk of the values.
#'
#' @param z Matrix of `P_med`, all on one side of 0.5.
#' @param reference `P_med` at independence.
#' @return A list: `limits`, and `note` (empty for a zero effect).
#' @keywords internal
.pps_color_limits <- function(z, reference) {
  d <- abs(z - 0.5)
  if (all(d == 0)) return(list(limits = c(0.49, 0.51), note = character(0)))
  m <- max(2 * stats::quantile(d, 0.9, names = FALSE), abs(reference - 0.5))
  m <- max(min(m, max(d)), 0.01)
  above <- max(z) > 0.5
  end <- if (above) 0.5 + m else 0.5 - m
  note <- sprintf("P_med runs from %.3f to %.3f in the evaluated grid.", min(z), max(z))
  if (max(d) > m) note <- c(note, sprintf("Values beyond %.3f have the darkest color.", end))
  list(limits = sort(c(0.5, end)), note = note)
}

#' Plot specification: everything `plot()` draws, as data
#'
#' The drawing code only renders this list, so the tests can check the
#' threshold, ranges, curves and markers without inspecting pixels.
#' @keywords internal
.pps_plot_spec <- function(x, type = c("trace", "contour", "range")) {
  type <- .pps_choice(type, .pps_plot_types, "type")
  m1 <- identical(x@method, "residual_correlation")
  if (type == "contour" && m1) {
    stop("`type = \"contour\"` needs method = \"gaussian_cross_world\" ",
         "(two correlations).", call. = FALSE)
  }
  lower <- identical(x@outcome_order, "lower")
  prm <- x@diagnostics$params
  sc <- x@scenarios
  cr <- x@crossings
  levels <- list(threshold = x@threshold, neutral = 0.5,
                 reference = x@reference$closed_form)
  spec <- list(
    type = type,
    title = .pps_titles[[x@method]][[type]][1],
    subtitle = .pps_titles[[x@method]][[type]][2],
    footer = "Sensitivity range of a scenario analysis; no sampling uncertainty is shown.",
    levels = levels,
    labels = list(
      threshold = paste0(sprintf("threshold %.3f", x@threshold),
                         if (x@threshold == 0.5) " (no effect)"),
      neutral = "no effect (0.5)",
      reference = if (m1) "no confounding (rho = 0)" else "independence",
      crossing = "crossing"
    ),
    ylab = sprintf("P_med (%s outcome favorable)", x@outcome_order),
    notes = character(0)
  )
  if (isTRUE(x@diagnostics$identically_at_threshold)) {
    spec$notes <- c(spec$notes, sprintf("P equals %.3f over the whole domain.", x@threshold))
  } else if (!m1 && identical(x@diagnostics$level_set_status, "empty")) {
    spec$notes <- c(spec$notes,
                    sprintf("P_med = %.3f is not reached at any correlation.", x@threshold))
  }
  if (type == "trace") {
    if (m1) {
      spec$xlab <- "residual correlation rho"
      o <- order(sc$rho)
      spec$curves <- list(list(label = "P_med", x = sc$rho[o], y = sc$p_med[o]))
      spec$reference <- if (min(sc$rho) <= 0 && max(sc$rho) >= 0) {
        list(x = 0, y = levels$reference)
      }
      inside <- cr$in_grid
      spec$crossing_points <- data.frame(x = cr$rho[inside],
                                         y = rep(x@threshold, sum(inside)))
      if (any(!inside)) {
        outside <- paste(sprintf("%.3f", cr$rho[!inside]), collapse = ", ")
        spec$notes <- c(
          spec$notes,
          sprintf("Crossing at rho = %s is outside the plotted range.", outside)
        )
      }
      spec$xlim <- range(sc$rho)
    } else {
      xs <- c(seq(-1, 0, length.out = 101L), seq(0, 1, length.out = 101L)[-1L])
      spec$xlab <- "cross-world correlation (the other held at 0)"
      spec$curves <- list(
        list(label = "rho_m varies (rho_y = 0)", x = xs,
             y = .pps_m2_p(xs, 0, prm$a, prm$b, prm$sM, prm$s, x@contrast$Delta,
                           lower = lower)),
        list(label = "rho_y varies (rho_m = 0)", x = xs,
             y = .pps_m2_p(0, xs, prm$a, prm$b, prm$sM, prm$s, x@contrast$Delta,
                           lower = lower))
      )
      spec$reference <- list(x = 0, y = levels$reference)
      pts <- lapply(spec$curves, function(cv) {
        g <- cv$y - levels$threshold
        ## a curve that equals the threshold up to rounding does not cross it
        if (max(abs(g)) < 1e-12) return(data.frame(x = numeric(), y = numeric()))
        i <- which(g[-length(g)] * g[-1L] < 0)
        z <- which(g == 0)  # a crossing or touch that lands exactly on a sample
        x <- c(cv$x[i] + (cv$x[i + 1L] - cv$x[i]) * g[i] / (g[i] - g[i + 1L]), cv$x[z])
        data.frame(x = x, y = rep(levels$threshold, length(x)))
      })
      spec$crossing_points <- do.call(rbind, pts)
      spec$xlim <- c(-1, 1)
    }
    allv <- c(unlist(lapply(spec$curves, `[[`, "y")), levels$threshold, 0.5,
              levels$reference)
    spec$ylim <- .pps_limits(allv)
  } else if (type == "range") {
    spec$xlab <- "P_med"
    spec$ranges <- list(attainable = x@range_attainable, evaluated = x@range_evaluated)
    mk <- function(closed) if (isTRUE(closed)) 16L else 1L
    if (!m1 && length(x@range_class_a)) {
      spec$ranges$class_a <- x@range_class_a
      spec$notes <- if (x@range_class_a$log_width < log(5e-5)) {
        "Endpoints overlap at plot precision. Print the result for the interval widths."
      } else {
        "Open endpoints are unattained. The evaluated grid uses Gaussian dependence."
      }
    }
    spec$markers <- lapply(spec$ranges, function(r) {
      list(lower = mk(r$lower_closed), upper = mk(r$upper_closed))
    })
    spec$xlim <- if (m1) {
      .pps_limits(c(x@range_attainable$lower, x@range_attainable$upper,
                    x@range_evaluated$lower, x@range_evaluated$upper,
                    levels$threshold, 0.5, levels$reference))
    } else {
      c(0, 1)
    }
  } else {
    g <- .pps_regular_grid(sc)
    spec$x <- g$x
    spec$y <- g$y
    spec$z <- g$z
    spec$xlab <- "rho_m (potential mediators)"
    spec$ylab <- "rho_y (outcome errors)"
    spec$curve <- data.frame(rho_m = cr$rho_m, rho_y = cr$rho_y)
    spec$reference <- if (min(g$x) <= 0 && max(g$x) >= 0 && min(g$y) <= 0 && max(g$y) >= 0) {
      list(x = 0, y = 0)
    }
    spec$line <- .pps_threshold_line(x, range(g$x), range(g$y))
    if (!nrow(spec$line) && !length(spec$notes)) {
      spec$notes <- sprintf("The threshold %.3f is not reached in the evaluated grid.", x@threshold)
    }
    spec$colors <- .pps_color_limits(g$z, levels$reference)
  }
  spec
}

#' Row labels of the range plot, from the bottom up
#' @keywords internal
.pps_range_labels <- function(spec) {
  if (is.null(spec$ranges$class_a)) c("attainable", "evaluated") else c("Gaussian", "evaluated", "class A")
}

# --- medfit's plot class ------------------------------------------------------

#' medfit's plot class, or `NULL` if the loaded medfit has none
#'
#' Looked up at run time: medfit has it since 0.28.0, and CRAN's medfit does not.
#' @keywords internal
.pps_medfit_class <- function() {
  if (package_version(getNamespaceVersion("medfit")) < "0.28.0" ||
        !"SensitivityPlotData" %in% getNamespaceExports("medfit")) {
    return(NULL)
  }
  getExportedValue("medfit", "SensitivityPlotData")
}

#' Arguments of medfit's plot class for a plot specification
#' @param spec Result of `.pps_plot_spec()`.
#' @return A named list.
#' @keywords internal
.pps_medfit_args <- function(spec) {
  lv <- spec$levels
  lab <- spec$labels
  args <- list(title = spec$title, subtitle = spec$subtitle, xlab = spec$xlab,
               ylab = if (spec$type == "range") "" else spec$ylab,
               footer = spec$footer, notes = spec$notes)
  point <- function(x, y, role, label) {
    data.frame(x = x, y = y, role = rep(role, length(x)), label = rep(label, length(x)))
  }
  reference <- if (!is.null(spec$reference)) {
    point(spec$reference$x, spec$reference$y, "reference", lab$reference)
  }
  neutral <- lv$threshold != lv$neutral
  levels <- data.frame(
    axis = if (spec$type == "range") "x" else "y",
    value = c(lv$threshold, if (neutral) lv$neutral),
    role = c("threshold", if (neutral) "null"),
    label = c(lab$threshold, if (neutral) lab$neutral)
  )
  own <- switch(
    spec$type,
    trace = list(
      type = "curve",
      curves = do.call(rbind, lapply(spec$curves, function(cv) {
        data.frame(series = cv$label, x = cv$x, y = cv$y)
      })),
      references = levels,
      points = rbind(reference, point(spec$crossing_points$x, spec$crossing_points$y,
                                      "crossing", lab$crossing)),
      xlim = if (diff(spec$xlim) > 0) spec$xlim else numeric(0),
      ylim = spec$ylim
    ),
    range = list(
      type = "interval",
      intervals = do.call(rbind, lapply(unname(spec$ranges), function(r) {
        data.frame(r[c("lower", "upper", "lower_closed", "upper_closed")])
      })),
      references = rbind(levels, data.frame(axis = "x", value = lv$reference,
                                            role = "reference", label = lab$reference)),
      xlim = spec$xlim
    ),
    contour = {
      line <- spec$line
      whole <- nrow(line) == 2L
      list(
        type = "surface",
        surface = list(x = spec$x, y = spec$y, z = spec$z, midpoint = lv$neutral),
        curves = if (whole) {
          data.frame(series = lab$threshold, x = line$x, y = line$y, role = "threshold")
        },
        points = rbind(reference, if (!whole) point(line$x, line$y, "crossing", lab$threshold)),
        zlab = "P_med",
        xlim = range(spec$x), ylim = range(spec$y), zlim = spec$colors$limits
      )
    }
  )
  if (spec$type == "range") {
    own$intervals <- data.frame(label = .pps_range_labels(spec), own$intervals)
  }
  if (spec$type == "contour") args$notes <- c(args$notes, spec$colors$note)
  if (!NROW(own$points)) own$points <- NULL
  c(own, args)
}

#' The medfit object of a plot, or `NULL` if the older drawing is needed
#'
#' Only the call of medfit's class is guarded. A mistake in our own conversion, or an error
#' while drawing, must not end in the older drawing.
#' @param spec Result of `.pps_plot_spec()`.
#' @keywords internal
.pps_medfit_object <- function(spec) {
  class <- .pps_medfit_class()
  if (is.null(class)) return(NULL)
  args <- .pps_medfit_args(spec)
  tryCatch(do.call(class, args), error = function(e) {
    warning(warningCondition(
      paste0("medfit ", getNamespaceVersion("medfit"), " did not accept the plot data (",
             conditionMessage(e), "), so the older drawing is used. Please update probmed."),
      class = "probmed_warning_plot_fallback"
    ))
    NULL
  })
}

# --- older drawing, for a medfit without the class ----------------------------

#' Legend entries of the older drawing: only what is drawn
#' @keywords internal
.pps_legend_items <- function(spec) {
  lv <- spec$levels
  lab <- spec$labels
  item <- function(label, col, lty = NA_real_, lwd = NA_real_, pch = NA_real_) {
    data.frame(label = label, col = col, lty = lty, lwd = lwd, pch = pch)
  }
  trace <- spec$type == "trace"
  rbind(
    if (trace) {
      ## a curve with one value is drawn as a point
      single <- length(spec$curves[[1]]$x) == 1L
      item(vapply(spec$curves, `[[`, "", "label"), c("black", "steelblue")[seq_along(spec$curves)],
           if (single) NA_real_ else 1, if (single) NA_real_ else 2, if (single) 16 else NA_real_)
    },
    item(lab$threshold, "firebrick", 2, 2),
    if (lv$threshold != lv$neutral) item(lab$neutral, "gray50", 3, 1),
    if (!trace) item(lab$reference, "steelblue", 3, 1),
    if (trace && !is.null(spec$reference)) item(lab$reference, "black", pch = 23),
    if (trace && nrow(spec$crossing_points)) item(lab$crossing, "firebrick", pch = 19)
  )
}

#' Draw a plot specification with base graphics
#'
#' @return Invisibly, for the trace and range plots, a list: `outside` (whether the legend is
#'   outside the plot region), `legend` (its rectangle) and `usr`.
#' @keywords internal
.pps_draw <- function(spec) {
  lv <- spec$levels
  thr_col <- "firebrick"
  op <- graphics::par(mar = c(6.2, if (spec$type == "range") 6 else 4.4, 4.4, 1.2))
  on.exit(graphics::par(op), add = TRUE)
  graphics::plot.new()
  ## text shrinks to the width of the figure and is centered on it
  line_of_text <- function(text, side, line, cex, font = 1, col = "black") {
    if (!length(text) || !nzchar(text)) return(invisible(NULL))
    wide <- graphics::strwidth(text, "inches", cex = cex / graphics::par("cex"), font = font)
    graphics::mtext(text, side = side, line = line, cex = cex * min(1, 0.92 * graphics::par("fin")[1] / wide), las = 0,
                    at = graphics::grconvertX(0.5, "nfc", "user"), font = font, col = col)
  }
  frame <- function() {
    line_of_text(spec$title, 3, 1.7, graphics::par("cex.main") * graphics::par("cex"),
                 font = graphics::par("font.main"), col = graphics::par("col.main"))
    line_of_text(spec$subtitle, 3, 0.3, 0.8)
    line_of_text(paste(spec$notes, collapse = " "), 1, 4, 0.75)
    line_of_text(spec$footer, 1, 5, 0.75, col = "gray30")
  }
  if (spec$type == "contour") {
    .pps_draw_contour(spec, thr_col)
    frame()
    return(invisible(NULL))
  }
  ## the legend goes to the right of the plot if at least half of the figure is left for the plot
  items <- .pps_legend_items(spec)
  legend_at <- function(x, y = NULL, ...) {
    graphics::legend(x, y, legend = items$label, col = items$col, lty = items$lty, lwd = items$lwd,
                     pch = items$pch, box.lty = 0, cex = 0.8, ...)
  }
  usr <- graphics::par("usr")
  wide <- legend_at("topright", plot = FALSE)$rect$w / diff(usr[1:2]) * graphics::par("pin")[1]
  mai <- graphics::par("mai")
  fin <- graphics::par("fin")[1]
  outside <- fin - mai[2] - wide >= fin / 2
  if (outside) graphics::par(mai = c(mai[1:3], wide))
  graphics::par(new = TRUE)
  if (spec$type == "trace") {
    graphics::plot(NA, xlim = spec$xlim, ylim = spec$ylim, xlab = spec$xlab, ylab = spec$ylab)
    graphics::abline(h = lv$threshold, col = thr_col, lty = 2, lwd = 2)
    if (lv$threshold != lv$neutral) graphics::abline(h = lv$neutral, col = "gray50", lty = 3)
    for (i in seq_along(spec$curves)) {
      cv <- spec$curves[[i]]
      if (length(cv$x) == 1L) {
        graphics::points(cv$x, cv$y, pch = 16, col = items$col[i])
      } else {
        graphics::lines(cv$x, cv$y, lwd = 2, col = items$col[i])
      }
    }
    if (!is.null(spec$reference)) {
      graphics::points(spec$reference$x, spec$reference$y, pch = 23, bg = "white", cex = 1.3)
    }
    if (nrow(spec$crossing_points)) {
      graphics::points(spec$crossing_points$x, spec$crossing_points$y, pch = 19,
                       col = thr_col, cex = 1.2)
    }
  } else {
    rows <- stats::setNames(seq_along(spec$ranges), names(spec$ranges))
    graphics::plot(NA, xlim = spec$xlim, ylim = c(0.4, length(rows) + if (outside) 0.6 else 1.2),
                   yaxt = "n", xlab = spec$xlab, ylab = "")
    graphics::axis(2, at = rows, labels = .pps_range_labels(spec), las = 1)
    graphics::abline(v = lv$threshold, col = thr_col, lty = 2, lwd = 2)
    if (lv$threshold != lv$neutral) graphics::abline(v = lv$neutral, col = "gray50", lty = 3)
    graphics::abline(v = lv$reference, col = "steelblue", lty = 3)
    for (nm in names(rows)) {
      r <- spec$ranges[[nm]]
      graphics::segments(r$lower, rows[[nm]], r$upper, rows[[nm]], lwd = 3)
      marks <- unlist(spec$markers[[nm]])
      graphics::points(c(r$lower, r$upper), rep(rows[[nm]], 2),
                       pch = ifelse(marks == 1L, 21L, marks), bg = "white", cex = 1.3)
    }
  }
  usr <- graphics::par("usr")
  drawn <- if (outside) legend_at(usr[2], usr[4], bg = NA, xpd = NA) else legend_at("topright", bg = "white")
  frame()
  invisible(list(outside = outside, legend = drawn$rect, usr = usr))
}

#' Draw the contour plot of a plot specification with base graphics
#' @keywords internal
.pps_draw_contour <- function(spec, thr_col) {
  lv <- spec$levels
  m <- max(abs(spec$z - 0.5), 0.01)
  graphics::par(new = TRUE)
  graphics::image(spec$x, spec$y, spec$z, zlim = c(0.5 - m, 0.5 + m),
                  col = grDevices::hcl.colors(64, "Blue-Red 3"), xlab = spec$xlab,
                  ylab = spec$ylab)
  zr <- range(spec$z)
  guide <- setdiff(pretty(zr, n = 6), c(lv$threshold, lv$neutral))
  guide <- guide[guide > zr[1] & guide < zr[2]]
  if (length(guide)) {
    graphics::contour(spec$x, spec$y, spec$z, levels = guide, add = TRUE,
                      lwd = 0.6, col = "gray35", labcex = 0.7)
  }
  if (lv$threshold > zr[1] && lv$threshold < zr[2]) {
    graphics::contour(spec$x, spec$y, spec$z, levels = lv$threshold, add = TRUE,
                      drawlabels = FALSE, lwd = 2, col = "black")
  }
  if (lv$threshold != lv$neutral && lv$neutral > zr[1] && lv$neutral < zr[2]) {
    graphics::contour(spec$x, spec$y, spec$z, levels = lv$neutral, add = TRUE,
                      drawlabels = FALSE, lwd = 1, lty = 3, col = "gray30")
  }
  if (nrow(spec$curve)) {
    graphics::lines(spec$curve$rho_m, spec$curve$rho_y, col = thr_col, lwd = 2, lty = 2)
  }
  if (!is.null(spec$reference)) {
    graphics::points(spec$reference$x, spec$reference$y, pch = 23, bg = "white", cex = 1.3)
  }
  invisible(NULL)
}
