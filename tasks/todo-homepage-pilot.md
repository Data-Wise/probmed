# Dev homepage checks

## Local results on 13 December 2026

- [x] Baseline at 9f2054e passed 107 site expectations.
- [x] Final site tests passed 127 expectations, including planted defects.
- [x] Phone at 375 × 812 showed the model call at 703 px and a total
  height of 2,654 px. Four widths passed without clipping. The 720 px viewport
  also passed the 200% zoom simulation.
- [x] Confirmed the Yazd logo size and both linked status badges at 320,
  375, 768 and 1440 px. The badges stack at 320 px.
- [x] Checked light and dark colors, badge contrast and page width at
  320, 375, 390, 768, 992, 1200 and 1440 px. Manual theme choices persisted
  across pages and Auto followed system preference changes. All three
  homepage actions showed hover and keyboard focus in both themes.
- [x] The copied example reproduced 0.550 and 0.530–0.572. The browser
  matched the marker and interval positions at all four widths.
- [x] Checked switch links with and without JavaScript, focus, accessible
  labels and screenshots. All 152 Dev pages passed the internal crawler.
- [x] Lighthouse 13.8.0 reported accessibility 100 and SEO 63 on both builds.
  Layout shift measured 0 on the baseline and 0.016 after review. The Dev
  noindex directive explains the SEO deduction.
- [x] All 5,497 expectations passed. R CMD check using --no-manual
  returned zero errors, warnings and notes.

## Repeat locally

Use a disposable checkout for the build. Follow the Dev build settings
in the pkgdown workflow, including the breadcrumb and status-link rewrite.
Exclude AGENTS.md and CLAUDE.md from the disposable build tree. Keep
generated files outside tracked docs. Install Chrome, Node and the site
dependencies. Use the same tool versions on both sides of the comparison.

Set SITE_OUT to an empty absolute scratch directory. From the disposable
copy, build the shared root assets and 404 fixture before the Dev site.
The root fixture exercises the candidate template. Do not publish it.

```sh
Rscript -e 'pkgdown::build_home(override=list(
  destination=Sys.getenv("SITE_OUT"), development=list(mode="release")))'
Rscript -e 'pkgdown::build_site(preview=FALSE, override=list(
  destination=Sys.getenv("SITE_OUT"), development=list(mode="devel")))'
Rscript scripts/add-article-meta.R "$SITE_OUT/dev" vignettes
Rscript scripts/check-site-links.R "$SITE_OUT/dev"
python3 -m http.server 48732 --bind 127.0.0.1 --directory "$SITE_OUT"
```

Serve a second, unchanged Dev preview from the base revision on port
48731. In a separate terminal at the candidate repository root, run the
following with local test tools in a scratch directory. These tools do
not enter DESCRIPTION or the package archive.

```sh
export QA="$(mktemp -d)"
npm install --prefix "$QA" --ignore-scripts --no-audit --no-fund \
  lighthouse@13.8.0 playwright-core@1.66.0
export NODE_PATH="$QA/node_modules"
for port in 48731 48732
do
  "$QA/node_modules/.bin/lighthouse" "http://127.0.0.1:$port/dev/" \
    --chrome-flags="--headless" --quiet --output=json \
    --output-path="$QA/$port.json"
done
node scripts/check-homepage.cjs http://127.0.0.1:48732/dev/ \
  "$QA/screens" "$QA/48731.json" "$QA/48732.json"
```

Review the screenshots and tree.txt. The harness tests a 200% equivalent
viewport. Also use actual Chrome zoom at 200% to check reflow and verify
that both links stay within the window. The harness maps the shared 404
page's absolute asset requests to the local root fixture. Check the live
404 separately after any authorized release-site deployment.

The current Release 404 page still requests /probmed/NA. The candidate
uses pkgdown/extra.js to avoid that rewrite. A Dev deployment alone
cannot update the shared root page.
