# opus-min R1 (condensed by the moderator; first line says so)
No new class. One convention: `attr(x, "sensitivity_id")` (attribute because incr_sensitivity() returns a plain data.frame), e.g.
"pmed.ratio_bias", "pmed.residual_correlation", "pmed.gaussian_cross_world", "incr_pmed.ratio_bias". Catalog rows are internal constants
in the file of the thing they describe, built by one validated `.sens_row(fun, method, estimand, relaxes, held, parameter, scale, output,
threshold_scale, model)`; codes A1..A5|parametric|measurement; "none yet" rows (fun=NA) for ward_residual, sobol_pmed, wasserstein_pmed,
rg_flow_contrast. Exports: `sensitivity_catalog(assumption, estimand)` (collects `.sens_row_*` via ls(ns)) and `sensitivity_label(x)`.
One overview Rd `?probmed-sensitivity` + @family. print() first line from the row ("Relaxes A2 (rho); holds A5; estimand P_med").
Replaces free-text diagnostics$assumption. Comparability decided by `threshold_scale`. Rows travel with files so make-cran-core.sh stripping
works. Refuses: superclass, runtime register, sensitivity(fit,type=) dispatcher, renames, unified result table, manuscript auto-check.
Incidents: 1,2,4,6 prevented; 3,5,7 made cheap. Weak: enforcement by test not types; attributes may be dropped by copy/modify (unverified);
A2+A5 joint incompleteness remains prose.
