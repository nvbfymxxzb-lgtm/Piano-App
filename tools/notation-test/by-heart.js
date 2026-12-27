// Learn it by heart (docs/BY-HEART.md): a hidden bar gives nothing away, and the bars beside it lose nothing. Every song is
// drawn in a real browser, sideways and upright, and the drawing itself is read, not the page's own list of what it hid.
// Run: node tools/notation-test/by-heart.js <folder of exported xml> [another folder ...]
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
const { readShapes } = require('./shapes.js');

const ZOOM = 1.5, FIT = 0.75;   // As in test.js.
const WINDOWS = [{ name: '11-inch sideways', width: 1180, height: 333 }, { name: '11-inch upright', width: 834, height: 560 }];

// Every bar hidden: nothing is left but what a hidden bar keeps, and all of that is.
function allHidden() {
  const { bars, shapes, heads } = window.byHeart, n = window.notation;
  n.mark(n.keys(), 'correct');
  n.setCurrent(n.keys().slice(0, 2), false);
  n.cover(bars.map(b => b.m), []);
  const seen = el => !el.closest('.pt-away');
  const out = {
    left: shapes.filter(s => !s.kept && seen(s.el)).map(s => s.what), lost: shapes.filter(s => s.kept && !seen(s.el)).map(s => s.what),
    heads: heads.filter(seen).length, badges: document.querySelectorAll('.pt-mark').length,
    see: [...document.querySelectorAll('.pt-away')].filter(e => getComputedStyle(e).opacity !== '0').length,
  };
  // And everything comes back, with its ticks.
  n.cover([], []);
  out.back = document.querySelectorAll('.pt-away').length;
  out.ticks = document.querySelectorAll('.pt-mark').length;
  n.setCurrent([], false); n.clearMarks();
  return out;
}

// One bar hidden at a time: nothing of it shows, and every shape that stands wholly in another bar is still there.
function oneHidden() {
  const { bars, shapes } = window.byHeart, n = window.notation, left = [], lost = [];
  const music = shapes.filter(s => !s.kept);
  for (const b of bars) {
    n.cover([b.m], []);
    for (const s of music) {
      const gone = !!s.el.closest('.pt-away'), inside = s.bar !== undefined ? s.bar === b.m : s.line === b.line && (s.x0 + s.x1) / 2 > b.x0 && (s.x0 + s.x1) / 2 < b.x1;
      const elsewhere = s.bar !== undefined ? s.bar !== b.m : s.line !== b.line || s.x1 <= b.x0 + 2 || s.x0 >= b.x1 - 2;
      if (inside && !gone) left.push(`bar ${b.m}: ${s.what}`);
      if (elsewhere && gone) lost.push(`bar ${b.m}: ${s.what}`);
    }
  }
  n.cover([], []);
  return { bars: bars.length, left, lost };
}

// The edge around the bar being played stands on that bar, is as tall on every bar of a line, and brings the line into view.
function edges() {
  const { bars } = window.byHeart, n = window.notation, bad = [], heights = {};
  window.notationReducedMotion = true;
  for (const b of bars) {
    n.here(b.m);
    const r = document.querySelector('.pt-here').getBoundingClientRect(), e = n.lineExtent(b.m);
    if (Math.abs(r.left - b.x0) > 6 || Math.abs(r.right - b.x1) > 6) bad.push(b.m);
    if ((heights[b.line] = heights[b.line] || r.height) !== r.height) bad.push(b.m);
    // The edge and the soft band round it (5 points) are whole on the screen, with some air where there is room.
    const room = window.innerHeight - (e.bottom - e.top), air = room >= 12 ? 8 : room >= 0 ? 1 : -Infinity;
    if (r.top < Math.min(air, r.top + window.scrollY) || (room >= 0 && r.bottom > window.innerHeight)) bad.push(b.m + ' cut off');
    if (e.bottom - e.top <= window.innerHeight && (e.top < window.scrollY - 1 || e.bottom > window.scrollY + window.innerHeight + 1)) bad.push(b.m);
  }
  n.here(-1);
  if (document.querySelector('.pt-here')) bad.push('stays');
  window.scrollTo(0, 0);
  return bad;
}

(async () => {
  const files = process.argv.slice(2).flatMap(dir => fs.readdirSync(dir).filter(f => f.endsWith('.musicxml')).sort().map(f => path.join(dir, f)));
  if (!files.length) { console.log('usage: node by-heart.js <folder of exported xml> [another folder ...]'); process.exit(2); }
  const page = path.resolve(__dirname, '../../App/PianoTutor/Resources/notation/notation.html');
  const browser = await chromium.launch();
  let failed = 0;
  // Four pages at the same time, each with a window and every other song.
  await Promise.all(WINDOWS.flatMap(win => [0, 1].map(half => [win, files.filter((_, i) => i % 2 === half)])).map(async ([win, files]) => {
    const p = await browser.newPage({ viewport: { width: win.width, height: win.height }, deviceScaleFactor: 1 });
    const errors = [];
    p.on('pageerror', e => errors.push(String(e)));
    await p.goto('file://' + page);
    for (const f of files) {
      const id = path.basename(f, '.musicxml');
      const info = await p.evaluate(([xml, z, f]) => window.notation.load(xml, z, f), [fs.readFileSync(f, 'utf8'), ZOOM, FIT]);
      const shapes = await p.evaluate(readShapes);
      const idle = await p.evaluate(() => window.notation.covers().ink === null);   // An ordinary run does no work for this.
      const all = await p.evaluate(allHidden), one = await p.evaluate(oneHidden), edge = await p.evaluate(edges);
      const ok = info.type === 'loaded' && idle && !all.left.length && !all.lost.length && !all.heads && !all.badges && !all.see && !all.back && all.ticks > 0
        && !one.left.length && !one.lost.length && !edge.length;
      if (!ok) failed++;
      console.log(`${ok ? 'ok  ' : 'FAIL'} ${win.name} ${id}: ${shapes} shapes, ${one.bars} bars`
        + (idle ? '' : '; looked for the notes before a bar was hidden')
        + (all.left.length ? `; all hidden, still there: ${all.left.length}, ${[...new Set(all.left)].slice(0, 4).join(' | ')}` : '')
        + (all.lost.length ? `; all hidden, lost: ${[...new Set(all.lost)].slice(0, 4).join(' | ')}` : '')
        + (all.heads || all.badges || all.see ? `; ${all.heads} noteheads, ${all.badges} marks and ${all.see} hidden shapes can be seen` : '')
        + (all.back || !all.ticks ? `; shown again, ${all.back} still hidden, ${all.ticks} marks` : '')
        + (one.left.length ? `; one hidden, still there: ${one.left.length}, ${one.left.slice(0, 4).join(' | ')}` : '')
        + (one.lost.length ? `; one hidden, lost beside it: ${one.lost.length}, ${one.lost.slice(0, 4).join(' | ')}` : '')
        + (edge.length ? `; the edge is wrong at ${edge.slice(0, 6).join(' ')}` : ''));
    }
    if (errors.length) { console.log('page errors:', errors.slice(0, 3)); failed++; }
  }));
  await browser.close();
  console.log(failed ? `${failed} failed` : `all ${files.length} drawings keep a hidden bar hidden, in ${WINDOWS.length} windows`);
  process.exit(failed ? 1 : 0);
})();
