# opus-min R3 (condensed by the moderator; first line says so)
One new file R/sensitivity-catalog.R: internal `.sens_rows` (key, package, fun, method, result_class, estimand, relaxes, held, parameter, scale, output, evidence[scenario|bounds|falsification|power], null_value, since)
and `.sens_crosswalk` (mechanism, paper="pmed.qmd", alias, revised). Rows: pmed.ratio_bias (relaxes `ratio_numerator_offset`, "not an assumption"), pmed.residual_correlation (held cross_world_mediator;cross_world_outcome),
pmed.gaussian_cross_world, incr_pmed.ratio_bias, fun=NA rows for ward_residual/sobol/wasserstein/rg_flow, external medrobust row (NIE/NDE, measurement, bounds). ONE export:
`sensitivity_catalog(mechanism=NULL, estimand=NULL, result=NULL)`. Carrier: key from class(x)+x@method, nothing stored, no reparenting; incr_sensitivity() prepends class probmed_incr_ratio_sensitivity; error if class lost.
print() first line from row. Static overview Rd (no @eval, F7 unverified). Both new files added to make-cran-core.sh and test-core-only.R.
Cruxes: C1 class lookup (test: class survives `[`); C2 central table + coverage test; C3 one export; C4 keys immutable (snapshot of key, relaxes, held, parameter, estimand; change of meaning = new key/method);
C5 `evidence` as a column only (tipping comparable only where evidence=="scenario" and scale matches).
Ledger: attribute-loss -> class; strip gap -> central file named in both strip lists; bare A4 -> mechanism keys; ls(ns) -> literal table; drift -> dated crosswalk; null test -> own estimand; saved-object relabel -> immutable snapshot.
Test that could overturn: run head/order/dplyr::filter/arrange/mutate/rbind/saveRDS-readRDS/subset on the classed incr output; if filter/mutate drop the class switch to a constant `analysis` key column; if a 0.4.2 PmedSensitivity read back lacks the class, stored ids win.
Refuses: abstract parent, runtime register, dispatcher, renames, tipping_points, sensitivity_label()/sensitivity_info(), @eval pages, medrobust dependency, stored free-text labels (drop diagnostics$assumption), manuscript auto-sync.
