// Prints brochure.html to brochure.pdf (US Letter, two pages) and page-1.png / page-2.png previews.
// Run from anywhere: node docs/brochure/make.js  (needs Playwright with Chromium, as in cloud sessions)
const { chromium } = require('playwright');
const path = require('path');
(async () => {
  const dir = __dirname;
  const url = 'file://' + path.join(dir, 'brochure.html');
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 816, height: 1056 }, deviceScaleFactor: 2 });
  await page.goto(url, { waitUntil: 'load' });
  await page.evaluate(() => document.fonts.ready);
  await page.pdf({ path: path.join(dir, 'brochure.pdf'), format: 'Letter', printBackground: true, preferCSSPageSize: true });
  const pages = await page.$$('section.page');
  for (let i = 0; i < pages.length; i++) await pages[i].screenshot({ path: path.join(dir, `page-${i + 1}.png`) });
  // Anything that spills past its page is reported, so nothing is cut off unnoticed.
  const spill = await page.evaluate(() => [...document.querySelectorAll('section.page')].map((p, i) => {
    const r = p.getBoundingClientRect(); let worst = 0;
    p.querySelectorAll('*').forEach(e => { const b = e.getBoundingClientRect(); if (b.height) worst = Math.max(worst, b.bottom - r.bottom, b.right - r.right); });
    return `page ${i + 1}: ${worst > 0.5 ? 'SPILLS ' + worst.toFixed(1) + 'px' : 'fits'}`;
  }));
  console.log(spill.join('\n'), `\npages: ${pages.length}`);
  await browser.close();
})();
