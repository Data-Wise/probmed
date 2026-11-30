# Spec: probmed website redesign (V1)

Status: **draft, awaiting author approval.** No implementation starts before approval.
Plan (findings S1 to S9, stages 0 to 6): `tasks/plan-site-redesign.md`. Pattern source: medfit's
2026-11-29 site redesign (`medfit/planning/PROPOSAL-site-redesign-gap-analysis-2026-11-29.md`).

## Assumptions

1. The site stays pkgdown on Bootstrap 5, built from `_pkgdown.yml`, `README.qmd` and `vignettes/*.qmd`.
2. This is a presentation and navigation change. No R code, estimator, number, citation or scientific claim changes.
3. Deploy is unchanged (`.github/workflows/pkgdown.yaml`, `clean: false`, on `main` and `release`). Nothing deploys without separate authorization.
4. `docs/` (547 stale tracked build files) is out of this work. Local builds go to a destination outside the repo so tracked files are not touched.
5. Guards are written in R (testthat), the package's own language, not Python as in medfit.
6. Phone-screen targets use a 375 x 812 viewport, as medfit did.

## Objective

A first-time reader (an applied mediation analyst) can answer "is this the right package, and where do I start?"
within five seconds on any page, and reach a first working `pmed()` call within two clicks from the home page.
Success is measured against the Stage 0 baseline, not by taste.

## Tech stack

pkgdown (Bootstrap 5, bslib), quarto articles (`VignetteBuilder: knitr, quarto`), testthat 3e, R >= 4.1 for
tests, roxygen2 pinned at 7.3.3 (run `devtools::document()` only in an isolated library; 8.1.0 rewrites unrelated Rd).

## Commands

```bash
# work only in the worktree
cd /Users/davood/.git-worktrees/probmed/feature-site-redesign
# build the site outside the repo so tracked docs/ is untouched
Rscript -e 'pkgdown::build_site(preview = FALSE, override = list(destination = Sys.getenv("SITE_OUT")))'   # SITE_OUT=<scratch dir>
# regenerate the home page source (never hand-edit README.md)
quarto render README.qmd
# new guards
NOT_CRAN=true Rscript -e 'devtools::test(filter = "docs-site")'
Rscript scripts/check-site-links.R "$SITE_OUT"        # created in Stage 5
# before any PR
Rscript -e 'devtools::test()'
Rscript -e 'rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "error")'
```

## Project structure

```text
_pkgdown.yml                  navbar, theme, home metadata, reference index
README.qmd  (README.md)       home page source (README.md is generated)
vignettes/*.qmd               13 articles: front matter, lead, next action, breadcrumb
vignettes/start-here.qmd      new entry page (Stage 1)
pkgdown/extra.scss            new: fallback fonts, contrast, touch targets, reserved image space
scripts/check-site-links.R    new: internal-link crawler for a built site
scripts/add-article-meta.R    new: copy each article's description into <meta> after the build
tests/testthat/test-docs-site.R   new: one guard function per rule, each with a planted defect
tasks/                        plan, spec, todo
```

## Code style

Match the package: native pipe, namespaced calls, snake_case, internal helpers dot-prefixed. Each guard is a pure
function over text that returns a character vector of problems, so a planted defect is a one-line test.

```r
.menu_problems <- function(groups, max_links = 7L) {
  too_big <- names(groups)[lengths(groups) > max_links]
  if (length(too_big) == 0L) character() else paste("menu group over", max_links, "links:", too_big)
}

testthat::test_that("a menu group over the cap is reported", {
  testthat::expect_match(.menu_problems(list(Methods = as.list(1:8))), "Methods")
})
```

## Testing strategy

* New file `tests/testthat/test-docs-site.R`. Every rule has a planted-defect test that fails the guard.
* File-reading tests call `testthat::skip_on_cran()` and skip when `README.qmd` or `_pkgdown.yml` is absent
  (both are in `.Rbuildignore`, so they do not exist in the installed-package check).
* Visual and layout rules (contrast, layout shift, phone height) are measured on the built site and recorded in
  `tasks/plan-site-redesign.md`; they are not unit-tested.
* Docs-only changes need no change to the estimand gate (`test-pmed-estimand.R`); the full suite still runs before each PR.

## Boundaries

* **Always:** edit `README.qmd` and regenerate `README.md`; work and test in the worktree; keep the "Status and
  known limitations" section and the scoped MBCO coverage wording on the first screens; US English; commit per task
  with conventional messages.
* **Ask first:** adding any dependency (R or Python package, Node tool); touching `.github/workflows`,
  `DESCRIPTION`, `NAMESPACE` or `man/`; untracking or rebuilding `docs/`; editing code, output or prose inside a
  vignette's analysis chunks; moving any text that states a limitation or scope.
* **Never:** change `R/`, tests of estimator behavior, numbers, simulation results or citations; say or imply
  probmed is on CRAN or submitted; push, open a PR, merge, tag or deploy without authorization; force-push;
  commit built site output; weaken a failing test.

## Success criteria

Structure (each enforced by a guard in `test-docs-site.R`):

1. Home page (`README.qmd`) has at most 8 H2 sections; "Which function do I need?" starts within its first 60 lines; "Status and known limitations" is present within its first 120 lines.
2. Navbar has at most 8 top-level items; every menu group has at most 7 links; no emoji in menu labels; every article appears in exactly one menu entry.
3. `start-here` is the first entry of the Start menu and the home page links it in its first screen.
4. Every article has a `description:` in front matter, a "Use this when" lead, exactly one next-action block and a breadcrumb line.
5. `_pkgdown.yml` sets no Bootswatch theme and `font-size-base` is at least 1rem; both `.bak` files are gone.
6. No page, config or README text contains "on CRAN" or "submitted to CRAN".

Measured on the built site (recorded against the Stage 0 baseline):

7. Zero broken internal links from the crawler, and the planted broken link in a fixture is reported.
8. Mobile Lighthouse on home and `introduction`: accessibility at least 95 and not below baseline; layout shift at most 0.1; SEO not below baseline.
9. Home page at most 4 phone screens (about 3,250 px at 375 x 812).
10. Body, heading and code fonts compute to the configured Inter, Montserrat and Fira Code stacks, with no serif body font.
11. Navbar and version-label contrast at least 4.5:1.

Unchanged (verified by `git diff --stat` touching no `R/`, `tests/testthat/test-*` other than the new file, `man/` or `DESCRIPTION`): the package's code and exports.

## Out of scope (deferred)

* Hero band or card grid on the home page: held until the author chooses (open question 3).
* Untracking or rebuilding the stale `docs/` tree: a separate repo-hygiene decision.
* A scheduled weekly crawl workflow: needs a workflow change, so ask first.
* A five-reader "find the page for X" check: needs people and a release.
* Dark mode, search tuning, new content.

## Open questions

1. `docs/`: keep tracking it (rebuild) or untrack it? Deferred above; it does not block Stages 0 to 5.
2. Where do "Workflow Options" and "Advanced Features" go: fold into `introduction` and `cookbook`, or a short "More" table on the home page? Blocks Stage 2.
3. Hero band and card grid, or a plain home page? Blocks the home-page layout in Stage 2.
4. Is a Lighthouse CLI available locally? Not verified. Stage 0 confirms the tool; if absent, the Chrome DevTools audit is the fallback.
5. Is R as the guard language acceptable, or should the crawler be Python like medfit's?
