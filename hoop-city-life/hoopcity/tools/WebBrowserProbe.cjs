// Browser-engine smoke test, not an iOS-device test.
const { chromium, webkit } = require('playwright');
const { PNG } = require('pngjs');
const fs = require('fs');
(async () => {
  let failures = 0;
  for (const [name, type] of [['chromium', chromium], ['webkit', webkit]]) {
    let browser;
    try {
      browser = await type.launch({ headless: false, ...(name === 'chromium' ? { args: ['--no-sandbox', '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] } : {}) });
      const context = await browser.newContext({ viewport: { width: 844, height: 390 }, deviceScaleFactor: 2, hasTouch: true,
        ...(name === 'webkit' ? { userAgent: 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1' } : {}) });
      const page = await context.newPage();
      const logs = [];
      page.on('pageerror', e => logs.push('PAGEERROR ' + e.message));
      page.on('console', m => { if (m.type() === 'error') logs.push('ERROR ' + m.text()); });
      await page.goto('http://127.0.0.1:8765/game/?quality=sharp', { waitUntil: 'domcontentloaded' });
      await page.waitForFunction(() => !document.querySelector('#status'), null, { timeout: 120000 });
      await page.waitForTimeout(5000);
      await page.touchscreen.tap(400, 200);
      // Allow repeated audio/render frames; a single startup frame is not a
      // stability test, and WebKit may terminate its page after initialization.
      await page.waitForTimeout(20000);
      const box = await page.locator('canvas').boundingBox();
      if (!box || box.width < 100 || box.height < 100) throw new Error('Missing or tiny game canvas');
      const shot = await page.screenshot({ path: `/tmp/${name}-game.png` });
      const png = PNG.sync.read(shot);
      const colors = new Set();
      for (let y = 0; y < png.height; y += 15) for (let x = 0; x < png.width; x += 15) {
        const i = (png.width * y + x) * 4;
        colors.add(`${png.data[i] >> 4},${png.data[i + 1] >> 4},${png.data[i + 2] >> 4}`);
      }
      if (colors.size < 8) throw new Error(`Game screen appears blank (${colors.size} colors)`);
      if (logs.some(x => /SCRIPT ERROR|Parse Error|PAGEERROR|WebGL context lost/i.test(x))) throw new Error(logs.join('\n'));
      if (name === 'webkit' && await page.evaluate(() => window.devicePixelRatio) !== 2) throw new Error('iPhone sharp mode did not retain 2x resolution');
      await page.evaluate(() => document.querySelector('canvas').dispatchEvent(new Event('webglcontextlost', { cancelable: true })));
      if (!(await page.locator('#iphone-recovery').isVisible())) throw new Error('WebGL recovery message not shown');
      console.log(`${name}: PASS, canvas ${Math.round(box.width)}x${Math.round(box.height)}, ${colors.size} sampled colors, recovery message displayed`);
      if (logs.length) console.log(logs.join('\n'));
      await context.close();
    } catch (e) {
      failures++;
      console.error(`${name}: FAIL ${e.stack || e}`);
    } finally { if (browser) await browser.close(); }
  }
  fs.writeFileSync('/tmp/web-probe-result.txt', failures ? 'FAILED\n' : 'PASSED\n');
  process.exitCode = failures ? 1 : 0;
})();
