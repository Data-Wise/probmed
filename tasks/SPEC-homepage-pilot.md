# probmed Dev homepage pilot

Approved for local implementation, 13 December 2026. Extends the
[site redesign](SPEC-site-redesign.md) for the Dev homepage only.

## Objective

An applied analyst can run one complete example, read its score and find
a relevant guide without first choosing among estimators. At 375 × 812,
the first call began at 4,050 px on Dev and 705 px in the prototype.
The measurements below apply to the rendered pkgdown site.

## Acceptance goals

1. Show the channel, a short question and “Where to start” on the first
   screen. With installation collapsed, the first visible `pmed(` call
   starts before 812 px and total height stays below 3,250 px at 375 × 812.
   Include navbar, sidebar and footer in measurements.
2. Offer Dev installation with `ref = "dev"` and dependency guidance.
   A reader with the package installed can copy the complete example in
   one action. Include setup, simulated data, fit and print in one block.
   Keep the code selectable without JavaScript.
3. Show the estimate and 95% interval beside the example on desktop and
   below it on phones. Use a full 0–1 scale with a neutral tick at 0.5.
   Supply equivalent text. Compare M(1) with M(0) at treatment 1.
   Higher counts as 1, ties as half and lower as 0. Neutral scores can
   mask individual shifts. Avoid claims about the fraction helped.
4. Replace the duplicate directories with four paths covering model fit,
   intervals, sensitivity and experimental estimands. Link the stable
   core to validation and experimental methods to verification and
   boundary guidance. Preserve missing-data advice and status anchors.
   Distinguish mean-share tipping bias from Dev probability scenarios.
5. Keep Release and Dev reachable outside the collapsed menu with
   keyboard and JavaScript disabled. Use real links. With scripts on,
   indicate the current path. Preserve search, licensing, citation,
   article breadcrumbs and existing homepage fragment destinations.

## Source and style

Use pkgdown on Bootstrap 5 with the existing theme and scoped styles in
`pkgdown/extra.scss`. Use its preferred `pkgdown/index.md` for the site.
Keep GitHub's `README.qmd`, generated README and badge markers intact.
Retain plain headings, readable code, text labels and visible focus.
Use the existing seeded model and native R conventions, for example
`result <- pmed(...)` followed by `print(result)`.

## Regression harness

- Extend the R guards in `scripts/site-guards.R` and testthat cases in
  `tests/testthat/test-docs-site.R`. Preserve README coverage. Require
  failing fixtures for a missing setup, wrong branch, blanket stability
  claim, lost status anchor and incorrect score or interval.
- Execute the displayed example in an isolated R session against the
  checkout. Compare rounded output and figure coordinates with the same
  fit. The baseline is 0.550, 95% CI 0.530–0.572 with seed 123 for data,
  seed 42 for 1,000 parametric bootstrap draws. Flag drift for review.
- Provide a repeatable local browser check under `scripts/` using an
  isolated browser and an explicit preview root. Report measured values
  and fail on regressions or missing required inputs. Cover 320, 375,
  768 and 1440 px, keyboard focus, 200% zoom, copy contents, channel
  links and no horizontal clipping. Check switch visibility on an
  article, reference, news and 404 as well as home.
- Inspect screenshots, accessibility tree, console and network.
  Require text contrast ≥4.5:1, accessibility ≥95, CLS ≤0.1 and no SEO
  regression against the same local baseline. Report unavailable audits
  separately. Confirm old fragments and internal links resolve.

## Local verification commands

Run from the feature checkout with the repository dependencies available.
Keep output outside tracked docs. The browser command belongs in the
harness documentation once implemented.

```sh
export SITE_OUT="$(mktemp -d)"
NOT_CRAN=true Rscript -e 'devtools::test(filter="docs-site", stop_on_failure=TRUE)'
Rscript -e 'pkgdown::build_site(preview=FALSE, override=list(
  destination=Sys.getenv("SITE_OUT"), development=list(mode="devel")))'
Rscript scripts/check-site-links.R "$SITE_OUT/dev"
Rscript -e 'devtools::test(stop_on_failure=TRUE)'
Rscript -e 'rcmdcheck::rcmdcheck(args="--no-manual", error_on="error")'
git diff --check
```

## Boundaries

Always validate the built artifact and record failures. Ask before
changing CI, dependencies or public branches. Keep the harness local to
probmed. Leave package behavior, global instructions, Release, production
and CRAN untouched. Defer reference regrouping and matching-page switching
until the homepage pilot has been evaluated.

## Open questions

None beyond approval of this scope.
