// Draws MusicXML files with the app's own notation page (OpenSheetMusicDisplay, as the practice screen uses it).
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
const [page, outDir, width, height, zoom, ...files] = process.argv.slice(2);
(async () => {
  const browser = await chromium.launch();
  const p = await browser.newPage({ viewport: { width: +width, height: +height }, deviceScaleFactor: 2 });
  await p.goto('file://' + page);
  for (const f of files) {
    const xml = fs.readFileSync(f, 'utf8');
    const info = await p.evaluate(([x, z]) => window.notation.load(x, z, 0.75), [xml, +zoom]);
    await p.waitForTimeout(300);
    const out = path.join(outDir, path.basename(f).replace('.musicxml', '.png'));
    await p.screenshot({ path: out, fullPage: true });
    console.log(out, JSON.stringify(info).slice(0, 120));
  }
  await browser.close();
})();
