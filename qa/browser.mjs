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
    const choose = (text) => page.getByRole('checkbox', { name: text, exact: true });
    // Flutter merges adjacent static text into accessibility tree groups.
    const awaitOutput = async (...phrases) => {
      for (let n=0; n<40; n++) {
        const snapshot=await page.locator('body').ariaSnapshot();
        if (phrases.every(phrase => snapshot.includes(phrase))) return;
        await page.waitForTimeout(250);
      }
      throw Error('Expected recognition output: '+phrases.join(', ')+'; '+(await page.locator('body').ariaSnapshot()));
    };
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
    await awaitOutput('Recognized', 'TST-1234');
    await page.screenshot({ path: `artifacts/recognized-${width}.png` });
    // Select the second photograph and scan it.
    await page.mouse.move(width/2, 200);
    await page.mouse.wheel(0,-2500);
    const option=choose('Mercosul plate');
    await reveal(option,-1);
    await option.click();
    await reveal(run);
    await run.click();
    await awaitOutput('Recognized','TST1A34');
    await page.screenshot({path:`artifacts/photo-mercosur-${width}.png`});
    if(width===1200){
      await page.mouse.move(width/2,200);
      await page.mouse.wheel(0,-2500);
      const upload=page.getByRole('button',{name:/Upload a photo/i}).or(page.getByLabel('Upload a photo',{exact:true})).first();
      await reveal(upload,-1);
      const choosing=page.waitForEvent('filechooser');
      await upload.click();
      const chooser=await choosing;
      await chooser.setFiles('../assets/photos/legacy.jpg');
      // Upload must trigger OCR without an additional Run recognition click.
      for(let n=0;n<100;n++){
        const snapshot=await page.locator('body').ariaSnapshot();
        if(snapshot.includes('Recognized')&&snapshot.includes('TST-1234')&&snapshot.includes('Local neural OCR')&&snapshot.includes('localized plate characters'))break;
        if(n===99)throw Error('Upload OCR did not finish: '+snapshot);
        await page.waitForTimeout(500);
      }
      // Exercise the same local bridge with a deliberately generous manual crop.
      const cropResult=await page.evaluate(async()=>{
        const photo=await fetch('assets/assets/photos/legacy.jpg');
        const bytes=new Uint8Array(await photo.arrayBuffer());
        return window.recognizePlatePhoto(bytes, .36, .43, .67, .67);
      });
      assert.equal(cropResult,'TST-1234');
      console.log('PASS: uploaded real photo OCR and manual-crop regression');
    }
    assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), true);
    assert.deepEqual(errors, []);
    assert.deepEqual(external, [], 'The demo must not make third-party HTTP requests');
    console.log(`PASS: Chromium ${width}px — both photo readings, no third-party HTTP`);
    await page.close();
  }
} finally {
  await browser.close();
}
