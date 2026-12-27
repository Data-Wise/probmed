# plot() and autoplot() of pmed_probability_sensitivity() results.
# Spec: tasks/SPEC-sensitivity-plots-2026-12-27.md.

sp_data <- function(a = 0.5, b = 0.6, n = 200) {
  # exact paths a and b, residual SDs exactly 1
  set.seed(4)
  unit <- function(e, df) e / sqrt(sum(e^2) / df)
  X <- rep(0:1, n / 2)
  M <- a * X + unit(stats::resid(stats::lm(stats::rnorm(n) ~ X)), n - 2)
  Y <- 0.2 * X + b * M + unit(stats::resid(stats::lm(stats::rnorm(n) ~ X + M)), n - 3)
  data.frame(X, M, Y)
}

sp_result <- function(method = "gaussian_cross_world", a = 0.5, b = 0.6, ...) {
  d <- sp_data(a, b)
  ex <- extract_mediation(stats::lm(M ~ X, d), model_y = stats::lm(Y ~ X + M, d),
                          treatment = "X", mediator = "M", data = d)
  pmed_probability_sensitivity(ex, method = method, ...)
}

# A result whose P_med is 0.5 everywhere: the path a is exactly 0 in a hand-edited extract
sp_flat <- function(method, ...) {
  d <- sp_data()
  ex <- extract_mediation(stats::lm(M ~ X, d), model_y = stats::lm(Y ~ X + M, d),
                          treatment = "X", mediator = "M", data = d)
  ex@a_path <- 0
  ex@data <- NULL
  pmed_probability_sensitivity(ex, method = method, ...)
}

sp_grid <- function(x, y = x) expand.grid(rho_m = x, rho_y = y)

null_device <- function(code, width = 7, height = 7) {
  grDevices::pdf(NULL, width = width, height = height)
  on.exit(grDevices::dev.off(), add = TRUE)
  force(code)
}

# P_med written out again, not through the package
p_direct <- function(r, rho_m, rho_y) {
  p <- r@diagnostics$params
  v <- 2 * (p$b * p$sM)^2 * (1 - rho_m) + 2 * p$s^2 * (1 - rho_y)
  out <- stats::pnorm(p$a * p$b * r@contrast$Delta / sqrt(v))
  if (r@outcome_order == "lower") 1 - out else out
}

skip_without_class <- function() {
  skip_if(is.null(.pps_medfit_class()), "medfit has no SensitivityPlotData")
}

# --- plot data: threshold line ------------------------------------------------

test_that("the threshold line matches a root search on the border of the grid", {
  root_search <- function(r, xl, yl) {
    t <- r@threshold
    pts <- list()
    side <- function(f, l) {
      s <- seq(l[1], l[2], length.out = 41)
      g <- f(s) - t
      for (i in which(g[-1] * g[-41] < 0)) {
        pts[[length(pts) + 1L]] <<- stats::uniroot(function(u) f(u) - t, s[c(i, i + 1)], tol = 1e-13)$root
      }
      out <- unlist(pts)
      pts <<- list()
      out
    }
    rbind(
      do.call(rbind, lapply(xl, function(x) {
        y <- side(function(u) p_direct(r, x, u), yl)
        if (length(y)) data.frame(x = x, y = y)
      })),
      do.call(rbind, lapply(yl, function(y) {
        x <- side(function(u) p_direct(r, u, y), xl)
        if (length(x)) data.frame(x = x, y = y)
      }))
    )
  }
  cases <- list(
    list(b = 5, thr = 0.62), list(b = 0.6, thr = 0.62), list(b = 3, thr = 0.7),
    list(a = -0.5, thr = 0.38), list(thr = 0.38, ord = "lower"),
    list(a = -0.5, thr = 0.62, ord = "lower"),
    list(b = 0.7, thr = 0.6, g = sp_grid(seq(-0.9, 0.9, 0.6))),
    list(b = 0.6, thr = 0.6, g = sp_grid(seq(-0.9, 0.3, 0.1), seq(-0.5, 0.8, 0.1)))
  )
  for (cs in cases) {
    args <- list(a = cs$a %||% 0.5, b = cs$b %||% 0.6, threshold = cs$thr,
                 outcome_order = cs$ord %||% "higher")
    args$scenarios <- cs$g
    r <- do.call(sp_result, args)
    line <- .pps_plot_spec(r, "contour")$line
    ref <- root_search(r, range(r@scenarios$rho_m), range(r@scenarios$rho_y))
    ref <- ref[order(ref$x), ]
    expect_identical(nrow(line), 2L)
    expect_equal(line$x, ref$x, tolerance = 1e-9)
    expect_equal(line$y, ref$y, tolerance = 1e-9)
    expect_equal(p_direct(r, mean(line$x), mean(line$y)), cs$thr, tolerance = 1e-12)
  }
})

test_that("no line is drawn for a threshold that P_med does not reach", {
  # on the other side of 0.5: the squared formula alone would give the line of 1 - t
  for (cs in list(list(0.35, "higher"), list(0.65, "lower"))) {
    sp <- .pps_plot_spec(sp_result(threshold = cs[[1]], outcome_order = cs[[2]]), "contour")
    expect_identical(nrow(sp$line), 0L)
    expect_identical(sp$notes, sprintf("P_med = %.3f is not reached at any correlation.", cs[[1]]))
  }
  # reached in the square, but not in this grid
  sp <- .pps_plot_spec(
    sp_result(threshold = 0.6, scenarios = sp_grid(seq(-0.9, 0.9, 0.1), seq(-0.9, 0, 0.1))),
    "contour"
  )
  expect_identical(nrow(sp$line), 0L)
  expect_identical(sp$notes, "The threshold 0.600 is not reached in the evaluated grid.")
  # a zero effect has one note, not two that contradict each other
  flat <- .pps_plot_spec(sp_flat("gaussian_cross_world"), "contour")
  expect_identical(nrow(flat$line), 0L)
  expect_identical(flat$notes, "P equals 0.500 over the whole domain.")
})

test_that("a threshold met in one corner gives one point there", {
  for (a in c(0.05, 0.1, 0.5, 1)) for (b in c(0.1, 0.4, 1)) {
    r0 <- sp_result(a = a, b = b)
    sp <- .pps_plot_spec(sp_result(a = a, b = b, threshold = r0@range_attainable$lower), "contour")
    expect_identical(nrow(sp$line), 1L)
    expect_equal(c(sp$line$x, sp$line$y), c(-1, -1), tolerance = 1e-6)
    expect_length(sp$notes, 0L)
  }
})

# --- plot data: colors, notes, texts ------------------------------------------

test_that("the color limits follow the bulk of the values", {
  r <- sp_result()
  col <- .pps_plot_spec(r, "contour")$colors
  d <- r@scenarios$p_med - 0.5
  m <- 2 * stats::quantile(d, 0.9, names = FALSE)
  expect_equal(col$limits, c(0.5, 0.5 + m))
  expect_identical(col$note, c(
    sprintf("P_med runs from %.3f to 1.000 in the evaluated grid.", min(r@scenarios$p_med)),
    sprintf("Values beyond %.3f have the darkest color.", 0.5 + m)
  ))
  # the other side of 0.5
  low <- .pps_plot_spec(sp_result(outcome_order = "lower"), "contour")$colors
  expect_equal(low$limits, rev(1 - col$limits))
  expect_match(low$note[2], sprintf("Values beyond %.3f", 0.5 - m), fixed = TRUE)
  # a high threshold does not stretch the scale
  expect_equal(.pps_plot_spec(sp_result(threshold = 0.99), "contour")$colors$limits, col$limits)
  # nothing is cut: no second sentence
  narrow <- .pps_plot_spec(sp_result(scenarios = sp_grid(seq(0, 0.2, 0.02))), "contour")$colors
  expect_length(narrow$note, 1L)
  # small effects keep a usable scale
  for (a in c(1e-18, 1e-9, 4e-4)) {
    # rounding decides the sign of the smallest one
    expect_equal(max(abs(.pps_plot_spec(sp_result(a = a), "contour")$colors$limits - 0.5)), 0.01)
  }
  flat <- .pps_plot_spec(sp_flat("gaussian_cross_world"), "contour")$colors
  expect_equal(flat$limits, c(0.49, 0.51))
  expect_length(flat$note, 0L)
})

test_that("titles, subtitles, key and notes are those of the spec", {
  r1 <- sp_result("residual_correlation")
  r2 <- sp_result()
  a5 <- "Varies the error correlation. Keeps assumption A5 (independent draws)."
  want <- list(
    list(r1, "trace", "P_med under unmeasured mediator-outcome confounding", a5),
    list(r1, "range", "Range of P_med under unmeasured confounding", a5),
    list(r2, "trace", "P_med if the two draws are correlated",
         "Varies one correlation, the other is 0. Relaxes assumption A5."),
    list(r2, "contour", "P_med if the two draws are correlated",
         "Varies both correlations. Relaxes assumption A5."),
    list(r2, "range", "Range of P_med if the two draws are dependent",
         "Gaussian: correlated. Class A: any, with joint A2. Both relax A5.")
  )
  for (w in want) {
    sp <- .pps_plot_spec(w[[1]], w[[2]])
    expect_identical(c(sp$title, sp$subtitle), c(w[[3]], w[[4]]))
    expect_identical(sp$labels$threshold, "threshold 0.500 (no effect)")
    expect_identical(sp$labels$reference,
                     if (identical(w[[1]], r1)) "no confounding (rho = 0)" else "independence")
  }
  sp <- .pps_plot_spec(sp_result(threshold = 0.65), "trace")
  expect_identical(sp$labels$threshold, "threshold 0.650")
  expect_identical(sp$labels$neutral, "no effect (0.5)")
  expect_identical(.pps_plot_spec(r2, "trace")$notes, "P_med = 0.500 is not reached at any correlation.")
})

# --- medfit object ------------------------------------------------------------

sp_cases <- function() {
  two <- "gaussian_cross_world"
  one <- "residual_correlation"
  list(
    default1 = sp_result(one), default2 = sp_result(),
    high = sp_result(threshold = 0.65), steep = sp_result(b = 5, threshold = 0.62),
    lower = sp_result(outcome_order = "lower", threshold = 0.4),
    lower1 = sp_result(one, outcome_order = "lower", threshold = 0.45),
    outside = sp_result(one, rho = seq(-0.1, 0.1, 0.01)),
    off0 = sp_result(one, rho = seq(0.1, 0.3, 0.01)),
    single = sp_result(one, rho = 0.2),
    onerow = sp_result(scenarios = data.frame(rho_m = 0.2, rho_y = 0.1)),
    thr01 = sp_result(threshold = 0.01), thr99 = sp_result(threshold = 0.99),
    zero = sp_result(a = 1e-18), small = sp_result(a = 0.002, b = 0.2),
    flat1 = sp_flat(one), flat2 = sp_flat(two),
    corner = sp_result(threshold = sp_result()@range_attainable$lower),
    integer = sp_result(scenarios = sp_grid(-1:1)),
    narrow = sp_result(a = 12, b = 3)
  )
}

sp_types <- function(r) {
  if (r@method == "residual_correlation") return(c("trace", "range"))
  c("trace", if (length(unique(r@scenarios$rho_m)) > 1L) "contour", "range")
}

test_that("the medfit object holds every item of the plot data", {
  skip_without_class()
  cases <- sp_cases()
  for (nm in names(cases)) for (type in sp_types(cases[[nm]])) {
    sp <- .pps_plot_spec(cases[[nm]], type)
    o <- expect_no_warning(.pps_medfit_object(sp))
    info <- paste(nm, type)
    expect_identical(c(o@title, o@subtitle, o@footer), c(sp$title, sp$subtitle, sp$footer), info = info)
    lv <- sp$levels
    ref <- function(role) o@references$value[o@references$role == role]
    pts <- function(role) o@points[o@points$role == role, , drop = FALSE]
    if (type == "contour") {
      expect_identical(o@type, "surface")
      expect_equal(o@surface$z, sp$z, info = info)
      expect_equal(list(o@surface$x, o@surface$y), list(sp$x, sp$y), info = info)
      expect_equal(o@zlim, sp$colors$limits, info = info)
      expect_identical(o@notes, c(sp$notes, sp$colors$note), info = info)
      expect_equal(list(o@xlim, o@ylim), list(range(sp$x), range(sp$y)), info = info)
      n <- nrow(sp$line)
      if (n == 2L) {
        expect_equal(o@curves[c("x", "y")], sp$line, info = info, ignore_attr = TRUE)
        expect_identical(unique(c(o@curves$series, o@curves$role)), c(sp$labels$threshold, "threshold"), info = info)
      } else {
        expect_identical(NROW(o@curves), 0L, info = info)
      }
      expect_identical(NROW(pts("crossing")), if (n == 1L) 1L else 0L, info = info)
      expect_identical(NROW(pts("reference")), if (is.null(sp$reference)) 0L else 1L, info = info)
    } else {
      expect_identical(o@notes, sp$notes, info = info)
      expect_equal(ref("threshold"), lv$threshold, info = info)
      expect_equal(ref("null"), if (lv$threshold == 0.5) numeric() else 0.5, info = info)
      if (type == "trace") {
        expect_identical(unique(o@references$axis), "y", info = info)
        for (cv in sp$curves) {
          got <- o@curves[o@curves$series == cv$label, ]
          expect_equal(list(got$x, got$y), list(cv$x, cv$y), info = info)
        }
        expect_equal(pts("crossing")[c("x", "y")], sp$crossing_points, info = info, ignore_attr = TRUE)
        expect_equal(c(pts("reference")$x, pts("reference")$y),
                     as.numeric(unlist(sp$reference)), info = info)
      } else {
        expect_identical(unique(o@references$axis), "x", info = info)
        expect_equal(ref("reference"), lv$reference, info = info)
        iv <- o@intervals
        r <- sp$ranges
        expect_identical(iv$label, .pps_range_labels(sp), info = info)
        for (f in c("lower", "upper", "lower_closed", "upper_closed")) {
          expect_equal(iv[[f]], unname(vapply(r, `[[`, r[[1]][[f]], f)), info = info)
        }
      }
    }
  }
})

test_that("a curve that equals the threshold everywhere has no crossing points", {
  for (r in list(sp_flat("gaussian_cross_world"), sp_result(a = 1e-18))) {
    expect_identical(nrow(.pps_plot_spec(r, "trace")$crossing_points), 0L)
  }
  # a single crossing is still found
  expect_identical(nrow(.pps_plot_spec(sp_result(threshold = 0.6), "trace")$crossing_points), 1L)
})

test_that("rho_m is the horizontal axis and the rows of the range plot run upward", {
  r <- sp_result(b = 2, threshold = 0.6)
  sp <- .pps_plot_spec(r, "contour")
  i <- which(r@scenarios$rho_m == sp$x[3] & r@scenarios$rho_y == sp$y[18])
  expect_equal(sp$z[3, 18], r@scenarios$p_med[i])
  expect_false(isTRUE(all.equal(sp$z[3, 18], sp$z[18, 3])))
  expect_identical(.pps_range_labels(.pps_plot_spec(r, "range")), c("Gaussian", "evaluated", "class A"))
  expect_identical(.pps_range_labels(.pps_plot_spec(sp_result("residual_correlation"), "range")),
                   c("attainable", "evaluated"))
})

# --- which drawing is used ----------------------------------------------------

test_that("plot() and autoplot() draw the requested type of every case", {
  skip_without_class()
  skip_if_not_installed("ggplot2")
  sent <- NULL
  real <- .pps_medfit_class()
  local_mocked_bindings(.pps_medfit_class = function() {
    function(...) {
      sent <<- real(...)
      sent
    }
  })
  local_mocked_bindings(.pps_draw = function(...) stop("the older drawing was used"))
  kind <- c(trace = "curve", contour = "surface", range = "interval")
  cases <- sp_cases()
  for (nm in names(cases)) for (type in sp_types(cases[[nm]])) {
    r <- cases[[nm]]
    sent <- NULL
    null_device(vis <- withVisible(plot(r, type = type)))
    expect_identical(vis, list(value = r, visible = FALSE))
    expect_identical(sent@type, kind[[type]], info = paste(nm, type))
    sent <- NULL
    g <- ggplot2::autoplot(r, type = type)
    expect_true(ggplot2::is_ggplot(g))
    expect_identical(sent@type, kind[[type]], info = paste(nm, type))
    null_device(expect_no_warning(print(g)))
  }
  null_device(plot(cases$default1))
  expect_identical(sent@type, "curve")
  expect_error(ggplot2::autoplot(cases$default1, type = "contour"), "gaussian_cross_world")
})

test_that("without the class plot() uses the older drawing and autoplot() stops", {
  local_mocked_bindings(.pps_medfit_class = function() NULL)
  used <- 0L
  real <- .pps_draw
  local_mocked_bindings(.pps_draw = function(...) {
    used <<- used + 1L
    real(...)
  })
  r <- sp_result()
  null_device(expect_silent(plot(r, type = "range")))
  expect_identical(used, 1L)
  skip_if_not_installed("ggplot2")
  expect_error(ggplot2::autoplot(r), "medfit 0.28.0 or later.*not on CRAN.*install_github.*restart R")
})

test_that("a medfit that refuses the data gives one warning, one page and the older drawing", {
  local_mocked_bindings(.pps_medfit_class = function() function(...) stop("no such role"))
  r <- sp_result()
  f <- file.path(withr::local_tempdir(), "p%02d.svg")
  skip_if_not(capabilities("cairo"))
  grDevices::svg(f, onefile = FALSE)
  w <- testthat::capture_warnings(plot(r))
  grDevices::dev.off()
  expect_length(w, 1L)
  expect_match(w, "did not accept the plot data \\(no such role\\).*older drawing.*update probmed")
  expect_length(list.files(dirname(f)), 1L)
  null_device(expect_warning(plot(r), class = "probmed_warning_plot_fallback"))
  skip_if_not_installed("ggplot2")
  expect_error(ggplot2::autoplot(r), "no such role")
})

test_that("an error in our conversion or while drawing is not hidden", {
  r <- sp_result()
  local_mocked_bindings(.pps_medfit_args = function(...) stop("our own mistake"))
  local_mocked_bindings(.pps_medfit_class = function() function(...) NULL)
  null_device(expect_error(plot(r), "our own mistake"))
})

test_that("a device that is too small gives medfit's error, not the older drawing", {
  skip_without_class()
  local_mocked_bindings(.pps_draw = function(...) stop("the older drawing was used"))
  null_device(expect_error(plot(sp_result(), type = "range"), "height"), width = 3, height = 2.5)
})

# --- older drawing ------------------------------------------------------------

test_that("the older legend is outside the plot, also in a panel", {
  place <- function(r, type, width = 7, height = 7, panels = 1L) {
    null_device({
      graphics::par(mfrow = c(1L, panels))
      .pps_draw(.pps_plot_spec(r, type))
    }, width, height)
  }
  r <- sp_result(threshold = 0.65)
  for (type in c("trace", "range")) for (x in list(r, sp_result("residual_correlation"))) {
    p <- place(x, type)
    expect_true(p$outside)
    expect_gte(p$legend$left, p$usr[2])
    expect_true(place(x, type, 14, 5, 2L)$outside)
  }
  small <- place(r, "trace", 3.5, 3.5)
  expect_false(small$outside)
  expect_no_error(place(r, "trace", 2.5, 2.5))
})

test_that("the older legend names only what is drawn, with its own symbols", {
  it <- .pps_legend_items(.pps_plot_spec(sp_result("residual_correlation"), "trace"))
  expect_identical(it$label, c("P_med", "threshold 0.500 (no effect)", "no confounding (rho = 0)", "crossing"))
  expect_identical(it$lty, c(1, 2, NA, NA))
  expect_identical(it$pch, c(NA, NA, 23, 19))
  expect_identical(it$col, c("black", "firebrick", "black", "firebrick"))
  off <- .pps_plot_spec(sp_result("residual_correlation", rho = c(0.1, 0.15)), "trace")
  expect_identical(.pps_legend_items(off)$label, c("P_med", "threshold 0.500 (no effect)"))
  rg <- .pps_legend_items(.pps_plot_spec(sp_result(threshold = 0.6), "range"))
  expect_identical(rg$label, c("threshold 0.600", "no effect (0.5)", "independence"))
  expect_identical(rg$col, c("firebrick", "gray50", "steelblue"))
  expect_identical(rg$lty, c(2, 3, 3))
})

test_that("the older contour does not print the note about the new colors", {
  said <- character()
  local_mocked_bindings(mtext = function(text = "", ...) {
    said <<- c(said, text)
    invisible(NULL)
  }, .package = "graphics")
  null_device(.pps_draw(.pps_plot_spec(sp_result(), "contour")))
  expect_true(any(grepl("not reached at any correlation", said)))
  expect_false(any(grepl("darkest|runs from", said)))
})

test_that("the older drawing leaves par() as it was and fills the next panel", {
  null_device({
    graphics::par(mfrow = c(1, 2))
    before <- graphics::par("mar", "mai")
    .pps_draw(.pps_plot_spec(sp_result(), "trace"))
    expect_identical(graphics::par("mfg")[1:2], c(1L, 1L))
    .pps_draw(.pps_plot_spec(sp_result(), "range"))
    expect_identical(graphics::par("mfg")[1:2], c(1L, 2L))
    expect_equal(graphics::par("mar", "mai"), before)
    expect_false(graphics::par("new"))
  }, 14, 5)
})
