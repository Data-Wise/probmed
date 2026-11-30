# probmed website redesign plan (2026-11-30)

Branch `feature/site-redesign` (worktree `~/.git-worktrees/probmed/feature-site-redesign`, from `dev` f70424e).
Docs-only tier: one PR per stage into `dev`. **Plan only; nothing here is implemented, and nothing is
deployed or released without separate author authorization.** The scientific holds in `.STATUS` stand.

## Source of the pattern

medfit redesigned its site on 2026-11-29 (`medfit/planning/PROPOSAL-site-redesign-gap-analysis-2026-11-29.md`,
PRs #582 to #584). Its principles apply here: one door, five-second "am I in the right place", numbered paths,
nothing stale on the first screen, and a guard with a planted defect for every rule. This plan reuses the
pattern; it does not copy medfit's pages.

## Findings (evidence: `_pkgdown.yml`, `README.qmd`, live site fetched 2026-11-30)

| ID | Finding | Evidence |
|---|---|---|
| S1 | The home page is a README plus changelog: 15 H2 sections, 331 `README.qmd` lines. Governance (Contributing, References, Development notes) sits on the page, and four sections overlap (Features, Modern estimands, Workflow Options, Advanced Features). | live home H2 list; `README.qmd` headings |
| S2 | No entry page. Thirteen articles sit in one flat Vignettes menu (13 entries plus separators); a reader must pick among them. | `_pkgdown.yml` navbar |
| S3 | The Status menu has four external links with emoji labels, and one target (medfit `planning/ECOSYSTEM.md`) is an internal planning page that returned 503 in CRAN's URL check on 2026-11-30. Ecosystem is another external link. | `_pkgdown.yml` navbar |
| S4 | No per-article `<meta name="description">` (3 sampled articles have none). The home description is generic ("Modern S7-based architecture ... seamless integration") and names no task. | live pages; `_pkgdown.yml` `home:` |
| S5 | Articles carry no "Use this when" lead, next-action block or breadcrumb. | live pages |
| S6 | Bootswatch `litera` is still on and `font-size-base` is 0.925rem. medfit found litera set paragraphs in Georgia over the Inter base font. Not yet measured on probmed. | `_pkgdown.yml:5,16` |
| S7 | No `pkgdown/extra.scss`: no layout-shift, contrast or touch-target fixes. `pkgdown/extra.css.bak` and `docs/extra.css.bak` are leftovers. | file tree |
| S8 | No test or crawler covers the site. Nothing would catch a broken link or a stale claim on the first screen. | `tests/testthat`, `scripts/` |
| S9 | `docs/` holds 547 tracked generated files, last rebuilt 2026-06-12 (v0.2.0). The live site comes from `gh-pages`. Whether to keep tracking `docs/` is a repo-hygiene decision, separate from design. | `git ls-files docs` |

**Not measured yet:** Lighthouse scores, layout shift, contrast, phone page height, computed fonts. Stage 0 does that
before any change, so the redesign has a baseline.

## Hard constraints

* Do not change scientific wording. The MBCO coverage statement stays scoped to the reported finite design (no
  uniform guarantee); `near_double_null` language stays. `README.qmd` "Status and known limitations" stays on the
  first screens, not moved to a link.
* No page says probmed is on CRAN or submitted. v0.4.1 is the latest GitHub release.
* Edit `README.qmd`, never `README.md` (generated; the pre-commit hook is mtime-based).
* pkgdown deploy stays as is (`clean: false`, runs on `main` and `release`). No workflow or branch-protection change.
* Tests that read `README.qmd` or `_pkgdown.yml` must `skip_on_cran()` and skip when the file is absent: both are
  in `.Rbuildignore`, so they do not exist in the installed-package check.

## Stages

| Stage | Content | Gate (planted defect must fail it) | Size |
|---|---|---|---|
| 0 | Baseline. Build the site locally. Record mobile Lighthouse (accessibility, SEO, layout shift) on home and `introduction`, phone page height, computed body font, crawl of all internal links. Decide S9 (keep or untrack `docs/`). | n/a: measurement | S |
| 1 | Navigation (S2, S3). Add `start-here.qmd` as the first Start entry; group the 13 articles into 4 to 5 labeled menus of at most 7 links; drop emoji labels; replace the internal planning link; shrink Status to links that resolve. | menu guard fails on a group over 7 links, a dead external target, or an article in no menu | S |
| 2 | Home trim (S1). `README.qmd` to: tagline, install, one example, "Which function do I need?" as a card list, "Status and known limitations", "Learn more". Move Features, Workflow Options, Advanced Features, References, Contributing and Development notes to existing articles or the sidebar. | guard: home has at most 8 H2s, "Which function" within the first 60 lines, limitations section present | M |
| 3 | Article pages (S4, S5). Add `description:`, a "Use this when" lead, one next action and a breadcrumb to all 13 articles. Add a post-build step that copies each `description:` into `<meta>` (same pkgdown Quarto limit medfit documented; read `medfit/scripts/add-article-meta.R` and adapt). | guard: an article without any of the four fails | M |
| 4 | Theme (S6, S7). Drop `litera`; `font-size-base: 1rem`; add `pkgdown/extra.scss` for font fallbacks, navbar and version-label contrast (4.5:1), mobile touch targets and reserved image space; delete both `.bak` files. | guard: no Bootswatch theme; contrast ratios; logo and badge size rules present | M |
| 5 | Guards and crawler (S8). `tests/testthat/test-docs-site.R` for the rules above (skipped on CRAN), plus a link crawler script run on the built site. | each rule has a planted defect that fails | M |
| 6 | Re-measure on the local build and compare to stage 0. Deploy only when the author authorizes a merge to `main`; then crawl the live root and rerun Lighthouse. | scores recorded in this file | S |

## Verification per stage

Build with `pkgdown::build_site()` in a fresh session (roxygen pinned at 7.3.3 in an isolated library; roxygen 8.1.0
rewrites unrelated Rd files). Run `devtools::test(filter = "docs-site")` and the crawler. Record the commands,
counts and any failures in the PR body; judge failures against `dev`.

## Open decisions for the author

1. S9: keep tracking `docs/` (rebuild it) or untrack the generated output.
2. Stage 2: where Workflow Options and Advanced Features go (fold into `introduction` and `cookbook`, or keep a
   short "More" table on the home page).
3. A hero band or card grid like medfit's, or a plainer home page.
