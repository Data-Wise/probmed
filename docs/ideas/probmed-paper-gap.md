# probmed and the Psychological Methods manuscript: closing the gap

Written 2026-12-16 from the manuscript (`~/projects/research/pmed/pmed.qmd`, read-only) and probmed `dev` at `8168575`.

## Problem Statement

How might we make probmed compute and document the same method the *Psychological Methods* manuscript describes, so a reader who runs the package reproduces the paper, and decide what to build next?

## Recommended Direction

Parity gate first, then a spec for the interaction model. The submissions are on hold, so the cheapest evidence a reviewer would check is that every reported number and software claim reproduces on current probmed. The manuscript's last full re-run is on probmed 0.4.2 (2026-12-03). Since then 0.6.0 shipped and `dev` holds #160 to #173, including a new MBCO profile and new refit rules.

The largest feature gap is the treatment-by-mediator interaction model. The paper presents it as method (its own NIE and P_med formulas, a three-row JOBS II comparison, and a Gaussian A5 sensitivity under interaction in supplement B.5). `pmed()` refuses `X:M` terms, and `pmed_probability_sensitivity()` stops on `InteractionMediationData` in V1. Treat it as a feature, but as a spec with an oracle, not a quick patch, and not before the parity gate.

## Key Assumptions to Validate

- [ ] probmed's estimand matches the paper's "at covariate profile C = c" (no covariate-profile argument found in `R/`; check by reading `.pmed_core_simple()` and `pmed()` with covariates).
- [ ] Every reported value reproduces on 0.6.0 and `dev` (rerun the manuscript's Imagery chunk; compare at full precision against `docs/RENV-NOTES.md`).
- [ ] The supplement's interaction formulas can serve as one oracle (agreement proves consistency only); a Monte Carlo truth check is the second.
- [ ] `medfit::InteractionMediationData` extracts correctly with covariates and GLM outcomes.
- [ ] The bootstrap refit stays eligible and stable under `X:M` in probmed's own bootstrap.

## MVP Scope

In: a parity script and test that rerun the manuscript's reported values on current probmed and fail on drift; a short note in probmed docs on what the package does not do (interaction, ordinal and count outcomes, penalized binary); then a written spec for the interaction slice (plugin and bootstrap only, arm-specific estimand, MBCO refuses with a clear message).

Out: implementing interaction before the spec is approved.

## Not Doing (and Why)

- Penalized-likelihood binary intervals: the paper names it as future work and it needs a new estimator and a coverage study.
- Ordinal and count outcomes: the paper says it "requires further investigation"; out of scope in both.
- MBCO under interaction: the closed-form constraint applies only to the Gaussian additive single-mediator model.
- A5 sensitivity under interaction: depends on the interaction object; revisit after the slice exists.
- Any CRAN step or manuscript edit: neither is authorized, and the manuscript lives in another repo.

## Open Questions

- Does the paper need the package to run the interaction model before submission resumes, or is a limitations sentence enough?
- Should the parity script live in probmed (`tests/`) or in the manuscript repo?
- Which probmed version should the manuscript pin once 0.6.1 ships?
