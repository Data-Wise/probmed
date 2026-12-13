# Dev homepage implementation

[Approved scope](SPEC-homepage-pilot.md) · [Verification](todo-homepage-pilot.md)

Use pkgdown's index precedence to leave the GitHub README and badges
intact. Preserve the existing navbar and metadata. Keep all new style
rules local to the example. No package dependencies or workflow edits.

1. Capture the existing Dev homepage and docs-site baseline. Add source
   tests and confirm that an absent page fails in a checkout. Skip only
   where the site sources are unavailable or CRAN rules require it.
2. Supply the homepage with one copyable example and a readable scale.
   Run the actual example in an isolated R process. Check the displayed
   estimates, anchors, guide paths and seeded output before browser QA.
3. Build in scratch space using Dev routing. Compare with the baseline
   using the same Chrome and Lighthouse versions. The browser audit and
   package checks can run independently after the source checks pass.
   Review the rendered pages and rerun affected checks after corrections.

Keep test tooling outside the package. Before a future Dev-to-main
integration, review the channel, installation target and sensitivity
links together. The Dev index takes precedence over the release README
if copied unchanged. No integration or deployment in this pilot.
