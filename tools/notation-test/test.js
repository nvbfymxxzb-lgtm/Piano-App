// Checks the notation page in a real browser: every note the app expects must be found in the drawing.
// Run: node tools/notation-test/test.js <folder of exported xml> [screenshot folder]
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
(async () => {
  const xmlDir = process.argv[2];
  const shots = process.argv[3];
  const page = path.resolve(__dirname, '../../App/PianoTutor/Resources/notation/notation.html');
  const browser = await chromium.launch();
  // The music area of an 11-inch iPad held sideways (estimated from the short layout: the screen minus the step strip,
  // one-line hint strip, feedback lines, keyboard and controls), at the app's usual "Music stand" zoom, with the same fit
  // the app asks for: a line taller than the window is drawn smaller, down to 0.9.
  const ZOOM = 1.5, FIT = 0.9;
  const WINDOWS = [{ name: '11-inch sideways', width: 1194, height: 380 }, { name: 'mini sideways', width: 1133, height: 300 },
                   { name: '13-inch upright', width: 1032, height: 700 }];
  const ctx = await browser.newContext({ viewport: { width: WINDOWS[0].width, height: WINDOWS[0].height }, deviceScaleFactor: 1 });
  const p = await ctx.newPage();
  const errors = [];
  p.on('pageerror', e => errors.push(String(e)));
  await p.goto('file://' + page);
  let failed = 0;
  // A tap a little outside a bar still hits it. A tap in empty space does not. Scrolling is not a tap; that is checked by the gesture, not here.
  const hit = await p.evaluate(() => {
    const boxes = [
      [{ x: 0, y: 0, w: 100, h: 40 }],
      [{ x: 110, y: 0, w: 100, h: 40 }],
      [{ x: 0, y: 90, w: 210, h: 40 }]
    ];
    const at = (x, y) => window.notation.measureAt(x, y, boxes, 28);
    return {
      inside: at(50, 20), above: at(50, -20), nearerFirst: at(104, 20), nearerSecond: at(106, 20),
      second: at(160, 20), between: at(50, 70), far: at(50, 400), lower: at(40, 100)
    };
  });
  const expectHit = { inside: 0, above: 0, nearerFirst: 0, nearerSecond: 1, second: 1, between: 2, far: null, lower: 2 };
  for (const [name, wanted] of Object.entries(expectHit)) {
    const ok = hit[name] === wanted;
    if (!ok) failed++;
    console.log(`${ok ? 'ok  ' : 'FAIL'} tap ${name}: got ${hit[name]} wanted ${wanted}`);
  }
  if (!xmlDir) {
    if (errors.length) { console.log('page errors:', errors.slice(0, 3)); failed++; }
    await browser.close();
    process.exit(failed ? 1 : 0);
  }
  for (const f of fs.readdirSync(xmlDir).filter(f => f.endsWith('.musicxml')).sort()) {
    const id = f.replace('.musicxml', '');
    const xml = fs.readFileSync(path.join(xmlDir, f), 'utf8');
    const keys = JSON.parse(fs.readFileSync(path.join(xmlDir, id + '.keys.json'), 'utf8'));
    const info = await p.evaluate(([xml, z, f]) => window.notation.load(xml, z, f), [xml, ZOOM, FIT]);
    const missing = await p.evaluate(([keys]) => window.notation.hasKeys(keys), [keys]);
    const ok = info.type === 'loaded' && missing.length === 0;
    if (!ok) failed++;
    console.log(`${ok ? 'ok  ' : 'FAIL'} ${id}: ${info.measures} measures, ${keys.length} expected notes, ${missing.length} not found ${missing.slice(0, 5).join(' ')} ${info.message || ''}`);
    // Following the music: after the current note moves to any measure, its whole line (every staff, so both
    // hands) is on screen. A line taller than the window is a failure, not skipped: the bass staff would be cut off.
    const view = await p.evaluate(([keys]) => {
      const n = window.notation;
      window.notationReducedMotion = true;
      window.scrollTo(0, 0);
      const byMeasure = {};
      for (const k of keys) { const m = parseInt(k, 10); if (!(m in byMeasure)) byMeasure[m] = k; }
      const bad = [];
      let checked = 0;
      for (const [m, key] of Object.entries(byMeasure)) {
        n.setCurrent([key]);
        const e = n.lineExtent(parseInt(m, 10));
        if (!e) continue;
        checked++;
        if (e.bottom - e.top > window.innerHeight) { bad.push(m + '(too tall)'); continue; }
        if (e.top < window.scrollY - 1 || e.bottom > window.scrollY + window.innerHeight + 1) bad.push(m);
      }
      n.setCurrent([]);
      return { checked, bad };
    }, [keys]);
    if (view.bad.length) failed++;
    console.log(`${view.bad.length ? 'FAIL' : 'ok  '} ${id}: whole line in view (${WINDOWS[0].name}, zoom ${info.zoom}) after following ${view.checked} measures${view.bad.length ? ', not for measures ' + view.bad.slice(0, 8).join(' ') : ''}`);
    // Easier versions: every greyed note is found, drawn grey and lighter with no badge, and stays grey after clearMarks.
    const droppedFile = path.join(xmlDir, id + '.dropped.json');
    if (fs.existsSync(droppedFile)) {
      for (const [step, grey] of Object.entries(JSON.parse(fs.readFileSync(droppedFile, 'utf8')))) {
        const res = await p.evaluate(([grey, keys]) => {
          const n = window.notation;
          const missing = n.hasKeys(grey);
          n.setDropped(grey);
          const kept = keys.filter(k => grey.indexOf(k) < 0);
          n.mark(kept.slice(0, 2), 'correct');
          n.clearMarks();
          const badges = document.querySelectorAll('.pt-mark').length;
          const heads = [];
          for (const k of grey) { for (const el of (n.keyElements ? n.keyElements(k) : [])) { heads.push(el); } }
          // An element that also draws a kept note (a chord drawn as one group) must stay black; every other one is grey.
          const own = el => (el._ptKeys || []).every(k => grey.indexOf(k) >= 0);
          const notGrey = heads.filter(el => own(el) && (el.getAttribute('fill') !== '#a8a8a8' || el.getAttribute('opacity') !== '0.55')).length;
          const shared = heads.filter(el => !own(el)).length;
          const keptHeads = [];
          for (const k of kept) { for (const el of n.keyElements(k)) { keptHeads.push(el); } }
          const keptGrey = keptHeads.filter(el => el.getAttribute('fill') === '#a8a8a8' || el.hasAttribute('opacity')).length;
          n.setDropped([]);
          const left = heads.filter(el => el.getAttribute('fill') === '#a8a8a8' || el.hasAttribute('opacity')).length;
          return { missing, badges, heads: heads.length, notGrey, keptGrey, left, shared };
        }, [grey, keys]);
        const ok = res.missing.length === 0 && res.badges === 0 && res.heads > 0 && res.notGrey === 0 && res.keptGrey === 0 && res.left === 0;
        if (!ok) failed++;
        console.log(`${ok ? 'ok  ' : 'FAIL'} ${id} ${step}: ${grey.length} grey keys, ${res.missing.length} not found, ${res.notGrey} not grey, ${res.keptGrey} kept notes grey, ${res.badges} badges, ${res.left} still grey after clearing, ${res.shared} drawn with a kept note (left black)`);
      }
    }
    if (shots) {
      await p.evaluate(([keys]) => { window.notation.setRange(0, 3); window.notation.mark(keys.slice(0, 6), 'correct'); window.notation.mark(keys.slice(6, 8), 'wrong'); window.notation.setCurrent(keys.slice(8, 11), false); }, [keys]);
      await p.screenshot({ path: path.join(shots, id + '.png') });
    }
  }
  // The smaller windows: only whether every line fits whole once drawn, and at what zoom.
  for (const win of WINDOWS.slice(1)) {
    await p.setViewportSize({ width: win.width, height: win.height });
    for (const f of fs.readdirSync(xmlDir).filter(f => f.endsWith('.musicxml')).sort()) {
      const id = f.replace('.musicxml', '');
      const xml = fs.readFileSync(path.join(xmlDir, f), 'utf8');
      const info = await p.evaluate(([xml, z, f]) => window.notation.load(xml, z, f), [xml, ZOOM, FIT]);
      // As the app does after every drawing: the passage's first line scrolled into view, both staves whole.
      const first = await p.evaluate(() => {
        window.notation.scrollToMeasure(0);
        const e = window.notation.lineExtent(0);
        return e && e.top >= window.scrollY - 1 && e.bottom <= window.scrollY + window.innerHeight + 1;
      });
      // Reading ahead: in the last bar of a line, the next line is in view too whenever both fit on the screen.
      const keys = JSON.parse(fs.readFileSync(path.join(xmlDir, id + '.keys.json'), 'utf8'));
      const ahead = await p.evaluate(([keys]) => {
        const n = window.notation;
        window.notationReducedMotion = true;
        window.scrollTo(0, 0);
        const byMeasure = {};
        for (const k of keys) { const m = parseInt(k, 10); if (!(m in byMeasure)) byMeasure[m] = k; }
        const bad = [];
        for (const [ms, key] of Object.entries(byMeasure)) {
          const m = parseInt(ms, 10), e = n.lineExtent(m), next = n.lineExtent(m + 1);
          n.setCurrent([key]);
          if (!e || !next || next.top <= (e.top + e.bottom) / 2 || next.bottom - e.top > window.innerHeight) continue;
          if (next.bottom > window.scrollY + window.innerHeight + 1 || e.top < window.scrollY - 1) bad.push(m);
        }
        n.setCurrent([]);
        return bad;
      }, [keys]);
      const ok = info.type === 'loaded' && info.tallestLine <= win.height && first && ahead.length === 0;
      if (ahead.length) console.log(`     ${id}: next line not in view from the last bar of measures ${ahead.slice(0, 8).join(' ')}`);
      if (!ok) failed++;
      console.log(`${ok ? 'ok  ' : 'FAIL'} ${id}: tallest line ${info.tallestLine} in ${win.height} (${win.name}, zoom ${info.zoom})${first ? '' : ', first line not whole after drawing'}`);
    }
  }
  if (errors.length) { console.log('page errors:', errors.slice(0, 3)); failed++; }
  await browser.close();
  process.exit(failed ? 1 : 0);
})();
