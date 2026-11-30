# Release plan: probmed v0.4.2 (GitHub release only)

Authorized by the author 2026-11-30: "I authorize release". **Interpreted as the GitHub release v0.4.2 only.**
Not authorized and not part of this plan: CRAN submission, the pmed manuscript (it goes to arXiv from its own repo),
any claim that the modern estimands are verified. Phase 8 stays NO-GO; I7 and #47 stay held.

Order follows the project rule: bump, PR, merge, GitHub release, verify. Homebrew does not apply.

## Facts checked 2026-11-30 (read-only)

| Check | Result |
|---|---|
| `DESCRIPTION` version on `dev` | 0.4.2 (no `.9000`, so nothing development-only reaches `main`) |
| Latest tag and release | `v0.4.1` (Latest, 2026-10-22) |
| Old-version grep | Remaining `0.4.1` hits are history ("latest release", "since 0.4.1"); two lines need a release-time edit (R1, R2 below) |
| `dev` vs `main` | 56 commits ahead; includes R/ compatibility fixes, the site redesign (#72) and Phase 8 notes |
| PR #73 (`dev` to `main`) | open, hosted matrix running (macOS, Windows, Ubuntu release, devel, oldrel-1) |
| Local `R CMD check --as-cran` at `e3308ae` | 1 NOTE (new submission and the not-yet-deployed `start-here` link), 0 errors, 0 warnings |

## Steps

Each step ends with a check. Stop and report at any failure; do not retry blindly.

### Before the merge

- [ ] **R1. NEWS wording.** Change "GitHub-only bug-fix release candidate." to "GitHub-only bug-fix release." and add the experimental labeling and the corrected FIML wording as bullets (docs-only; no code claim). Check: `git diff NEWS.md` is wording only.
- [ ] **R2. `CLAUDE.md` version line.** "Version: 0.4.2 candidate. The latest published GitHub release is 0.4.1." becomes the 0.4.2 release line once the release exists, so do this after R7, not before.
- [ ] **R3. `.STATUS`.** Add a dated entry for the release and update `next:`. Check: no stale "candidate" wording.
- [ ] **R4. Hosted matrix green on PR #73's head.** All five jobs pass. Check: `gh pr checks 73`. If anything fails, fix on `dev` and re-run; do not merge red.
- [ ] **R5. Release notes drafted.** Plain text in the scratchpad: what changed (compat fixes, medfit floor, site), what did not (no estimator change), the experimental status of the modern estimands, "not on CRAN". No claim beyond NEWS. Leak scan: no secrets, no destructive git commands as plain text.

### Merge

- [ ] **R6. Merge PR #73 into `main` with a merge commit** (dev to main is merge-commit, not squash; never delete `dev`). Check: PR state `MERGED`; `main` head equals the merge commit. The push to `main` triggers the pkgdown deploy; note its run id.
- [ ] **R7. Verify `main` CI.** Per the rule, confirm the checks on `main` are green before tagging. A non-substantive check stuck pending over 3 minutes with all substantive checks green may be merged with `--admin`, but only for a pending check, not a failing one.

### Release

- [ ] **R8. Tag and GitHub release `v0.4.2`** from the `main` merge commit with the R5 notes (`gh release create v0.4.2 --target main`). Not marked pre-release; v0.4.1 stops being Latest. Check: `gh release view v0.4.2`; tag commit equals `main` head; the release triggers the pkgdown release deploy.

### Verify after release

- [ ] **R9. Site deploy.** The pkgdown run on `main` and on the release succeeded. Check the live site: home has the experimental badge, `modern-estimands.html#verification-status` exists, `package-comparison.html` no longer says "Handles FIML", `articles/start-here.html` returns 200, version shown is 0.4.2. Run `scripts/check-site-links.R` on a fresh build, or a crawl of the live root.
- [ ] **R10. Install check.** A clean install of `v0.4.2` from GitHub into a scratch library resolves `medfit` from CRAN and runs a `pmed(method = "plugin")` call. Check: version prints 0.4.2.
- [ ] **R11. Record and sync.** `CLAUDE.md` version line (R2), `.STATUS` with the release URL and run ids, `tasks/plan-cran-prep.md` note that CRAN remains unauthorized. Commit on `dev` with a regular push.

## Rollback

Nothing here is force-pushed. If R9 or R10 fails: leave the release in place, mark it clearly in `.STATUS`, fix on `dev` and ship 0.4.3. Delete a bad release and tag only on the author's say-so, since users may already have installed it.

## Out of scope (stays held)

CRAN submission (win-builder pending; P7 vignettes on CRAN machines, P8 `Description` field, final `cran-comments.md`); the manuscript; Phase 8, I7, #47; any change to the modern estimators.
