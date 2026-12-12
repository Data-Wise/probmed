# Round 2 convergence
SETTLED (S, binding in round 3 unless a seat shows a timeline that breaks one):
S1 Lookup keys are semantic mechanism names (e.g. mediator_outcome_confounding, cross_world_mediator, cross_world_outcome, residual_correlation, positivity, measurement,
   parametric). A-numbers are display aliases scoped to one paper (pmed.qmd), held in one crosswalk table with a revision date. Bare A1..A5 are not keys (F3).
S2 No rename of pmed_sensitivity() now; no sensitivity(fit, type=) dispatcher; no tipping_points()/tipping_summary() export now; no cross-scale ranking.
S3 pmed_sensitivity() is described as an additive numerator offset with the denominator held fixed ("no explicit confounding model"); it is NOT labeled as relaxing A4.
S4 A coverage test: every exported *sensitivity* function and every estimand generic has a row ("none yet" allowed). And a bug to fix regardless: R/sensitivity-probability.R is missing from
   make-cran-core.sh and test-core-only.R (F4).
S5 Labels are computed from a table keyed by a minimal stored id; no free-text label is stored on the result.
S6 Null-value tests compare to each analysis's OWN unrelaxed estimand and only for rows with a non-NA null_value (F8).
S7 medrobust gets an `external` row, not a dependency (F9).
CRUXES:
C1 Carrier: abstract S7 parent with a computed getter (substrate) vs lookup from class(x) only (min; correct: parent optional) vs stored `analysis` list (codex). For incr_sensitivity()'s data.frame:
   class (survives [ and rbind; lost by merge/transform/as.data.frame) vs attribute (lost by subset/transform) (F2 corrected).
C2 Table location: one central table filtered by exists(fun) (min) vs rows per source file (substrate, correct).
C3 Exports: catalog + label (min) vs catalog + info (substrate, correct) vs info only (codex).
C4 Saved objects: lookup from today's table gives an old object a new description (substrate, codex) vs ids made immutable/versioned vs metadata stored at creation.
C5 New (F9/F10): should the vocabulary carry an `evidence_kind` axis (scenario | bounds | falsification | power) and an `external` row schema for medrobust, and does anything in probmed need it now?
