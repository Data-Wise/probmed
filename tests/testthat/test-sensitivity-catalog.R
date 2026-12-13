# Sensitivity catalog: spec docs/specs/SPEC-sensitivity-catalog-2026-12-12.md.

.cat_fit <- function() {
  set.seed(11)
  d <- data.frame(X = stats::rnorm(150))
  d$M <- 0.5 * d$X + stats::rnorm(150)
  d$Y <- 0.4 * d$M + stats::rnorm(150)
  extract_mediation(stats::lm(M ~ X, d), treatment = "X", mediator = "M",
                    model_y = stats::lm(Y ~ X + M, d), data = d)
}

test_that("the catalog has the documented columns and rows", {
  cat <- sensitivity_catalog()
  expect_s3_class(cat, "data.frame")
  expect_true(all(c("id", "fun", "method", "package", "status", "estimand",
                    "applies_to", "relaxes", "held", "parameter", "domain",
                    "null_value", "null_returns", "outputs", "evidence_kind",
                    "offset_model") %in% names(cat)))
  expect_setequal(cat$id[cat$status == "available"],
                  c("pmed_sensitivity",
                    "pmed_probability_sensitivity:residual_correlation",
                    "pmed_probability_sensitivity:gaussian_cross_world"))
  expect_false(anyDuplicated(cat$id) > 0)
  expect_true(all(cat$status %in% c("available", "delegated", "none_yet", "external")))
  expect_true(all(cat$evidence_kind %in% c("scenario", "bounds")))
})

test_that("filtering by mechanism returns exactly the matching analysis", {
  r <- sensitivity_catalog(relaxes = "cross_world_outcome")
  expect_equal(r$id, "pmed_probability_sensitivity:gaussian_cross_world")
  r2 <- sensitivity_catalog(relaxes = "residual_correlation")
  expect_equal(r2$id, "pmed_probability_sensitivity:residual_correlation")
  expect_equal(nrow(sensitivity_catalog(relaxes = "no_such_mechanism")), 0L)
  expect_equal(sensitivity_catalog(estimand = "pmed_def1")$fun,
               rep("pmed_probability_sensitivity", 2L))
  expect_error(sensitivity_catalog(relaxes = c("a", "b")), "single")
})

test_that("every exported *_sensitivity function and estimand generic has a row", {
  cat <- sensitivity_catalog()
  ex <- getNamespaceExports("probmed")
  funs <- setdiff(grep("_sensitivity$", ex, value = TRUE), character(0))
  expect_true(all(funs %in% cat$fun))
  generics <- c("pmed", "ward_residual", "incr_pmed", "sobol_pmed",
                "wasserstein_pmed", "rg_flow_contrast")
  covered <- unlist(strsplit(cat$applies_to, ";", fixed = TRUE))
  expect_true(all(generics %in% covered))
  ## uncovered estimands are marked, not silently absent
  expect_true(all(cat$status[cat$fun %in% c("sobol_pmed", "wasserstein_pmed",
                                            "rg_flow_contrast")] == "none_yet"))
  expect_equal(cat$status[cat$package == "medrobust"], "external")
  expect_equal(cat$evidence_kind[cat$package == "medrobust"], "bounds")
  expect_true(all(cat$evidence_kind[cat$package == "probmed"] == "scenario"))
})

test_that("each result resolves to exactly one catalog row", {
  fit <- .cat_fit()
  i1 <- sensitivity_info(pmed_probability_sensitivity(fit))
  expect_equal(nrow(i1), 1L)
  expect_equal(i1$id, "pmed_probability_sensitivity:residual_correlation")
  expect_equal(i1$relaxes, "residual_correlation")
  expect_equal(i1$held, "cross_world_mediator;cross_world_outcome")
  i2 <- sensitivity_info(
    pmed_probability_sensitivity(fit, method = "gaussian_cross_world"))
  expect_equal(i2$id, "pmed_probability_sensitivity:gaussian_cross_world")
  expect_equal(i2$relaxes, "cross_world_mediator;cross_world_outcome")
  expect_equal(i2$held, "residual_correlation")
  i3 <- sensitivity_info(pmed_sensitivity(indirect = 0.3, total = 0.5))
  expect_equal(i3$id, "pmed_sensitivity")
  expect_equal(i3$relaxes, "unmodeled_offset")
  expect_true(i3$offset_model)
})

test_that("the ratio offset is never labelled as positivity or an A-number", {
  i <- sensitivity_info(pmed_sensitivity(indirect = 0.3, total = 0.5))
  txt <- paste(unlist(i), collapse = " ")
  expect_false(grepl("A4|positivity", txt))
  out <- utils::capture.output(print(pmed_sensitivity(indirect = 0.3, total = 0.5)))
  expect_false(any(grepl("(A4)", out, fixed = TRUE)))
  expect_true(any(grepl("Relaxes: unmodeled_offset", out, fixed = TRUE)))
})

test_that("incr_sensitivity keeps its data.frame contract and gains a class", {
  curve <- data.frame(delta = c(0.5, 1, 2), med = c(0.1, 0.2, 0.3),
                      tot = c(0.4, 0.5, 0.6))
  res <- probmed:::.incr_sensitivity_from_curve(curve)
  expect_s3_class(res, "data.frame")
  expect_s3_class(res, "probmed_incr_sensitivity")
  expect_equal(sensitivity_info(res)$id, "incr_sensitivity")
  expect_equal(sensitivity_info(res)$status, "delegated")
  ## the class survives ordinary row and column operations
  expect_s3_class(res[res$delta > 0.5, ], "probmed_incr_sensitivity")
  expect_s3_class(subset(res, delta > 0.5), "probmed_incr_sensitivity")
  expect_s3_class(rbind(res, res), "probmed_incr_sensitivity")
  expect_s3_class(utils::head(res, 2), "probmed_incr_sensitivity")
  ## and loses meaning loudly, never silently, when the class is gone
  expect_error(sensitivity_info(merge(res, res, by = "delta")), "metadata")
  expect_error(sensitivity_info(transform(res, w = 1)), "metadata")
  expect_error(sensitivity_info(as.data.frame(res)), "metadata")
  expect_error(sensitivity_info(1:3), "metadata")
})

test_that("null values return the row's own unrelaxed estimand", {
  fit <- .cat_fit()
  cat <- sensitivity_catalog()
  expect_equal(cat$null_returns[cat$id == "pmed_sensitivity"], "ratio")
  expect_equal(cat$null_returns[cat$id == "pmed_probability_sensitivity:residual_correlation"],
               "plug_in_pmed")
  s0 <- pmed_sensitivity(indirect = 0.3, total = 0.5, bias_grid = c(-0.1, 0, 0.1))
  expect_equal(s0@p_med_bias[s0@bias_grid == 0], 0.3 / 0.5)
  m1 <- pmed_probability_sensitivity(fit, rho = c(-0.3, 0, 0.3))
  expect_equal(m1@scenarios$p_med[m1@scenarios$rho == 0], m1@reference$closed_form)
  m2 <- pmed_probability_sensitivity(
    fit, method = "gaussian_cross_world",
    scenarios = data.frame(rho_m = c(0, 0.5), rho_y = c(0, 0.5)))
  expect_equal(m2@scenarios$p_med[1], m2@reference$closed_form)
})

test_that("computation fields of an existing id are frozen", {
  f <- testthat::test_path("_sens_ids.txt")
  skip_if_not(file.exists(f))
  frozen <- utils::read.table(f, header = TRUE, sep = "|", quote = "", comment.char = "",
                              stringsAsFactors = FALSE, na.strings = "NA")
  cat <- sensitivity_catalog()
  expect_true(all(frozen$id %in% cat$id))
  cols <- c("estimand", "relaxes", "held", "parameter", "domain", "null_value")
  now <- cat[match(frozen$id, cat$id), cols]
  for (cn in cols) {
    expect_equal(as.character(now[[cn]]), as.character(frozen[[cn]]), info = cn)
  }
})

test_that("display labels follow key and source order without duplicate pairs", {
  refs <- data.frame(
    mechanism = c("m", "m", "n", "m", "m", "m", "m", "m"),
    source = c("Z", "Z", "Y", "A", "Z", NA, "", "X"),
    label = c("B", "A", "C", "B", "B", "X", "Y", NA)
  )
  expect_identical(probmed:::.sens_display("n;m;other", refs),
                   "n (Y C), m (Z B, Z A, A B), other")
  expect_identical(probmed:::.sens_display("m", refs[0, ]), "m")
  expect_identical(probmed:::.sens_display("m", refs[6:8, ]), "m")
  expect_identical(probmed:::.sens_display(NA_character_, refs), NA_character_)
})

test_that("blank references are ignored and distinct source-label pairs survive", {
  refs <- data.frame(
    mechanism = "m",
    source = c(" ", "Paper", " Paper ", "Paper A", "Paper"),
    label = c("A", "\t", "A 1", "1", "A 1")
  )
  expect_identical(probmed:::.sens_display("m", refs[1:2, ]), "m")
  expect_identical(probmed:::.sens_display("m", refs), "m (Paper: A 1, Paper A: 1)")
})

# Use the bundled labels without requiring a manuscript checkout. Maintainers
# can also verify them against a local source by setting PROBMED_REFERENCE_DIR.
.check_sens_labels <- function(refs, directory) {
  checked <- 0L
  for (source in unique(refs$source)) {
    path <- file.path(directory, source)
    if (!file.exists(path)) next
    lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
    for (i in which(refs$source == source)) {
      anchor <- paste0("{#", refs$anchor[i], "}")
      hit <- grep(anchor, lines, fixed = TRUE, value = TRUE)
      label <- refs$label[i]
      parent <- sub("[(].*", "", label)
      if (length(hit) != 1L || !grepl(paste0("(", parent, ")"), hit, fixed = TRUE) ||
            (parent != label && !grepl(label, hit, fixed = TRUE))) {
        stop("Check ", source, " ", anchor, " against ", label)
      }
      checked <- checked + 1L
    }
  }
  checked
}

test_that("optional sources verify anchors and sublabels when present", {
  refs <- probmed:::.sens_crosswalk()
  expect_true(all(!is.na(as.Date(refs$revised))))
  directory <- tempfile()
  dir.create(directory)
  on.exit(unlink(directory, recursive = TRUE), add = TRUE)
  expect_identical(.check_sens_labels(refs, directory), 0L)
  fixture <- refs[refs$label == "A1(ii)", ]
  expect_equal(nrow(fixture), 1L)
  path <- file.path(directory, fixture$source)
  writeLines("(A1) {#asm-a1} A1(i)", path)
  expect_error(.check_sens_labels(fixture, directory), "asm-a1")
  writeLines("(A1) {#asm-a1} A1(i) A1(ii)", path)
  expect_identical(.check_sens_labels(fixture, directory), 1L)
  local_dir <- Sys.getenv("PROBMED_REFERENCE_DIR")
  if (nzchar(local_dir)) {
    expect_equal(.check_sens_labels(refs, local_dir), nrow(refs))
  }
})

test_that("source labels are bundled and never expand the catalog", {
  refs <- probmed:::.sens_crosswalk()
  expect_false(anyDuplicated(refs[c("mechanism", "source", "label")]) > 0L)
  fit <- .cat_fit()
  trace <- pmed_probability_sensitivity(fit)
  coupled <- pmed_probability_sensitivity(fit, method = "gaussian_cross_world")
  label <- "residual_correlation (pmed.qmd A1(ii), pmed.qmd A2)"
  info <- sensitivity_info(trace)
  expect_identical(info$relaxes_display, label)
  expect_identical(sensitivity_info(coupled)$held_display, label)
  expect_identical(info$held_display, paste0("cross_world_mediator (pmed.qmd A5(i)), ",
                                             "cross_world_outcome (pmed.qmd A5(ii))"))
  expect_identical(info[names(sensitivity_catalog())],
                   sensitivity_catalog(relaxes = "residual_correlation", estimand = "pmed_def1"))
  expect_equal(nrow(sensitivity_catalog(relaxes = "A2")), 0L)
  expect_output(print(trace), label, fixed = TRUE)
  expect_output(print(trace), "unmeasured mediator-outcome confounding")
  expect_output(print(coupled), "Evaluated range over")
  expect_output(print(coupled), "Attainable range (Gaussian dependence family)", fixed = TRUE)
  expect_output(print(coupled), "Attainable range (class A", fixed = TRUE)
})

test_that("ratio tipping points name the target and numerator scale", {
  x <- pmed_sensitivity(indirect = 0.3, total = 0.5, threshold = 0.5)
  expect_output(print(x), "numerator units")
  expect_output(print(x), "Tipping bias (ratio -> 0.500): b = -0.050", fixed = TRUE)
  expect_output(print(x), "Tipping bias (indirect -> 0): b = -0.300", fixed = TRUE)
})

test_that("every mechanism used by a row is in the vocabulary", {
  cat <- sensitivity_catalog()
  used <- unique(unlist(strsplit(c(cat$relaxes, cat$held), ";", fixed = TRUE)))
  used <- used[!is.na(used)]
  expect_true(all(used %in% probmed:::.sens_vocab()$mechanism))
  expect_true(all(probmed:::.sens_crosswalk()$mechanism %in%
                    probmed:::.sens_vocab()$mechanism))
})

.sens_help <- function(topic) {
  file <- paste0(topic, ".Rd")
  path <- testthat::test_path("..", "..", "man", file)
  rd <- if (file.exists(path)) tools::parse_Rd(path) else tools::Rd_db("probmed")[[file]]
  text <- paste(utils::capture.output(tools::Rd2txt(rd)), collapse = " ")
  gsub("[[:space:]]+", " ", text)
}

test_that("help separates derivative offsets from structural error correlations", {
  incr <- .sens_help("incr_sensitivity")
  expect_match(incr, "ratio target")
  expect_match(incr, "derivative units")
  expect_match(incr, "no explicit confounding model")
  prob <- .sens_help("pmed_probability_sensitivity")
  expect_match(prob, "structural errors")
  expect_match(prob, "fitted residuals")
})

test_that("the help distinguishes the probability ranges and crossing scales", {
  text <- .sens_help("probmed-sensitivity")
  expect_match(text, "range_evaluated.{1,25}evaluated grid")
  expect_match(text, "range_attainable.{1,25}Gaussian dependence family")
  expect_match(text, "range_class_a.{1,25}class A")
  expect_match(text, "numerator units")
  expect_match(text, "unitless correlation")
})
