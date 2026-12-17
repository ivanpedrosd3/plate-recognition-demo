import assert from 'node:assert/strict';
import { mkdir } from 'node:fs/promises';
import { chromium } from 'playwright';

assert.equal(process.env.GITHUB_ACTIONS, 'true', 'Run in the isolated CI runner, not the shared personal browser.');
const browser = await chromium.launch({ headless: true });
await mkdir('artifacts', { recursive: true });
try {
  for (const width of [320, 390, 1200]) {
    const page = await browser.newPage({ viewport: { width, height: 880 } });
    const errors = [];
    const external = [];
    page.on('pageerror', error => errors.push(String(error)));
    page.on('request', request => {
      if (!request.url().startsWith('http://127.0.0.1:8042/') &&
          /^https?:/.test(request.url())) external.push(request.url());
    });
    await page.goto('http://127.0.0.1:8042/plate-recognition-demo/');
    const label = (text) => page.getByText(text, { exact: true }).or(page.getByLabel(text, { exact: true })).first();
    const reveal = async (locator, direction=1) => {
      for (let attempt=0; attempt<12; attempt++) {
        if (await locator.count()) {
          const box = await locator.boundingBox();
          if (box && box.y>=0 && box.y+box.height<880) return;
        }
        await page.mouse.move(width/2, 500);
        await page.mouse.wheel(0,direction*560);
        await page.waitForTimeout(180);
      }
      await locator.waitFor({ timeout: 5000 });
    };
    await page.locator('flt-glass-pane').waitFor({ state: 'attached', timeout: 60000 });
    const run = page.getByRole('button', { name: /Run recognition/i }).or(page.getByLabel('Run recognition', { exact: true })).first();
    await page.waitForTimeout(1200);
    await page.screenshot({ path: `artifacts/initial-${width}.png` });
    console.log('Accessibility tree:', (await page.locator('body').ariaSnapshot()).slice(0, 2000));
    await reveal(run);
    await run.click();
    await reveal(label('DEMO42'));
    await label('DEMO42').waitFor({ timeout: 15000 });
    await page.screenshot({ path: `artifacts/recognized-${width}.png` });
    // On narrow screens the canvas scrolls internally; wheel to the inputs again.
    await page.mouse.move(width/2, 200);
    await page.mouse.wheel(0,-2500);
    const missing = label('No plate');
    await reveal(missing,-1);
    await missing.click();
    await reveal(run);
    await run.click();
    await reveal(label('No plate detected'));
    await label('No plate detected').waitFor({ timeout: 15000 });
    assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), true);
    assert.deepEqual(errors, []);
    assert.deepEqual(external, [], 'The demo must not make third-party HTTP requests');
    console.log(`PASS: Chromium ${width}px — recognition, missing plate, no third-party HTTP`);
    await page.close();
  }
} finally {
  await browser.close();
}
