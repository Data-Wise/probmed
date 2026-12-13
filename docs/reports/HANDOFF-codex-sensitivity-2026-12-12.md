# Sensitivity reporting handoff

## Related documentation

- docs/specs/SPEC-sensitivity-front-door-2026-12-12.md (rev 4, on hold)
- docs/specs/PROPOSAL-sensitivity-front-door-2026-12-12.md (rev 3, on hold)
- docs/specs/SPEC-pmed-coupling-methods-2026-12-12.md (one-coupling slices; needs revision and a stats review)
- docs/specs/GRILL-sensitivity-front-door-2026-12-12.md, docs/specs/REVIEW-sensitivity-front-door-2026-12-12.md
- docs/decisions/ADR-001-sensitivity-catalog.md (accepted), docs/decisions/ADR-002-sensitivity-front-door.md (proposed)
- docs/reports/REVIEW-codex-front-door-2026-12-12.md
- docs/reports/REPORT-manuscript-name-check-2026-12-12.md (stale: pmed.qmd now labels A1(i)/(ii) and A4(i)/(ii))
- Code: R/sensitivity-catalog.R, R/sensitivity-probability.R, R/sensitivity.R, R/incremental-sensitivity.R; tests/testthat/_sens_ids.txt

## Findings

1. API review of three options:
   (A) the existing functions plus sensitivity_catalog()/sensitivity_info(), which are built;
   (B) the proposed sensitivity_run(fit, mechanism, ...) front door;
   (C) a model-aware sensitivity_options(fit) menu.
   Verdict: do not approve B as written.
   - The spec contradicts itself on keys: SPEC-front-door lines 15, 20 and 46 disagree, and ADR-002 still mentions a "scenarios recipe".
   - The key rename breaks the frozen ids in _sens_ids.txt.
   - Passing `...` through lets users override fitted indirect/total (R/sensitivity.R:145-153).
   - Routing by class ignores real eligibility (R/sensitivity-probability.R:242-315).
   - C is B without the execution step. It duplicates eligibility logic unless it calls .pps_prepare.

2. Keep method eligibility and validation in the package functions.
   Distinguish the estimand from the choice of sensitivity method.
   Review the catalog labels and coupling-method requirements before
   implementing additional reporting options.

## Next steps

- Keep the existing sensitivity functions and catalog available.
- Test any new output against the agreed interface before release.
- Keep `sensitivity_run()` on hold. The options menu remains a proposal.
- Release and submission decisions require separate approval.
