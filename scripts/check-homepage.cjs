// Local Dev preview only. See tasks/todo-homepage-pilot.md for prerequisites.
const { chromium } = require('playwright-core');
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const [root, out, baseline, candidate] = process.argv.slice(2);
assert(/^http:\/\/127\.0\.0\.1:\d+\/dev\/$/.test(root) && out && baseline && candidate,
  'Usage: node scripts/check-homepage.cjs http://127.0.0.1:PORT/dev/ OUTDIR BEFORE.json AFTER.json');
fs.mkdirSync(out, { recursive: true });
const pages = ['', 'articles/start-here.html', 'reference/index.html', 'news/index.html', '../404.html'];
const anchors = ['probmed-', 'installation', 'quick-example', 'what-is-p_med',
  'which-function-do-i-need', 'learn-more', 'status-and-known-limitations', 'features', 'modern-estimands'];
const errors = new Set();
const cran = process.env.EXPECT_CRAN_VERSION ? [process.env.EXPECT_CRAN_VERSION] : [];

function scores(file) {
  const report = JSON.parse(fs.readFileSync(file, 'utf8'));
  assert(!report.runtimeError && new URL(report.finalDisplayedUrl).pathname === '/dev/');
  return {
    version: report.lighthouseVersion,
    accessibility: report.categories.accessibility.score,
    seo: report.categories.seo.score,
    cls: report.audits['cumulative-layout-shift'].numericValue,
    contrast: report.audits['color-contrast'].score,
  };
}

const before = scores(baseline);
const after = scores(candidate);
console.log({ before, after });
assert.equal(after.version, before.version);
assert(after.accessibility >= .95 && after.contrast === 1);
assert(Number.isFinite(after.cls) && after.cls <= .1);
assert(Number.isFinite(before.seo) && Number.isFinite(after.seo) && after.seo >= before.seo);

async function visit(page, suffix, js) {
  const response = await page.goto(root + suffix, { waitUntil: 'networkidle' });
  assert(response.ok(), response.url());
  await page.evaluate(() => document.fonts.ready);
  const links = page.locator('.pm-switch a');
  assert.equal(await links.count(), 2);
  for (const [i, tail] of ['', 'dev/'].entries()) {
    const a = links.nth(i);
    assert.equal(await a.getAttribute('href'), 'https://data-wise.github.io/probmed/' + tail);
    const box = await a.boundingBox();
    assert(await a.isVisible() && box.x >= 0 && box.y >= 0 &&
      box.x + box.width <= page.viewportSize().width && box.y < 812, suffix + ' switch');
    if (js) assert.equal(await a.getAttribute('aria-current'), (i === (suffix === '../404.html' ? 0 : 1)) ? 'true' : null);
  }
}

// Keep the browser checks independent of service availability and rate limits.
async function packageStatus(context, valid = true) {
  const respond = json => route => route.fulfill({
    json: valid ? json : {}, headers: { 'access-control-allow-origin': '*' }
  });
  await context.route('https://data-wise.r-universe.dev/api/packages/probmed?fields=Version',
    respond({ Version: '0.4.2' }));
  await context.route('https://api.github.com/repos/Data-Wise/probmed/actions/workflows/pkgdown.yaml/runs?branch=dev&per_page=1',
    respond({ workflow_runs: [{ head_branch: 'dev', status: 'completed', conclusion: 'failure' }] }));
}

async function checkThemes(browser) {
  const page = await browser.newPage({ colorScheme: 'light' });
  await packageStatus(page.context());
  const waitForTheme = mode => page.waitForFunction(expected =>
    document.documentElement.dataset.bsTheme === expected, mode);
  const pick = async mode => {
    const toggle = page.locator('.navbar-toggler');
    if (await toggle.isVisible() && !await page.locator('#dropdown-lightswitch').isVisible()) {
      await toggle.click();
      await page.locator('.navbar-collapse.collapse.show').waitFor();
    }
    await page.locator('#dropdown-lightswitch').click();
    await page.locator('[data-bs-theme-value="' + mode + '"]').click();
    if (await toggle.isVisible() && await toggle.getAttribute('aria-expanded') === 'true') {
      await toggle.click();
      await page.locator('.navbar-collapse').waitFor({ state: 'hidden' });
    }
  };
  await page.goto(root);
  for (const mode of ['dark', 'light']) {
    await page.emulateMedia({ colorScheme: mode });
    await waitForTheme(mode);
    for (const width of [320, 375, 390, 768, 992, 1200, 1440]) {
      await page.setViewportSize({ width, height: width === 1440 ? 960 : 844 });
      await page.evaluate(() => document.fonts.ready);
      const results = await page.evaluate(() => {
        function luminance(rgb) {
          return rgb.match(/\d+/g).slice(0, 3).reduce((sum, channel, i) => {
            const v = channel / 255;
            return sum + [.2126, .7152, .0722][i] *
              (v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4);
          }, .05);
        }
        const background = selector => getComputedStyle(document.querySelector(selector)).backgroundColor;
        const ratios = Array.from(document.querySelectorAll('.pm-badges a'), link => {
          const css = getComputedStyle(link);
          return luminance(css.color) / luminance(css.backgroundColor);
        });
        return { ratios, nav: background('nav.navbar'), code: background('#main pre'),
          width: document.documentElement.scrollWidth };
      });
      assert.equal(results.nav, 'rgb(29, 25, 70)');
      assert.equal(results.code, mode === 'dark' ? 'rgb(34, 40, 63)' : 'rgb(237, 245, 242)');
      assert(results.ratios.length === 2 && results.ratios.every(x => x >= 4.5));
      assert(results.width <= width, mode + ' overflow at ' + width);
      if ([390, 1440].includes(width)) {
        await page.screenshot({ path: path.join(out, mode + '-' + width + '.png') });
      }
    }
    for (const action of await page.locator('.pm-actions a').all()) {
      const background = () => action.evaluate(el => getComputedStyle(el).backgroundColor);
      const idle = await background();
      await action.hover();
      const hover = await background();
      await page.mouse.move(0, 0);
      await page.keyboard.press('Tab');
      await action.focus();
      assert.notEqual(hover, idle, mode + ' action hover');
      assert.equal(await background(), hover, mode + ' action focus');
      assert(await action.evaluate(el => el.matches(':focus-visible') &&
        getComputedStyle(el).outlineStyle !== 'none'));
      await action.evaluate(el => el.blur());
    }
  }
  await pick('dark');
  await waitForTheme('dark');
  await page.goto(root + 'reference/index.html');
  await waitForTheme('dark');
  await page.setViewportSize({ width: 390, height: 844 });
  await page.emulateMedia({ colorScheme: 'dark' });
  await pick('light');
  await page.goto(root);
  await waitForTheme('light');
  await pick('auto');
  await waitForTheme('dark');
  await page.emulateMedia({ colorScheme: 'light' });
  await waitForTheme('light');
  await page.close();
}


async function audit(browser) {
  await checkThemes(browser);
  // pkgdown emits just one 404 page, at the site root with absolute assets.
  async function localAssets(context) {
    const prefix = 'https://data-wise.github.io/probmed/';
    await context.route(prefix + '**', async route => {
      const asset = route.request().url().slice(prefix.length);
      const response = await context.request.get(new URL(root).origin + '/' + asset);
      await route.fulfill({ response, headers: {
        'content-type': response.headers()['content-type'],
        'access-control-allow-origin': new URL(root).origin,
      } });
    });
  }
  const ctx = await browser.newContext();
  await localAssets(ctx);
  await packageStatus(ctx);
  await ctx.grantPermissions(['clipboard-read', 'clipboard-write'], { origin: new URL(root).origin });
  const page = await ctx.newPage();
  function watch(tab) {
    tab.on('console', m => {
      if (['warning', 'error'].includes(m.type())) errors.add(m.text());
    });
    tab.on('pageerror', e => errors.add(e.message));
    tab.on('requestfailed', q => errors.add(q.url() + ' ' + q.failure().errorText));
    tab.on('response', r => { if (r.status() >= 400) errors.add(r.url()); });
  }
  watch(page);
  for (const width of [320, 375, 768, 1440]) {
    await page.setViewportSize({ width, height: 812 });
    await visit(page, '', true);
    const details = page.locator('aside .pm-package a');
    assert.deepEqual(await details.locator('span:last-child').allTextContents(),
      [...cran, '0.4.2', '≥ 4.1', 'MIT', 'Failed']);
    assert(await details.evaluateAll(links => links.every(a =>
      a.offsetWidth > 0 && a.scrollWidth <= a.clientWidth && a.getBoundingClientRect().right <= innerWidth)));
    const logo = page.locator('main img.logo');
    const size = width < 768 ? 110 : 155;
    const box = await logo.boundingBox();
    assert(box.width === size && box.height === size && await logo.evaluate(img =>
      img.naturalWidth === 1024 && img.naturalHeight === 1024), 'Yazd logo size');
    const badges = page.locator('.pm-badges a');
    assert.equal(await badges.count(), 2);
    const targets = ['technical-note-validation.html', 'modern-estimands.html#verification-status'];
    for (const [i, name] of ['pmed() core · stable', 'Modern estimands · experimental'].entries()) {
      const badge = badges.nth(i);
      assert.equal(await badge.innerText(), name);
      assert.equal(await badge.getAttribute('href'), 'articles/' + targets[i]);
      assert(await badge.isVisible() && await badge.evaluate(a => {
        const css = getComputedStyle(a);
        return parseFloat(css.borderRadius) > 10 && css.backgroundColor !== 'rgba(0, 0, 0, 0)' &&
          a.getBoundingClientRect().bottom < innerHeight;
      }), name);
    }
    const m = await page.evaluate(() => {
      const el = document.documentElement;
      const pre = document.querySelector('.pm-example pre');
      return { width: el.scrollWidth, height: el.scrollHeight, overflow: pre.scrollWidth - pre.clientWidth };
    });
    const call = page.locator('.pm-example pre a[href="reference/pmed.html"]');
    const start = page.getByRole('link', { name: 'Where to start', exact: true });
    const y = (await call.boundingBox()).y;
    console.log(width, m, 'pmed at', y);
    await page.screenshot({ path: path.join(out, 'home-' + width + '.png'), fullPage: true });
    assert(m.width <= width && m.overflow <= 1, 'horizontal overflow at ' + width);
    const scale = await page.locator('.pm-scale').evaluate(el => {
      const bar = el.getBoundingClientRect();
      const dot = el.querySelector('span').getBoundingClientRect();
      const ci = getComputedStyle(el, '::before');
      const tick = getComputedStyle(el, '::after');
      const low = parseFloat(ci.left);
      return [(dot.x + dot.width / 2 - bar.x) / bar.width, low / bar.width,
        (low + parseFloat(ci.width)) / bar.width, parseFloat(tick.left) / bar.width];
    });
    assert(scale.every((x, i) => Math.abs(x - [.55, .53, .572, .5][i]) < .001), 'scale positions');
    const release = page.getByRole('link', { name: 'Release documentation' });
    await release.focus();
    await page.keyboard.press('Tab');
    assert(await page.locator('.pm-switch a[aria-current]').evaluate(a =>
      a === document.activeElement && getComputedStyle(a).outlineStyle !== 'none'));
    if (width === 375) {
      assert(m.height < 3250 && y > 0 && y < 812 && (await start.boundingBox()).y < 812);
      for (const id of anchors) assert.equal(await page.locator('#' + id).count(), 1, id);
      fs.writeFileSync(path.join(out, 'tree.txt'), await page.locator('body').ariaSnapshot());
      const score = await page.locator('.pm-score').boundingBox();
      const pre = await page.locator('.pm-example pre').boundingBox();
      assert(score.y >= pre.y + pre.height, 'score should follow the example');
    }
    if (width === 1440) {
      const score = await page.locator('.pm-score').boundingBox();
      const pre = await page.locator('.pm-example pre').boundingBox();
      assert(score.x >= pre.x + pre.width, 'score should be beside the example');
      assert(await page.locator('.pm-example .btn-copy-ex').isVisible());
      await page.locator('.pm-example .btn-copy-ex').click();
      const code = await page.locator('.pm-example pre').textContent();
      assert.equal((await page.evaluate(() => navigator.clipboard.readText())).trim(), code.trim());
      fs.writeFileSync(path.join(out, 'example.R'), code.trim() + '\n');
    }
  }
  // 1440 x 900 at 200% browser zoom has a 720 x 450 CSS viewport.
  const zoom = await browser.newPage({ viewport: { width: 720, height: 450 }, deviceScaleFactor: 2 });
  watch(zoom);
  await packageStatus(zoom.context(), false);
  await visit(zoom, '', true);
  assert(await zoom.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
  assert.equal(await zoom.locator('#pm-build').innerText(), 'View runs');
  assert.equal(await zoom.locator('#pm-version').innerText(), 'Version');
  await zoom.screenshot({ path: path.join(out, 'zoom.png') });
  await page.setViewportSize({ width: 375, height: 812 });
  const plain = await browser.newPage({ javaScriptEnabled: false, viewport: page.viewportSize() });
  watch(plain);
  await localAssets(plain.context());
  for (const suffix of pages) {
    await visit(page, suffix, true);
    await visit(plain, suffix, false);
    if (!suffix) {
      assert(await plain.locator('.pm-example pre').isVisible());
      assert.equal(await plain.locator('aside .pm-package a[href]:visible').count(), 4 + cran.length);
    }
  }
  assert.deepEqual([...errors], []);
  require('node:child_process').execFileSync('Rscript',
    ['--vanilla', 'scripts/check-home-example.R', path.join(out, 'example.R')], { stdio: 'inherit' });
  console.log('Homepage checks passed');
}

(async () => {
  const browser = await chromium.launch({ channel: 'chrome' });
  try { await audit(browser); } finally { await browser.close(); }
})().catch(e => { console.error(e); process.exitCode = 1; });
