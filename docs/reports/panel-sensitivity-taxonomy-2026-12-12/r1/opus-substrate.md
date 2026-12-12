# opus-substrate R1 (condensed by the moderator; first line says so)
Abstract S7 parent `SensitivityResult` (R/sensitivity-base.R) with checked fields: assumption (A1..A5|parametric|measurement),
evaluated_under, estimand, parameter, parameter_scale, output_kind. Internal table `.sensitivity_registry` keyed by class+method
validates the labels. Reparent `PmedSensitivity` and `PmedProbabilitySensitivity` (additive; no signature change). Method 1 stores
assumption="A2", evaluated_under="A5", and print() says so. Exported `sensitivity_catalog(assumption, estimand)` returns the table
(rows for not-yet-built analyses with available=FALSE; external="medrobust" for measurement error); overview page `?probmed_sensitivity`
built from the table via @eval; `@family sensitivity analyses` + pkgdown has_concept(). S7 generic `tipping_points(x)` returns stackable
rows (assumption, estimand, parameter, parameter_scale, value, target). Refuses: string dispatcher sensitivity(fit, assumption=),
renaming pmed_sensitivity() now, multi-assumption joint analyses, cross-package registry, ontology package, placeholder functions.
Incidents: 1,2,4,6 prevented; 3,5,7 made cheap (5: snapshot test + paper-date column, drift not auto-detected).
Weak points: (a) unchecked that an S7 child may compute a parent property (else constructor sets labels, hand-built objects could pass);
(b) labels can drift from the manuscript: test compares a snapshot of the table, not pmed.qmd.
