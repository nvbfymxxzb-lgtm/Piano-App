// The arrow beside a hand's next move (`setMoves` in notation.js). Every song is drawn in a real browser, sideways and
// upright, and every pair of arrows the practice screen shows through it is put up in turn: each is near its note, or left out where there is no free place (counted, and never many),
// on no number, chord name, note, slur or tie and on no other arrow, whole inside its line of music, and the music stays as it was.
// What it may not cover is read from the drawing itself, not from the page's lists. Run:
//   node tools/notation-test/move-arrows.js <folder of exported xml> [-v]
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const ZOOM = 1.5, FIT = 0.75;   // As in test.js.
const WINDOWS = [{ name: '11-inch sideways', width: 1180, height: 333 }, { name: '11-inch upright', width: 834, height: 560 },
  { name: 'one-third width', width: 323, height: 410 }];

// Run inside the page.
function arrows(states) {
  const n = window.notation, bad = [], score = document.getElementById('score'), svg = score.querySelector('svg');
  const unit = 10 * (window.zoomDrawn || 1), before = svg.outerHTML, tall = document.documentElement.scrollHeight;
  const words = [...svg.querySelectorAll('text, .vf-notehead')].map(e => ({ r: e.getBoundingClientRect(), what: e.tagName === 'text' ? e.textContent : 'note' })).filter(w => w.r.width > 0);
  const curves = [...svg.querySelectorAll('.vf-curve path, .vf-stavetie path')].map(e => {
    const long = e.getTotalLength(), to = e.getScreenCTM(), points = [];
    for (let d = 0; d <= long; d += 3) points.push(e.getPointAtLength(d).matrixTransform(to));
    return { points, r: e.getBoundingClientRect() };
  });
  const near = (a, b) => Math.hypot(Math.max(0, a.left - b.right, b.left - a.right), Math.max(0, a.top - b.bottom, b.top - a.bottom));
  const over = (a, b) => Math.min(a.right, b.right) - Math.max(a.left, b.left) > 1 && Math.min(a.bottom, b.bottom) - Math.max(a.top, b.top) > 1;
  let count = 0, none = 0, far = 0, slowest = 0, first = 0;
  for (const [k, state] of states.entries()) {
    const t = performance.now();
    n.setMoves(state.map(a => a.key), state.map(a => a.right), state.map(a => a.way));
    const ms = performance.now() - t;
    if (k) slowest = Math.max(slowest, ms); else first = ms;   // The first reads the whole drawing, before a run.
    const boxes = n.moveBoxes();
    if (boxes.length > state.length || document.querySelectorAll('.pt-move').length !== boxes.length) { bad.push(`${state.length} moves, ${boxes.length} arrows`); continue; }
    none += state.length - boxes.length;
    const inkOf = box => box.querySelector('path').getAttribute('stroke') === '#005f5b';
    boxes.forEach((box, i) => {
      const mine = state.find(s => s.right === inkOf(box));
      if (!mine) { bad.push('an arrow for the wrong hand'); return; }
      const r = box.getBoundingClientRect(), { key, right, way } = mine, bar = parseInt(key, 10) + 1;
      count++;
      const heads = n.keyElements(key).map(e => e.getBoundingClientRect()), away = Math.min(...heads.map(h => near(r, h)));
      far = Math.max(far, away / unit);
      if (!(away < 9 * unit)) bad.push(`bar ${bar}: ${Math.round(away / unit)} staff spaces from its note`);
      // The note or number nearest to it is one of its own: a note of the key's, with its sharp or flat, or a number in line
      // with one. (Not the stem, which reaches the neighbours' numbers.)
      const marks = words.filter(w => w.what === 'note' || /^[1-5]$/.test(w.what.trim())), middle = r => (r.left + r.right) / 2;
      const notes = marks.filter(w => w.what === 'note' && heads.some(h => w.r.right > h.left + 1 && w.r.left < h.right - 1 && w.r.bottom > h.top && w.r.top < h.bottom));
      const aside = (w, n) => Math.abs(middle(w.r) - middle(n.r)), staff = marks.filter(n => n.what === 'note' && Math.abs(n.r.top - notes[0].r.top) < 7 * unit);
      // (A neighbour's number is nearer, sideways, to the neighbour.)
      const isOwn = w => notes.includes(w) || w.what !== 'note' && notes.some(n => aside(w, n) < 1.3 * unit && !staff.some(o => !notes.includes(o) && aside(w, o) < aside(w, n) - 2));
      const close = test => Math.min(...marks.filter(test).map(w => near(r, w.r)));
      const whole = { left: Math.min(...heads.map(h => h.left)), right: Math.max(...heads.map(h => h.right)), top: Math.min(...notes.map(n => n.r.top)), bottom: Math.max(...notes.map(n => n.r.bottom)) };
      const own = Math.min(close(isOwn), near(r, whole)), other = close(w => !isOwn(w));
      if (!(own < other)) bad.push(`bar ${bar} ${key}: nearer to another ${marks.find(w => !isOwn(w) && near(r, w.r) === other).what} (${other.toFixed(1)}) than to its own (${own.toFixed(1)})`);
      const hit = words.filter(w => over(r, w.r));
      if (hit.length) bad.push(`bar ${bar} ${key}: on ${hit.map(w => w.what).join(' ')}`);
      if (curves.some(c => over(r, c.r) && c.points.some(q => q.x > r.left && q.x < r.right && q.y > r.top && q.y < r.bottom))) bad.push(`bar ${bar} ${key}: on a slur or tie`);
      const line = n.lineExtent(parseInt(key, 10)), y = window.scrollY;
      if (r.top + y < line.top - 1 || r.bottom + y > line.bottom + 1 || r.left < 0 || r.right > window.innerWidth) bad.push(`bar ${bar}: outside its line`);
      if (boxes.some((o, k) => k !== i && over(r, o.getBoundingClientRect()))) bad.push(`bar ${bar}: on the other arrow`);
      const turned = !!box.querySelector('path[transform]'), ink = box.querySelector('path').getAttribute('stroke');
      if (turned !== way < 0 || ink !== (right ? '#005f5b' : '#692854')) bad.push(`bar ${bar}: the wrong way or colour`);
    });
  }
  // An arrow never stands in a bar hidden by heart, and comes back with it.
  const last = states.filter(s => s.length).pop();
  if (last) {
    const bar = parseInt(last[0].key, 10), same = last.filter(a => parseInt(a.key, 10) === bar).length;
    n.setMoves(last.map(a => a.key), last.map(a => a.right), last.map(a => a.way));
    const all = n.moveBoxes().length;
    n.cover([bar], []);
    if (n.moveBoxes().length > last.length - same) bad.push('an arrow in a hidden bar');
    n.cover([], []);
    if (n.moveBoxes().length !== all) bad.push('an arrow does not come back');
  }
  n.setMoves([], [], []);
  if (document.querySelector('.pt-move')) bad.push('an arrow stays');
  svg.querySelectorAll('[class=""]').forEach(e => e.removeAttribute('class'));
  if (svg.outerHTML.replace(/ class=""/g, '') !== before.replace(/ class=""/g, '') || document.documentElement.scrollHeight !== tall) bad.push('the music changed');
  return { bad, count, none, far, slowest, first };
}

(async () => {
  const dir = process.argv[2], loud = process.argv.includes('-v');
  const files = dir ? fs.readdirSync(dir).filter(f => f.endsWith('.musicxml') && fs.existsSync(path.join(dir, f.replace('.musicxml', '.moves.json')))).sort() : [];
  if (!files.length) { console.log('usage: node move-arrows.js <folder of exported xml>'); process.exit(2); }
  const page = path.resolve(__dirname, '../../App/PianoTutor/Resources/notation/notation.html');
  const browser = await chromium.launch();
  const left = Object.fromEntries(WINDOWS.map(w => [w.name, [0, 0]]));
  let failed = 0, count = 0, none = 0, far = 0, slowest = 0, first = 0;
  await Promise.all(WINDOWS.flatMap(win => [0, 1].map(half => [win, files.filter((_, i) => i % 2 === half)])).map(async ([win, files]) => {
    const p = await browser.newPage({ viewport: { width: win.width, height: win.height }, deviceScaleFactor: 1 });
    const errors = [];
    p.on('pageerror', e => errors.push(String(e)));
    await p.goto('file://' + page);
    for (const f of files) {
      const info = await p.evaluate(async ([xml, z, f]) => { const i = await window.notation.load(xml, z, f); window.zoomDrawn = i.zoom; return i; }, [fs.readFileSync(path.join(dir, f), 'utf8'), ZOOM, FIT]);
      const got = await p.evaluate(arrows, JSON.parse(fs.readFileSync(path.join(dir, f.replace('.musicxml', '.moves.json')), 'utf8')));
      count += got.count; none += got.none; left[win.name][0] += got.count; left[win.name][1] += got.none; far = Math.max(far, got.far); slowest = Math.max(slowest, got.slowest); first = Math.max(first, got.first);
      if (loud) console.log(`${win.name} ${f}: ${got.count} arrows, ${got.none} left out, ${got.far.toFixed(1)} away, ${got.slowest.toFixed(1)} ms`);
      if (info.type !== 'loaded' || got.bad.length) { failed++; console.log(`FAIL ${win.name} ${path.basename(f, '.musicxml')}: ${got.bad.length} of ${got.count}, ${got.bad.slice(0, 4).join(' | ')}`); }
    }
    if (errors.length) { console.log('page errors:', errors.slice(0, 3)); failed++; }
  }));
  await browser.close();
  // A page that lost its arrows would otherwise pass.
  for (const win of WINDOWS) {
    console.log(`${win.name}: ${left[win.name][0]} arrows, ${left[win.name][1]} left out`);
    if (left[win.name][1] > (win.width < 400 ? 0.25 : 0.05) * (left[win.name][0] + left[win.name][1])) { failed++; console.log(`FAIL too many left out`); }
  }
  console.log(failed ? `${failed} failed` : `all ${files.length} drawings have every arrow beside its note and on nothing else, in ${WINDOWS.length} windows`);
  // (Four pages share the computer here, so the times are longer than one page takes on its own.)
  console.log(`${count} arrows, ${none} left out for want of a free place, the furthest ${far.toFixed(1)} staff spaces from its note` + (loud ? `; the slowest pair ${slowest.toFixed(1)} ms, a song's first ${first.toFixed(1)} ms` : ''));
  process.exit(failed ? 1 : 0);
})();
