# GRILL: parity gate T5 (scripts/parity-manuscript.R), 2026-12-19

Target: `tasks/SPEC-parity-t5-2026-12-19.md` (rev 3). Ledger appended per resolved branch.

## Decisions

**D1. Baseline for the seeded drift rows.** Pin the values current probmed produces (`pmed_cont` 0.67980000, `pmed_bin` 0.62935000; seed 2024, default `n_sim`, the manuscript's recoding of `x`) with provenance (dev sha, medfit, RMediation, probmed versions, `RNGkind()`), and print the RENV-NOTES values (0.67776800, 0.62684835) as "known, unexplained". Recommended and accepted. Consequence accepted: the script cannot explain the disagreement; that is a follow-up in the manuscript repo (read-only here).

**D2. Where Layer B runs.** A manual release step, recorded in the release-plan checklist (next `tasks/plan-release-*.md`, which later plans copy) and in `CLAUDE.md`'s Release gate section. Recommended and accepted. Consequence accepted: it runs only on the maintainer's machine (macOS arm64), so the 1e-6 MBCO ceiling stays unmeasured on Linux and Windows, and the step can be forgotten.

**D3. Grounding the MBCO likelihood.** A bounded raw-data profile cross-check: the constrained MLE at each limit from the raw recoded `memory_exp` (lm residuals plus base `optim`), LR within 1e-6 of `qchisq(0.95, 1)`. Recommended and accepted. Consequence accepted: a second likelihood implementation to maintain; a bug there reads as a false FAIL, so it needs its own planted-defect check.

**D4. Licence of `memory_exp`.** The script loads the installed `RMediation::memory_exp` at runtime and ships no data rows; its header cites RMediation (GPL >= 3) and the MacKinnon et al. 2018 supplement. Recommended and accepted. Not a legal conclusion; the risk is low and reversible (delete the script). Summary constants in `helper-parity.R` are unchanged.

**D5. Release trigger.** No 0.6.2 release for doc, registration and parity work alone. Land `fix/0.6.2-patch` and the T5 work on `dev` by PR; cut a release only for a user-visible reason (the GLS decision or a #47 fix). Recommended and accepted. Consequence accepted: the wrong 0.5.0 NEWS sentence stays in the shipped 0.6.1 package notes until then. This supersedes the "0.6.2 patch scope" label used earlier in the session.

## Open Questions

- Why do the RENV-NOTES baselines (0.67776800, 0.62684835) differ from current probmed under the same seed-2024 calls? Manuscript repo, read-only here.
- MBCO 1e-6 ceiling: measured on macOS arm64 only (D2 keeps Layer B manual, so Linux and Windows stay unmeasured).
- GLS parallel stop: widen the check or document it; needs its own adversarial review.
- #47 null-cell coverage: needs a Hopper pilot via `sbatch`.
