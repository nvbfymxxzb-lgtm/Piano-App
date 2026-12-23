// Checks the short pages "Hear the difference" draws, in a real browser: every note the app follows or marks is found,
// the mark is on it, the bars around the one being heard are dimmed and that bar is not, and its line is whole on screen.
// Run: .build/debug/pianotool export-comparisons <folder> && node tools/notation-test/comparison.js <folder> [screenshot folder]
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

// As ComparisonView asks for them: zoom 1.25 (0.95 under 500 points wide), fitted down to 0.6. The heights are its
// music area in the sheet of an 11-inch iPad and in a narrow window.
const WINDOWS = [{ name: 'wide', width: 704, height: 230, zoom: 1.25 }, { name: 'narrow', width: 400, height: 200, zoom: 0.95 }];
const FIT = 0.6;

async function check([xml, want, zoom, fit]) {
  const n = window.notation;
  const info = await n.load(xml, zoom, fit);
  if (info.type !== 'loaded') return ['not drawn: ' + JSON.stringify(info)];
  const bad = [];
  const missing = want.keys.filter(k => !n.keyElements(k).length);
  if (missing.length) bad.push('notes not found: ' + missing.slice(0, 5).join(' '));
  for (const [state, keys] of Object.entries(want.marks)) n.mark(keys, state);
  if (!Object.values(want.marks).flat().length) bad.push('nothing marked');
  // The marker passes over each marked moment; as ComparisonPlayer does, its marks are put back, on the whole chord.
  const colours = k => n.keyElements(k).map(e => e.innerHTML + (e._ptMark ? e._ptMark.textContent : '')).join();
  const marked = Object.entries(want.marks).flatMap(([state, keys]) => keys.map(k => [k, state]));
  const before = marked.map(([k]) => colours(k)).join();
  const beat = k => k.split(':')[0] + ':' + k.split(':')[2];
  n.setCurrent(want.keys.filter(k => marked.some(([m]) => beat(m) === beat(k))));
  if (marked.length && marked.map(([k]) => colours(k)).join() === before) bad.push('the marker does not show');
  n.setCurrent([]);
  for (const [k, state] of marked) n.mark([k], state);
  if (marked.map(([k]) => colours(k)).join() !== before) bad.push('a mark is lost after the marker');
  n.setRange(want.first, want.last);
  n.scrollToMeasure(want.first);
  const dims = [...document.querySelectorAll('.dim')].map(d => d.getBoundingClientRect());
  if (want.measures > want.last - want.first + 1 && !dims.length) bad.push('the bars around are not dimmed');
  const extent = n.lineExtent(want.first);
  const tall = extent.bottom - extent.top > window.innerHeight;
  if (tall) bad.push('line too tall: ' + Math.round(extent.bottom - extent.top));
  for (const k of want.keys) {
    const inSpan = parseInt(k, 10) >= want.first && parseInt(k, 10) <= want.last;
    for (const el of n.keyElements(k)) {
      const r = el.getBoundingClientRect();
      if (!r.height) continue;
      const x = r.left + r.width / 2, y = r.top + r.height / 2;
      // A note well above or below its staff is outside the dimmed box: only one heard must be clear of them all.
      const slack = inSpan ? 0 : 60;
      const dimmed = dims.some(d => x > d.left && x < d.right && y > d.top - slack && y < d.bottom + slack);
      if (dimmed === inSpan) { bad.push((inSpan ? 'dimmed but heard: ' : 'not dimmed: ') + k); break; }
      if (parseInt(k, 10) === want.first && !tall && (r.top < -1 || r.bottom > window.innerHeight + 1)) { bad.push('off screen: ' + k); break; }
    }
  }
  return bad;
}

(async () => {
  const [dir, shots] = process.argv.slice(2);
  const ids = fs.readdirSync(dir).filter(f => f.endsWith('.musicxml')).map(f => f.replace('.musicxml', '')).sort();
  if (!ids.length) { console.log('FAIL no pages in ' + dir); process.exit(1); }
  const page = path.resolve(__dirname, '../../App/PianoTutor/Resources/notation/notation.html');
  const browser = await chromium.launch();
  let failed = 0;
  await Promise.all(WINDOWS.map(async win => {
    const p = await (await browser.newContext({ viewport: { width: win.width, height: win.height } })).newPage();
    p.on('pageerror', e => { failed++; console.log(`FAIL ${win.name} page error: ${e}`); });
    await p.goto('file://' + page);
    for (const id of ids) {
      const xml = fs.readFileSync(path.join(dir, id + '.musicxml'), 'utf8');
      const want = JSON.parse(fs.readFileSync(path.join(dir, id + '.json'), 'utf8'));
      const bad = await p.evaluate(check, [xml, want, win.zoom, FIT]);
      if (bad.length) { failed++; console.log(`FAIL ${win.name} ${id}: ${[...new Set(bad)].slice(0, 4).join('; ')}`); }
      if (shots && (bad.length || id.endsWith('both.middle'))) await p.screenshot({ path: path.join(shots, `${win.name}-${id}.png`) });
    }
  }));
  await browser.close();
  console.log(`${ids.length} comparison pages in ${WINDOWS.length} windows, ${failed} failed`);
  process.exit(failed ? 1 : 0);
})();
