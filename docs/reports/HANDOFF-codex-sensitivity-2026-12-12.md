# Handoff: probmed sensitivity analyses, statistical review and follow-up (2026-12-12)

Repo: /Users/davood/projects/r-packages/active/probmed (R package, S7 classes). Read CLAUDE.md and .STATUS first.
Branch: docs/outer-range-spec (from dev at 7a7cb95). PR #92 -> dev is open and NOT merged.

## Docs created and saved this session
| File | State | What it is |
|---|---|---|
| docs/specs/SPEC-pmed-outer-range-2026-12-12.md | committed 3254873, in PR #92 | Approved spec: class-A outer range for gaussian_cross_world (new range_outer property) |
| docs/reports/HANDOFF-codex-sensitivity-2026-12-12.md | committed on the same branch, in PR #92 | This handoff |

Nothing else was written. The API review and the statistical review exist only in the Claude session; their findings are summarized below.

## Existing docs to read (on dev, written earlier the same day)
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
2. Statistical review (read-only) against ~/projects/research/pmed/pmed.qmd and jrssb/jrssb.qmd (+ supplementary-material.qmd), by priority:
   - P1 The Gaussian A5 range [Phi(mu/2tau), 1] can never cross 0.5 (jrssb.qmd:161).
     The class-A range keeps joint A2 and drops both parts of A5. It is (L_G, 1] with L_G = 2Phi(|mu|/2tau) - 1 (jrssb.qmd:184; supplement Prop S1 :136).
     JOBS II: Gaussian [0.5049, 1] vs class A (0.0098, 1]. With mu/tau = 0.5: [0.5987, 1] vs (0.1974, 1].
   - P2 The residual correlation rho maps to A1(ii) + PAIRWISE A2 (pmed.qmd:337), not "joint A2".
     PROPOSAL:19, SPEC-front-door:64 and GRILL decision 10 are wrong.
     Both analyses retain joint A2, but there is no vocab key for that.
     Current code defects: sensitivity-catalog.R:24 and :48.
   - P3 The slice math in SPEC-pmed-coupling-methods is correct, except:
     - ":21 'upper end 1 when beta = 0'" is wrong: beta = 0 implies mu = 0, so P is flat at 0.5.
     - The point beta1 = 0, rho_M = 1 forces rho_Y = 1 (jrssb.qmd:161), so "held rho_Y = 0" is incoherent there.
     - Holding the other coupling at 0 is a modeling choice, not neutral: an NPSEM with independent errors sits at the (1,1) corner (jrssb.qmd:133).
     - Endpoint roots are touches, not tangents.
     - Codex's control case reproduces: each slice reaches at most 0.8413; the joint analysis at (0.75, 0.75) gives 0.9214.
   - P4 A threshold of 0.5 on residual_correlation equals the NIE sign change: valid but redundant.
     On the A5 routes it is never reached, so the output says nothing. A5 crossings should need an explicit threshold.
   - P5 A single front door keyed by mechanism alone is not scientifically defensible:
     - class A and the Gaussian analysis collide on the same A5 key set and the same fit;
     - the estimands differ (the offset routes are a ratio, gauge-pmed.R:292);
     - rho changes the margins, while the A5 couplings change only the coupling (pmed.qmd:669).

## Remaining (in the author's chosen order)
1. Merge PR #92 only when the author says "merge" (squash).
2. Settle the mu = 0 class-A range (supplement C.3), then update the spec.
3. Build range_outer test-first from the approved spec, on a feature branch (never code on dev).
   Reuse .pps_m2_range, .pps_fmt_range and the range branch of .pps_plot_spec in R/sensitivity-probability.R.
4. Relabel spec (P2), then the catalog code.
5. Revise the coupling-methods spec (P3). That spec's statistical review still blocks the front door.
6. Front door (B) stays ON HOLD. If it is revived, the request must name the dependence class/method and the estimand from the start.

## Holds and rules
- No CRAN or manuscript submission. The production-branch strip list needs the author's go-ahead.
- Manuscripts in ~/projects/research/pmed are read-only: no writes, commits or issues in other repos.
- Never write code on dev; ask before merging; no force-push. Use conventional commits; US English (except inside jrssb/).
- Check estimators against an exact closed form with a positive control, never against their own grid.
