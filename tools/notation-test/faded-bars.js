// The bars outside the passage are faded (`setRange` in notation.js): everything drawn for them, evenly, finger numbers and
// bar lines included, and nothing of a bar in the passage or of the line above or below. Every song is drawn in a real
// browser, sideways and upright, with the passage at its start, in its middle and at its end, and one bar alone; the colour
// of every shape is read as the browser shows it and compared with the bar it stands in, read from the drawing itself.
// Run: node tools/notation-test/faded-bars.js <folder of exported xml> [another folder ...]
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
const { readShapes } = require('./shapes.js');

const ZOOM = 1.5, FIT = 0.75;   // As in test.js.
const WINDOWS = [{ name: '11-inch sideways', width: 1180, height: 333 }, { name: '11-inch upright', width: 834, height: 560 }];

// Run inside the page, after readShapes.
function fades() {
  const { bars, shapes } = window.byHeart, n = window.notation, bad = [], last = bars.length - 1, unit = 15;
  const svg = document.querySelector('#score svg'), elements = svg.querySelectorAll('*').length;
  // The bars a shape belongs to: a bar line, those on both sides of it; a slur or tie, every bar it reaches; the brace and
  // the bar number, the first bar of the line; anything else, the bar it was drawn for or stands in.
  for (const s of shapes) {
    const line = bars.filter(b => b.line === s.line), mid = (s.x0 + s.x1) / 2;
    const group = s.el.closest('.vf-measure'), own = s.bar !== undefined ? [s.bar] : [];
    const nearest = () => [line.reduce((a, b) => (Math.max(b.x0 - mid, mid - b.x1) < Math.max(a.x0 - mid, mid - a.x1) ? b : a)).m];
    if (s.barLine || s.el.closest('.vf-connector')) {
      s.bars = own.concat(line.filter(b => Math.abs(b.x0 - mid) < unit || Math.abs(b.x1 - mid) < unit).map(b => b.m));
    } else if (s.el.closest('.vf-stavetie, .vf-curve')) {
      const from = group && bars.find(b => b.group.includes(group));
      s.bars = line.filter(b => Math.min(b.x1, s.x1) - Math.max(b.x0, s.x0) > 2).map(b => b.m).concat(from ? [from.m] : []);
    } else if (s.el.closest('.vf-brace') || s.el.classList.contains('pt-bar-number')) s.bars = [line[0].m];
    else s.bars = own;
    if (!s.bars.length) s.bars = nearest();
  }
  const numbers = c => (c === 'none' ? null : c.match(/[\d.]+/g).map(Number));
  const colours = () => shapes.map(s => { const c = getComputedStyle(s.el); return [c.fill, c.stroke]; });
  const pale = c => { const v = numbers(c); return v && v.slice(0, 3).map(x => Math.round(x * 0.38 + 255 * 0.62)); };
  const same = (c, v) => { const got = numbers(c); return got === null || v === null ? got === v : v.every((x, i) => Math.abs(x - got[i]) <= 1) && !(got[3] < 1); };
  // Notes of every kind are marked first, so their colours are seen to fade as well.
  const keys = n.keys();
  ['correct', 'wrong', 'late', 'missed'].forEach((state, i) => n.mark(keys.filter((_, k) => k % 7 === i), state));
  n.setCurrent(keys.filter((_, k) => k % 7 === 4), false);
  const plain = colours(), middle = Math.floor(last / 2), wide = Math.min(3, last);
  const places = [[0, wide], [middle, Math.min(last, middle + wide)], [Math.max(0, last - wide), last], [middle, middle], [Math.max(0, middle - 1), middle]];
  let faded = 0, checked = 0;
  for (const [first, end] of places) {
    n.setRange(first, end);
    const now = colours();
    shapes.forEach((s, i) => {
      const out = s.bars.every(m => m < first || m > end);
      checked++;
      if (out) faded++;
      for (const which of [0, 1]) {
        const want = out ? pale(plain[i][which]) : numbers(plain[i][which]) && numbers(plain[i][which]).slice(0, 3);
        if (!same(now[i][which], want)) { bad.push(`bars ${first}-${end}, ${out ? 'not faded' : 'faded'}: bar ${s.bars}, ${s.what}, ${now[i][which]}`); break; }
      }
    });
  }
  if (last > 5 && !faded) bad.push('nothing fades');
  n.setRange(null, null);
  const back = colours();
  if (back.some((c, i) => c.join() !== plain[i].join())) bad.push('the colours do not come back');
  if (document.querySelector('.pt-dim')) bad.push('something stays faded');
  if (document.querySelector('#score svg') !== svg || svg.querySelectorAll('*').length !== elements) bad.push('drawn again');
  // A note coloured while its bar is faded is pale too, and in full colour when the passage takes its bar in.
  n.setCurrent([], false); n.clearMarks();
  n.setRange(0, 0);
  const far = keys.find(k => parseInt(k, 10) > 0);
  if (far) {
    n.mark([far], 'correct');
    const el = n.keyElements(far)[0], green = [...el.querySelectorAll('path')].concat(el).find(e => e.getAttribute('fill') === '#2e7d32');
    if (!same(getComputedStyle(green).fill, pale('rgb(46,125,50)'))) bad.push(`a note marked in a faded bar shows ${getComputedStyle(green).fill}`);
    n.setRange(null, null);
    if (!same(getComputedStyle(green).fill, [46, 125, 50])) bad.push(`a note marked while faded stays ${getComputedStyle(green).fill}`);
  }
  n.setRange(null, null); n.clearMarks();
  return { bad, checked };
}

(async () => {
  const files = process.argv.slice(2).flatMap(dir => fs.readdirSync(dir).filter(f => f.endsWith('.musicxml')).sort().map(f => path.join(dir, f)));
  if (!files.length) { console.log('usage: node faded-bars.js <folder of exported xml> [another folder ...]'); process.exit(2); }
  const page = path.resolve(__dirname, '../../App/PianoTutor/Resources/notation/notation.html');
  const browser = await chromium.launch();
  let failed = 0, checked = 0;
  // Four pages at the same time, each with a window and every other song.
  await Promise.all(WINDOWS.flatMap(win => [0, 1].map(half => [win, files.filter((_, i) => i % 2 === half)])).map(async ([win, files]) => {
    const p = await browser.newPage({ viewport: { width: win.width, height: win.height }, deviceScaleFactor: 1 });
    const errors = [];
    p.on('pageerror', e => errors.push(String(e)));
    await p.goto('file://' + page);
    for (const f of files) {
      const info = await p.evaluate(([xml, z, f]) => window.notation.load(xml, z, f), [fs.readFileSync(f, 'utf8'), ZOOM, FIT]);
      await p.evaluate(readShapes);
      const got = await p.evaluate(fades), ok = info.type === 'loaded' && !got.bad.length;
      checked += got.checked;
      if (!ok) { failed++; console.log(`FAIL ${win.name} ${path.basename(f, '.musicxml')}: ${got.bad.length}, ${got.bad.slice(0, 4).join(' | ')}`); }
    }
    if (errors.length) { console.log('page errors:', errors.slice(0, 3)); failed++; }
  }));
  await browser.close();
  console.log(failed ? `${failed} failed` : `all ${files.length} drawings fade the bars outside the passage and nothing else, in ${WINDOWS.length} windows, five places each (${checked} shapes read)`);
  process.exit(failed ? 1 : 0);
})();
