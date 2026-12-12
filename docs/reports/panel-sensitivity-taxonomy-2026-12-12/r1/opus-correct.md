# opus-correct R1 (condensed by the moderator; first line says so)
Two internal data frames in R/sensitivity-registry.R: `.assumptions` (id, label, manuscript_anchor, verified_on; A1-A5 with A5i/A5ii, plus P_gauss_add,
P_unweighted, ME, POS) and `.designs` (id, fun, method, class, estimand id, relaxes, assumes, parameter, scale, domain, null_value, output_kinds, status
implemented|delegated|none). Abstract S7 `SensitivityAnalysis(design = class_character)`; existing classes reparented. Ledger NOT stored on the object:
`sensitivity_ledger(x)` reads `.designs[x@design]`. Validator: unknown id, class mismatch, empty `relaxes`, relaxes/assumes overlap. print() header generated
from ledger ("Estimand | Relaxes | Held at evaluation"). Exports: sensitivity_ledger(), sensitivity_catalog(assumption, estimand), tipping_summary(x)
(grouped by scale, no cross-scale ranking). Generic null-value test: every implemented design evaluated at null_value must equal the unrelaxed estimate.
Coverage tests: every exported *sensitivity* function and every estimand generic has a row (status none allowed). Manuscript anchor test skip_if_not(pmed.qmd).
Existing: add pmed_ratio_sensitivity() as canonical, pmed_sensitivity() kept as superseded alias (no warning); fix the p_med slot text to "ratio share";
incr_sensitivity() gets class c("probmed_sensitivity_table","data.frame") + attr design. @family + @eval overview Rd. make-cran-core.sh filters .designs.
Refuses: sensitivity(fit, assumption=) runner, joint A2+A5, plugin API, cross-scale E-value, renaming method strings.
Incidents: 1,2,3,6 prevented; 4,5 cheap; 7 not addressed. Weak: attr lost on subset/rbind; "A4" label for the ratio bias inherited, not verified;
null test catches a wrong parameter, not a wrong assumption id.
