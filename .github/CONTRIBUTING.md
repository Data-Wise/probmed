# Contributing to probmed

Bug reports and feature requests go to the [issue tracker](https://github.com/data-wise/probmed/issues).

## How the site and checks run

Hosted R-CMD-check (macOS, Windows, and Ubuntu on R release, devel, and
oldrel-1) runs on pull requests to `main`. The required checks on `main` are
`ubuntu-latest (release)` and `release-gate`. GitHub Actions also publishes the
website on pushes to `main` and `dev`; coverage is run manually.

The site home page is `pkgdown/index.md`: edit that file. `README.md` is the page
GitHub shows and is generated from `README.qmd`: edit `README.qmd`, then run
`quarto render README.qmd`. The Dev site build rewrites a few sentences of the
home page (`scripts/apply-dev-flavor.R`), so write them in the release wording.
Site structure rules are tested in `tests/testthat/test-docs-site.R`.
