# probmed and the Psychological Methods manuscript: closing the gap

Written 2026-12-16 from the manuscript (`~/projects/research/pmed/pmed.qmd`, read-only) and probmed `dev` at `8168575`.

## Problem Statement

How might we make probmed compute and document the same method the *Psychological Methods* manuscript describes, so a reader who runs the package reproduces the paper, and decide what to build next?

## Recommended Direction

Parity gate first (its Imagery part is done, see "Parity result"), then a spec for the interaction model. The submissions are on hold, so the cheapest evidence a reviewer would check is that every reported number and software claim reproduces on current probmed. The manuscript's last full re-run is on probmed 0.4.2 (2026-12-03). Since then 0.6.0 shipped and `dev` holds #160 to #173, including a new MBCO profile and new refit rules.

The largest feature gap is the treatment-by-mediator interaction model. The paper presents it as method (its own NIE and P_med formulas, a three-row JOBS II comparison, and a Gaussian A5 sensitivity under interaction in supplement B.5). `pmed()` refuses `X:M` terms, and `pmed_probability_sensitivity()` stops on `InteractionMediationData` in V1. Treat it as a feature, but as a spec with an oracle, not a quick patch, and not before the parity gate.

## Key Assumptions to Validate

- [x] probmed's estimand matches the paper's population summary (checked 2026-12-16): the core standardizes over the observed covariates (`R/compute-core.R`), as the manuscript's averaging of conditional probabilities describes. Open: probmed cannot report P_med at a single covariate profile C = c, which is how the paper writes its formulas.
- [x] The reported probmed values reproduce on 0.6.0.9000 (checked 2026-12-16, see "Parity result"). Not run: the supplement's eight per-study values and any covariate example.
- [ ] The supplement's interaction formulas can serve as one oracle (agreement proves consistency only); a Monte Carlo truth check is the second.
- [ ] `medfit::InteractionMediationData` extracts correctly with covariates and GLM outcomes.
- [ ] The bootstrap refit stays eligible and stable under `X:M` in probmed's own bootstrap.

## Parity result (2026-12-16)

The manuscript's Imagery chunk was run against an export of `origin/dev` at `a7d754b` (probmed 0.6.0.9000, medfit 0.21.3.9000, RMediation 1.6.1; seeds as in the chunk) and compared with the full-precision baselines in the manuscript's `docs/RENV-NOTES.md`. The manuscript repo was read only.

| Value | dev | Baseline | Result |
|---|---|---|---|
| `pmed_cont` (plugin) | 0.67980000 | 0.67980000 | exact |
| Bootstrap interval | [0.63839750, 0.71550750] | [0.63839750, 0.71550750] | exact |
| `pmed_bin` | 0.62935000 | 0.62935000 | exact |
| MBCO interval | [0.64089660, 0.71772930] | [0.64089660, 0.71772930] (probmed 0.4.0 and 0.4.1) | match at 8 decimals |

All printed values are unchanged, so the 0.6.0 MBCO and refit changes did not shift the Imagery results. The `nie_*`, `pm_est`, `beta_*` and sensitivity values use `lm()` or base R and were not rerun, and the eight per-study supplement values were not rerun.

## MVP Scope

In: a parity script and test, which can start from the one-off run above, that rerun the manuscript's reported values on current probmed and fail on drift; a short note in probmed docs on what the package does not do (interaction, ordinal and count outcomes, penalized binary); then a written spec for the interaction slice (plugin and bootstrap only, arm-specific estimand, MBCO refuses with a clear message).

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
