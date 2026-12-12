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

test_that("the crosswalk matches the manuscript anchors", {
  ms <- path.expand("~/projects/research/pmed/pmed.qmd")
  skip_if_not(file.exists(ms))
  txt <- readLines(ms, warn = FALSE)
  cw <- probmed:::.sens_crosswalk()
  cw <- cw[!is.na(cw$anchor), ]
  expect_gt(nrow(cw), 0L)
  for (i in seq_len(nrow(cw))) {
    hit <- grep(paste0("{#", cw$anchor[i], "}"), txt, fixed = TRUE, value = TRUE)
    expect_length(hit, 1L)
    lab <- sub("\\(.*", "", cw$label[i])        # "A5(i)" -> "A5"
    expect_true(grepl(paste0("(", lab, ")"), hit, fixed = TRUE), info = cw$mechanism[i])
  }
})

test_that("every mechanism used by a row is in the vocabulary", {
  cat <- sensitivity_catalog()
  used <- unique(unlist(strsplit(c(cat$relaxes, cat$held), ";", fixed = TRUE)))
  used <- used[!is.na(used)]
  expect_true(all(used %in% probmed:::.sens_vocab()$mechanism))
  expect_true(all(probmed:::.sens_crosswalk()$mechanism %in%
                    probmed:::.sens_vocab()$mechanism))
})
