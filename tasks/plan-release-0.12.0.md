# Plan: probmed 0.12.0

Spec: `tasks/SPEC-parallel-mbco-limits-2026-12-30.md` (approved and built, PR 291). The author asked on 2026-12-30 to prepare the release, without the repair for correlated mediators, which becomes 0.13.0.

**Not authorized:** the merge into `main`, the tag, the GitHub release and CRAN without the author's word.

- [x] Version, NEWS with three known problems, the interval article.
- [ ] Suite with medfit 0.29.0, 0.30.0 and CRAN's 0.21.3 (S7 from CRAN); `rcmdcheck --as-cran`; release gate; both sites.
- [ ] `Rscript scripts/parity-manuscript.R`; report every DRIFT row.
- [ ] `scripts/compare-builds.R` against 0.11.1. Expected: differences only in parallel `"mbco"` (limits, their diagnostics, the interval of the natural indirect effect) and new fields in `diagnostics$parallel` of the other parallel methods. Any other is a fault.
- [ ] Release pull request into `main`, hosted checks, adversarial review by Codex.
- [ ] On the author's word: merge commit, tag, GitHub release, live site, clean install, r-universe; close #248; merge `main` back into `dev` with 0.12.0.9000.
