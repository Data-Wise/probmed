# Round 1 convergence
Agreed by all four: no renames of method strings; no `sensitivity(fit, type=)` runner/dispatcher; no joint A2+A5 engine; no cross-scale ranking
of tipping points; results must say what they relax, what they hold, which estimand, which parameter/scale; explicit "none yet" rows for estimands
without an analysis (ward_residual, sobol_pmed, wasserstein_pmed, rg_flow_contrast; medrobust external); keep existing signatures.
Live disagreements:
(a) Carrier of the label: S7 abstract parent with a checked/computed field (substrate, correct) vs attribute (min) vs per-class `analysis` list property
    plus an attribute on the data.frame (codex).
(b) Where the vocabulary lives: one central ledger/registry (correct, substrate) vs a row per source file (min) vs no registry, a hand-kept help table (codex).
(c) Exports: sensitivity_catalog() + a label/ledger accessor + tipping summary (correct, substrate) vs sensitivity_label()+catalog (min) vs one accessor sensitivity_info() only (codex).
(d) Rename: add `pmed_ratio_sensitivity()` as canonical with `pmed_sensitivity()` superseded (correct) vs no rename now (all others).
(e) Enforcement: null-value test + manuscript anchor test (correct) vs snapshot test (substrate) vs per-call fixtures (codex).
New facts since R1: F3 (A-numbers collide across papers: every proposal used unscoped A1..A5 ids) and F4 (the new file is not in the production strip list).
