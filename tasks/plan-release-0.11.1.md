# Plan: probmed 0.11.1

Spec: `tasks/SPEC-0.11.1-2026-12-29.md` (approved and built, PR 288). The author asked on 2026-12-29 for the release pull request, a review of the final code, and an audit of the website.

**Not authorized:** the merge into `main`, the tag, the GitHub release and CRAN without the author's word.

- [x] Website audit by Codex: 79 code blocks run, all printed numbers match. Outdated or missing statements corrected in the articles, the home page and the help.
- [x] Checks on macOS, 2026-12-29, R 4.6.2 (after them only comments, help text and one article sentence changed): suite with medfit 0.30.0, 13,733 passed, 0 failed, 1 skipped; with 0.21.3 from CRAN, 12,629 passed, 0 failed, 24 skipped. `rcmdcheck --as-cran`, tests run separately: 0 errors, 0 warnings, 1 note (new submission). Release gate and both sites pass. Parity: 0 accuracy FAIL, 2 DRIFT (both bootstrap limits). `compare-builds.R`: 332 calls, no differences.
- [x] Review by Codex: the candidate failed with four majors, all fixed; the recheck of the fixes passed.
- [x] Release pull request into `main` (PR 289); all eight hosted checks green on ccf660de.
- [x] Released 2026-12-29 on the author's word: merged as 247d2364, tag and GitHub release v0.11.1, live site shows 0.11.1 with the new section, clean install from the tag stops on the hidden product and gives 0.6009 for `X * M + C`. This branch merges `main` back into `dev`. #247 closed. r-universe still served 0.11.0 right after the release.

**Left for later:** the message can name one covariate too many next to a nearly collinear covariate and a very large offset.

**Moved on:** S1, S2 and piece M of `tasks/plan-release-0.11.0.md` stay with 0.12.0.
