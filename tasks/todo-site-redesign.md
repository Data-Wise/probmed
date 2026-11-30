# Task list: probmed website redesign

Source spec: `tasks/SPEC-site-redesign.md` (approved 2026-11-30). Plan and findings: `tasks/plan-site-redesign.md`.
Named `todo-site-redesign.md` because `tasks/todo.md` and `tasks/plan.md` hold the repair work and are not touched.
Worktree `~/.git-worktrees/probmed/feature-site-redesign`, branch `feature/site-redesign`.
Every task: write the failing guard first (red), then the change (green), then run the focused test.
Focused test: `NOT_CRAN=true Rscript -e 'devtools::test(filter = "docs-site")'`.
Build: `SITE_OUT=<scratch dir>; Rscript -e 'pkgdown::build_site(preview = FALSE, override = list(destination = Sys.getenv("SITE_OUT")))'`.
Nothing is pushed, opened as a PR, merged or deployed without the author's go-ahead.

## Phase A: baseline and tooling

- [x] **T1 Baseline measurement (S).** Build the site to `SITE_OUT`. Confirm the Lighthouse tool (CLI, else Chrome DevTools audit). Record mobile accessibility, SEO and layout shift for home and `introduction`, phone page height at 375 x 812, computed body/heading/code fonts, navbar contrast, and an ad hoc internal-link crawl.
  - Acceptance: numbers recorded in a "Baseline" section of `tasks/plan-site-redesign.md`; tool and version named.
  - Verify: `git status` shows no tracked file changed by the build (`docs/` untouched).
  - Files: `tasks/plan-site-redesign.md`. Depends on: none.
- [x] **T2 Test scaffold and the CRAN-claim guard (S).** Create `tests/testthat/test-docs-site.R` with a file-reading helper that calls `skip_on_cran()` and skips when `README.qmd`/`_pkgdown.yml` are absent. Add the guard for criterion 6 ("on CRAN" / "submitted to CRAN") with a planted defect.
  - Acceptance: guard passes on the current tree; the planted defect fails it. Any real hit in README, vignettes or config is reported to the author, not silently reworded.
  - Verify: focused test, and the helper skips under `NOT_CRAN=false`.
  - Files: `tests/testthat/test-docs-site.R`. Depends on: none.
- [x] **T3 Link crawler (S).** `scripts/check-site-links.R "<site dir>"` crawls internal links and fragments. Add a fixture test where a planted broken link and a planted missing fragment are both reported.
  - Acceptance: zero broken links on the T1 build, or each failure listed for triage; the fixture defects are caught (criterion 7).
  - Verify: run the script on `SITE_OUT`; focused test.
  - Files: `scripts/check-site-links.R`, `tests/testthat/test-docs-site.R`. Depends on: T1 (needs a build), T2.

### Checkpoint A
- [ ] Baseline recorded; two guards green with planted defects; crawler runs; tracked `docs/` unchanged. Author review before Phase B.

## Phase B: navigation

- [ ] **T4 Menu guards (S).** Red tests for criterion 2: at most 8 top-level navbar items, at most 7 links per menu group, no emoji in menu labels, every article in exactly one menu entry. Planted defects for each.
  - Acceptance: tests fail on the current `_pkgdown.yml` (emoji in the Status menu) for the right reason.
  - Verify: focused test shows the expected red.
  - Files: `tests/testthat/test-docs-site.R`. Depends on: T2.
- [ ] **T5 Start page and navbar regroup (M).** Add `vignettes/start-here.qmd` ("Where to start": three or four task-led routes, one next action). In `_pkgdown.yml`: Start menu first entry, vignettes regrouped into labeled menus of at most 7 links, emoji dropped, the internal `planning/ECOSYSTEM.md` link replaced or removed, Status trimmed to links that resolve.
  - Acceptance: T4 green; criterion 3 (start-here first in Start; home links it in its first screen is finished in T7); build succeeds; no article URL renamed.
  - Verify: focused test; build; crawler zero broken; check each external navbar target with `curl -I`.
  - Files: `vignettes/start-here.qmd`, `_pkgdown.yml`, `tests/testthat/test-docs-site.R`. Depends on: T3, T4.

### Checkpoint B
- [ ] Tests green, build clean, crawler zero broken, navbar reviewed in a browser at phone and desktop width. Author review.

## Phase C: home page

- [ ] **T6 Fold Workflow Options and Advanced Features into articles (M).** Move the README's "Workflow Options" and "Advanced Features" content into `vignettes/introduction.qmd` and `vignettes/cookbook.qmd` (author decision 2026-11-30). First check each chunk's `eval` setting; if any chunk runs and prints numbers, stop and ask (analysis chunks are ask-first).
  - Acceptance: every code example and sentence is preserved in its new home (diff review); no number, claim or limitation changes; README keeps a one-line pointer.
  - Verify: both articles build in a fresh R session; `git diff` reviewed line by line.
  - Files: `README.qmd`, `vignettes/introduction.qmd`, `vignettes/cookbook.qmd`. Depends on: Checkpoint B.
- [ ] **T7 Home trim with guards (M).** Red tests for criterion 1 (at most 8 H2s; "Which function do I need?" within 60 lines; "Status and known limitations" within 120 lines; start-here linked in the first screen). Then trim `README.qmd` to: tagline, install, one example, which function, status and limitations, learn more; move References, Contributing and Development notes to the sidebar or `.github/CONTRIBUTING.md`; regenerate `README.md` with `quarto render README.qmd`.
  - Acceptance: tests green; the limitations section and scoped MBCO coverage wording unchanged and still early; no CRAN claim; README.md generated, not hand-edited.
  - Verify: focused test; `git diff README.md` shows only the regeneration; build; phone height recorded against T1.
  - Files: `README.qmd`, `README.md`, `_pkgdown.yml`, `.github/CONTRIBUTING.md` (new, ask if one exists), `tests/testthat/test-docs-site.R`. Depends on: T6, T5.
- [ ] **T8 Task-led home description (XS).** Replace the generic `home: description` in `_pkgdown.yml` with one task-led sentence taken from existing README wording.
  - Acceptance: description names the task, no new claim. Verify: build; `<meta name="description">` on the built home page.
  - Files: `_pkgdown.yml`. Depends on: T7.

### Checkpoint C
- [ ] Home page at or under 4 phone screens, or the gap recorded; all guards green; limitations visible near the top. Author review of the home page.

## Phase D: article pages

- [ ] **T9 Article guard (S).** Red test for criterion 4 over all 13 articles: `description:` in front matter, "Use this when" lead, exactly one next-action block, a breadcrumb line. Planted defect for each.
  - Acceptance: fails on all 13 for the right reasons. Verify: focused test. Files: `tests/testthat/test-docs-site.R`. Depends on: Checkpoint C.
- [ ] **T10 Articles batch 1 (M).** `introduction`, `cookbook`, `parallel-mediation`, `confidence-intervals`, `sensitivity-analysis`: add the four elements. Wording comes from each article's existing text; no new scientific claim.
- [ ] **T11 Articles batch 2 (M).** `gauge-residual`, `incremental-pmed`, `modern-estimands`, `technical-note-estimand`, `technical-note-validation`: same.
- [ ] **T12 Articles batch 3 (S).** `lavaan-integration`, `mediation-integration`, `package-comparison` (and confirm `start-here` already complies): same.
  - Acceptance for T10 to T12: T9 green for that batch; chunks and results untouched; each article builds.
  - Verify: focused test; build the batch; crawler zero broken. Files: five, five, three. Depends on: T9. T10 to T12 are independent of each other.
- [ ] **T13 Meta-description script (S).** `scripts/add-article-meta.R` copies each article's `description:` into `<meta name="description">` and `og:description` after the build (read `medfit/scripts/add-article-meta.R` for the approach; adapt, do not edit medfit). Fixture test: escaping, idempotence, a page without `<title>` is an error.
  - Acceptance: on the built site every article page has the tag. Files: `scripts/add-article-meta.R`, `tests/testthat/test-docs-site.R`. Depends on: T10 to T12.
- [ ] **T14 Wire the script into the deploy workflow (XS, ask first).** Add the step to `.github/workflows/pkgdown.yaml` after the build and before deploy. Workflow changes are ask-first; without this the live site will not get the tags.
  - Acceptance: author approves the diff before it is made. Files: `.github/workflows/pkgdown.yaml`. Depends on: T13.

### Checkpoint D
- [ ] Article guard green on 13 of 13; build and crawler clean; T14 decision recorded. Author review of the new lead and next-action wording.

## Phase E: theme

- [ ] **T15 Theme guard and cleanup (S).** Red tests for criterion 5: no Bootswatch theme; `font-size-base` at least 1rem; `pkgdown/extra.css.bak` absent. Then drop `bootswatch: litera`, set `font-size-base: 1rem`, delete `pkgdown/extra.css.bak`. **`docs/extra.css.bak` stays** until the `docs/` decision (spec criterion 5 says both; this narrows it, and the spec should be amended).
  - Acceptance: tests green; computed fonts match the Inter/Montserrat/Fira Code stacks (measured, not assumed). Verify: focused test; build; browser check. Files: `_pkgdown.yml`, `pkgdown/extra.css.bak` (deleted), `tests/testthat/test-docs-site.R`. Depends on: Checkpoint D.
- [ ] **T16 `extra.scss` (M).** Add `pkgdown/extra.scss`: metric-matched fallback faces measured on this site, navbar and version-label contrast at least 4.5:1, mobile touch targets, reserved space for the logo and badges. A contrast-ratio guard computes the ratio from the declared colors; planted defects for a low-contrast pair and a missing size rule.
  - Acceptance: layout shift at most 0.1 and contrast at least 4.5:1 on the built site; no horizontal scroll at 375 px. Verify: focused test; Lighthouse and browser measurement. Files: `pkgdown/extra.scss`, `tests/testthat/test-docs-site.R`. Depends on: T15.

### Checkpoint E
- [ ] All guards green; measured theme criteria met or the gap recorded. Author review at phone and desktop width.

## Phase F: close-out

- [ ] **T17 Re-measure and verify (S).** Rerun the T1 measurements; fill a "Result" table against the baseline for success criteria 7 to 11; run `devtools::test()` and `rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "error")` in the worktree; confirm `git diff --stat dev...` touches no `R/`, `man/`, `DESCRIPTION` or other test files.
  - Acceptance: results recorded with counts; any failure judged against `dev`. Files: `tasks/plan-site-redesign.md`, `.STATUS`. Depends on: Checkpoint E.

### Checkpoint F (author)
- [ ] The author decides on a PR to `dev`. Deploy happens only from `main` after separate authorization; then crawl the live root and rerun Lighthouse (stage 6 of the plan).

## Risks

| Risk | Impact | Mitigation |
|---|---|---|
| Moving README content (T6) drops or changes a statement | High | line-by-line diff review; stop if a chunk prints numbers |
| Trimming the home page hides the scoped coverage wording or limitations | High | guard requires the limitations section within 120 lines; wording is moved verbatim |
| Dropping `litera` shifts the look site-wide | Med | measure before and after; review at phone and desktop width at Checkpoint E |
| New article lead text drifts from the science | Med | take wording from existing text; author reviews at Checkpoint D |
| Guards read `README.qmd`/`_pkgdown.yml`, absent in the installed-package check | Med | `skip_on_cran()` and skip when absent (T2) |
| The meta script does nothing unless the workflow runs it | Med | T14, with the author's approval |
| `README.md` hand-edited, or the pre-commit mtime hook misfires | Low | edit `README.qmd` only; regenerate with `quarto render` |

## Open items

* Lighthouse tool is unconfirmed until T1.
* `docs/extra.css.bak` and the stale tracked `docs/` wait for the author's `docs/` decision.
