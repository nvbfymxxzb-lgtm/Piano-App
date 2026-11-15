// Prints every bundled song as a proof sheet PDF.
// Usage: node tools/proof-sheets/make.js <songs.json from build> <output.pdf>
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
(async () => {
  const songs = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 816, height: 1056 } });
  const errors = [];
  page.on('pageerror', e => errors.push(String(e)));
  await page.goto('file://' + path.resolve(__dirname, 'proof.html'));
  const today = new Date().toISOString().slice(0, 10);
  const n = await page.evaluate(([songs, today]) => render(songs, today), [songs, today]);
  await page.pdf({ path: process.argv[3], format: 'Letter', printBackground: true, margin: { top: '14mm', bottom: '14mm', left: '12mm', right: '12mm' } });
  await browser.close();
  if (errors.length) { console.error(errors); process.exit(1); }
  console.log(`${n} songs written to ${process.argv[3]}`);
})();
