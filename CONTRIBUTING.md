# Contributing to probmed

Bug reports and feature requests go to the [issue
tracker](https://github.com/data-wise/probmed/issues).

## How the site and checks run

Hosted R-CMD-check (macOS, Windows, and Ubuntu on R release, devel, and
oldrel-1) runs on pull requests to `main` and is the required check.
GitHub Actions also publishes the website on `main`; coverage is run
manually.

The home page is generated: edit `README.qmd`, then run
`quarto render README.qmd`. Site structure rules are tested in
`tests/testthat/test-docs-site.R`.
