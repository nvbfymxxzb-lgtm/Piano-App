// Checks the notation page in a real browser: every note the app expects must be found in the drawing, and every
// line of music must be whole on screen while it is played.
// Run: node tools/notation-test/test.js <folder of exported xml> [screenshot folder] [--write-hints[=song,song]]
// Held sideways on the owner's iPad, every song must be drawn once, at the zoom the shipped hints give
// (App/PianoTutor/Resources/notation/fit-hints.json, audit finding 4), at two heights of the music area. After a change
// to a song or to the drawing, make the hints again: --write-hints draws every song at each zoom of HINT_ZOOMS in the
// 11-inch width (about fifteen minutes), writes the file, then runs the checks with it; --write-hints=minuet-in-g,fur-elise
// measures only those songs (and their -chords files) and keeps the others.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

// Music areas (the practice screen minus the step strip, hint strip, feedback lines, keyboard and controls) at the
// app's usual "Music stand" zoom, with the same fit the app asks for: a line taller than the window is drawn smaller,
// down to FIT. The first window gets every check; the others check the fit, the first line after drawing, following
// the music, and reading ahead. The first is the owner's iPad, the regular 11-inch held sideways (1180 x 820 points):
// its music area, 333 points high, is 14 points less than the 347 measured on an 11-inch iPad Pro held sideways in
// the cloud screenshot `47` (the screen is 14 points shorter); the mini's, 256, is measured in `48` (UX plan 6.5).
// The songs are exported as the practice screen draws them (`pianotool export-xml`): finger numbers on chords, and
// chord names in the -chords files.
const ZOOM = 1.5, FIT = 0.75;
// A drawing shrunk to fit should fill the window: its tallest line at least this share of the window's height.
// Below it, the fit shrank the music more than it needed to (UX plan 6.5). A line's height jumps with its line
// breaks and the labels stacked over it, so a careful fit can still land a little under the window.
const FILL = 0.8;
const WINDOWS = [{ name: '11-inch sideways', width: 1180, height: 333 }, { name: 'mini sideways', width: 1133, height: 256 },
                 { name: '13-inch upright', width: 1032, height: 700 }, { name: '11-inch upright', width: 834, height: 560 },
                 { name: 'mini upright', width: 744, height: 470 }];
// Pieces with a line taller than the window even at the smallest zoom, FIT: a known limit on an iPad mini held
// sideways (UX plan 6.5), the same in main, where the export left out the chord fingers that make them taller. Printed
// on every run; any other piece too tall still fails, and so does a listed piece that fits.
// The Easy Winners since 24 December 2026: bars 51 and 67 have a number on all three notes under a high flag, not only on
// the top one, 1 point too tall (18 with chord names). It filled the window exactly before.
// Rhapsody in Blue, highlights (fuller), since 25 December 2026: the last line, from the final high chord with its four
// finger numbers down to the low C.
// Each with its tallest line, which may not grow: a listed piece taller than this fails too.
const TOO_TALL_AT_FIT = { 'mini sideways': { 'clair-de-lune': 275, 'the-entertainer-chords': 260, 'the-easy-winners': 257,
                                             'the-easy-winners-chords': 274, 'gershwin-rhapsody-highlights-fuller': 267 } };
// The hints the app ships: each song's tallest line, drawn at each of these zooms in the 11-inch iPad's width held
// sideways (a line's height depends on the width and the zoom, not on the window's height). The practice screen's music
// area there is about 333 points high with the drawn hands and full sentences, more without: both are checked.
const HINTS_FILE = path.resolve(__dirname, '../../App/PianoTutor/Resources/notation/fit-hints.json');
// Every 0.025 from the fit's floor to "Music stand" (1.5): a line's height jumps with its line breaks, so a coarser
// grid can leave the first drawing well below the zoom the fit would find.
const HINT_ZOOMS = Array.from({ length: 31 }, (_, i) => Math.round((0.75 + 0.025 * i) * 1000) / 1000);
// In the file: song -> [[width, zoom, tallest line], ...]. The page takes {width, zoom, tallest}.
const hintObjects = list => (list || []).map(([width, zoom, tallest]) => ({ width, zoom, tallest }));
const ONCE_HEIGHTS = [333, 400];

// Run inside the page. Every notehead on the line of measure m, and the line as measured, are inside the window.
// Noteheads are read from the drawing itself, so this does not only trust the page's own measurement.
function lineOnScreen(m, keys) {
  const n = window.notation, e = n.lineExtent(m);
  if (!e) return true;
  const { lineOfMeasure } = n.lines();
  const top = window.scrollY - 1, bottom = window.scrollY + window.innerHeight + 1;
  if (e.top < top || e.bottom > bottom) return false;
  for (const k of keys) {
    if (lineOfMeasure[parseInt(k, 10)] !== lineOfMeasure[m]) continue;
    for (const el of n.keyElements(k)) {
      const r = el.getBoundingClientRect();
      if (r.height === 0) continue;
      if (r.top + window.scrollY < top || r.bottom + window.scrollY > bottom) return false;
    }
  }
  return true;
}

// Shrunk to fit, but not down to the floor: the tallest line fills at least FILL of the window.
const filled = (info, win) => !(info.zoom < ZOOM && info.zoom > FIT) || info.tallestLine >= FILL * win.height;

// Run inside the page. The finger numbers over each moment, as drawn from the top, against the notes' own numbers from
// the highest key to the lowest: a learner reads a stack of numbers in the order of the notes under it, in whichever
// voices those are (`stackFingersByKey` in notation.js). window.calculator: see where the page is opened.
function fingerStacks() {
  const out = { stacks: 0, wrong: [] };
  for (const system of window.calculator.musicSystems) for (const line of system.StaffLines) for (const measure of line.Measures) {
    for (const entry of measure.staffEntries) {
      const notes = [];
      for (const voice of entry.graphicalVoiceEntries) {
        if (voice.parentVoiceEntry.IsGrace) continue;
        for (const t of voice.parentVoiceEntry.TechnicalInstructions) {
          if (t.type === opensheetmusicdisplay.TechnicalInstructionType.Fingering) notes.push([t.sourceNote.Pitch.getHalfTone(), t.value]);
        }
      }
      const drawn = entry.FingeringEntries.map(l => [l.PositionAndShape.RelativePosition.y, l.Label.text]).sort((a, b) => a[0] - b[0]).map(l => l[1]).join(' ');
      const wanted = notes.sort((a, b) => b[0] - a[0]).map(n => n[1]).join(' ');
      if (notes.length > 1) out.stacks++;
      if (drawn !== wanted) out.wrong.push(`${measure.MeasureNumber} (${drawn}, not ${wanted})`);
    }
  }
  return out;
}

// Run inside the page. The sharps, flats and naturals drawn, against the rule a reader goes by: a sign holds to the end of
// the bar on its own line or space, for both voices there, and a changed note needs a new one (`rememberSigns` in
// notation.js). `fifths`: the key signature of each bar. A note tied over from the bar before needs none and sets nothing.
function signs(fifths) {
  const ORDER = [5, 0, 7, 2, 9, 4, 11], LETTER = { 0: 'C', 2: 'D', 4: 'E', 5: 'F', 7: 'G', 9: 'A', 11: 'B' };
  const out = { needed: 0, wrong: [] };
  window.calculator.graphicalMusicSheet.MeasureList.forEach((staves, m) => staves.forEach((measure, staff) => {
    if (!measure) return;
    const inKey = {}, now = {}, moments = [];
    for (let i = 0; i < Math.abs(fifths[m]); i++) inKey[ORDER[fifths[m] > 0 ? i : 6 - i]] = Math.sign(fifths[m]);
    for (const entry of measure.staffEntries) for (const grace of [true, false]) {
      const notes = [];
      for (const voice of entry.graphicalVoiceEntries) for (const g of voice.notes) {
        const n = g.sourceNote;
        if (!n || !n.Pitch || n.isRest() || !g.vfnote || !!voice.parentVoiceEntry.IsGrace !== grace) continue;
        if (n.NoteTie && n.NoteTie.StartNote !== n) continue;
        const drawn = g.vfnote[0].modifiers.some(x => x.getCategory() === 'accidentals' && x.index === g.vfnote[1]);
        notes.push({ line: n.Pitch.FundamentalNote + 12 * n.Pitch.Octave, letter: n.Pitch.FundamentalNote, alter: n.Pitch.AccidentalHalfTones, drawn });
      }
      if (notes.length) moments.push(notes);
    }
    for (const notes of moments) {
      for (const n of notes) {
        const holds = n.line in now ? now[n.line] : inKey[n.letter] || 0, needs = n.alter !== holds;
        if (needs) out.needed++;
        // Two voices on one key: one sign serves both.
        const drawn = n.drawn || notes.some(o => o.line === n.line && o.alter === n.alter && o.drawn);
        if (needs !== drawn) out.wrong.push(`${m} ${staff ? 'left' : 'right'} hand's staff, ${LETTER[n.letter]}: ${needs ? 'not drawn' : 'drawn but not needed'}`);
      }
      for (const n of notes) now[n.line] = n.alter;
    }
  }));
  return out;
}

// Run inside the page. A song that changes speed has a mark ("♩ = 144") where each speed starts. Those after the first
// stand over notes and finger numbers, and must touch nothing (`liftTempoMarks` in notation.js).
function speedMarks() {
  const shapes = [...document.querySelectorAll('#score svg path, #score svg text, #score svg rect')].map(el => ({ el, box: el.getBoundingClientRect() }));
  const texts = shapes.filter(s => s.el.tagName.toLowerCase() === 'text' && /^\s*=\s*\d/.test(s.el.textContent));
  const out = { marks: texts.length, touched: [] };
  for (const { el } of texts.slice(1)) {
    const stem = el.previousElementSibling, own = [el, stem, stem.previousElementSibling], boxes = own.map(e => e.getBoundingClientRect());
    const left = Math.min(...boxes.map(b => b.left)), right = Math.max(...boxes.map(b => b.right));
    const top = Math.min(...boxes.map(b => b.top)), bottom = Math.max(...boxes.map(b => b.bottom));
    if (shapes.some(({ el: other, box: b }) => !own.includes(other) && (b.width || b.height) && b.right > left && b.left < right && b.bottom > top && b.top < bottom)) {
      out.touched.push(el.textContent.trim());
    }
  }
  return out;
}

// The key signature in force in each bar of a score.
function keySignatures(xml) {
  let fifths = 0;
  return xml.split(/<measure[ >]/).slice(1).map(bar => { const k = bar.match(/<fifths>(-?\d+)/); if (k) fifths = Number(k[1]); return fifths; });
}

function firstKeyPerMeasure(keys) {
  const byMeasure = {};
  for (const k of keys) { const m = parseInt(k, 10); if (!(m in byMeasure)) byMeasure[m] = k; }
  return byMeasure;
}

// Following the music: after the current note moves to any measure, its whole line (both hands, and everything drawn
// above and below the staves) is on screen. A line taller than the window is a failure, not skipped.
function follow([keys, byMeasure]) {
  const n = window.notation;
  window.notationReducedMotion = true;
  window.scrollTo(0, 0);
  const bad = [];
  let checked = 0;
  for (const [ms, key] of Object.entries(byMeasure)) {
    const m = parseInt(ms, 10);
    n.setCurrent([key]);
    const e = n.lineExtent(m);
    if (!e) continue;
    checked++;
    if (e.bottom - e.top > window.innerHeight) { bad.push(m + '(too tall)'); continue; }
    if (!window.lineOnScreen(m, keys)) bad.push(m);
  }
  n.setCurrent([]);
  return { checked, bad };
}

// As the app does after every drawing: the passage's first line scrolled into view, whole.
function firstLine([keys]) {
  window.notation.scrollToMeasure(0);
  return window.lineOnScreen(0, keys);
}

// Reading ahead: in the last bar of a line, the next line is in view too whenever both fit on the screen.
function readAhead([keys, byMeasure]) {
  const n = window.notation;
  window.notationReducedMotion = true;
  window.scrollTo(0, 0);
  const bad = [];
  for (const [ms, key] of Object.entries(byMeasure)) {
    const m = parseInt(ms, 10), e = n.lineExtent(m), next = n.lineExtent(m + 1);
    n.setCurrent([key]);
    if (!e || !next || next.top <= (e.top + e.bottom) / 2 || next.bottom - e.top > window.innerHeight) continue;
    if (next.bottom > window.scrollY + window.innerHeight + 1 || e.top < window.scrollY - 1) bad.push(m);
  }
  n.setCurrent([]);
  return bad;
}

(async () => {
  const args = process.argv.slice(2);
  const hintsArg = args.find(a => a === '--write-hints' || a.startsWith('--write-hints='));
  const writeHints = !!hintsArg;
  // Only these songs, or all when none are named.
  const hintSongs = hintsArg && hintsArg.includes('=') ? hintsArg.split('=')[1].split(',').filter(Boolean) : null;
  const [xmlDir, shots] = args.filter(a => a !== hintsArg);
  const page = path.resolve(__dirname, '../../App/PianoTutor/Resources/notation/notation.html');
  const browser = await chromium.launch();
  const ctx = await browser.newContext({ viewport: { width: WINDOWS[0].width, height: WINDOWS[0].height }, deviceScaleFactor: 1 });
  const p = await ctx.newPage();
  const errors = [];
  p.on('pageerror', e => errors.push(String(e)));
  await p.goto('file://' + page);
  await p.addScriptTag({ content: lineOnScreen.toString() + '; window.lineOnScreen = lineOnScreen;' });
  // The library's own drawing of the page, for `fingerStacks`.
  await p.evaluate(() => {
    const c = opensheetmusicdisplay.MusicSheetCalculator.prototype, place = c.calculateFingerings;
    c.calculateFingerings = function () { window.calculator = this; return place.call(this); };
  });
  let failed = 0, stacksChecked = 0, signsChecked = 0, speedsChecked = 0;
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
  const files = fs.readdirSync(xmlDir).filter(f => f.endsWith('.musicxml')).sort();
  const read = f => {
    const id = f.replace('.musicxml', '');
    const keys = JSON.parse(fs.readFileSync(path.join(xmlDir, id + '.keys.json'), 'utf8'));
    return { id, xml: fs.readFileSync(path.join(xmlDir, f), 'utf8'), keys, byMeasure: firstKeyPerMeasure(keys) };
  };

  // Two loads in quick succession (the practice screen opens, then measures its size): only the newest one draws and
  // reports, and the page ends with one drawing, not an error.
  {
    const { xml } = read(files.find(f => f.startsWith('the-entertainer')) || files[0]);
    const race = await p.evaluate(async ([xml, z, f]) => {
      const a = window.notation.load(xml, z, f);
      const b = window.notation.load(xml, z, f);
      const [ra, rb] = await Promise.all([a, b]);
      return { a: ra.type, b: rb.type, svgs: document.querySelectorAll('#score svg').length,
               message: document.getElementById('message').style.display };
    }, [xml, ZOOM, FIT]);
    const ok = race.a === 'superseded' && race.b === 'loaded' && race.svgs === 1 && race.message !== 'block';
    if (!ok) failed++;
    console.log(`${ok ? 'ok  ' : 'FAIL'} two loads at once: first ${race.a}, second ${race.b}, ${race.svgs} drawing(s)`);
  }

  // The app takes "Drawing the music…" away and lets Start work at "loaded": once per request, after the page has shown
  // the drawing (the frame after the one that paints it has begun), and never for a drawing replaced by a newer one.
  {
    const { xml } = read(files.find(f => f.startsWith('minuet-in-g')) || files[0]);
    const res = await p.evaluate(async ([xml, z, f]) => {
      const n = window.notation, frame = window.requestAnimationFrame;
      const wait = ms => new Promise(r => setTimeout(r, ms));
      let words, onDrawn;
      window.webkit = { messageHandlers: { notation: { postMessage(m) {
        words.push(m);
        // A request's second "drawing" comes when it has been drawn.
        if (m.type === 'drawing' && words.filter(w => w.type === 'drawing' && w.gen === m.gen).length === 2) onDrawn(m.gen);
      } } } };
      const answers = () => words.filter(w => w.type !== 'drawing').map(w => `${w.type} ${w.gen}`).join(', ');
      const out = {};
      // Shown before it is reported.
      let frames = 0, atLoaded = null;
      words = []; onDrawn = () => { frame(() => { frames++; frame(() => { frames++; }); }); };
      const push = words.push.bind(words);
      words.push = m => { if (m.type === 'loaded') atLoaded = frames; return push(m); };
      const one = await n.load(xml, z, f, null, null, null, 1);
      await wait(2200);
      out.shown = { frames: atLoaded, ms: one.shownMs, answers: answers() };
      // Replaced after it was drawn, before it was shown: only the newer one answers.
      let second = null;
      words = []; onDrawn = gen => { if (gen === 2) frame(() => { second = n.load(xml, z, f, null, null, null, 3); }); };
      const first = await n.load(xml, z, f, null, null, null, 2);
      const newer = await second;
      await wait(2200);
      out.replaced = { first: first.type, second: newer && newer.type, answers: answers(), svgs: document.querySelectorAll('#score svg').length };
      // No animation frames (the page is not on screen): still one answer, also when replaced; an error is not held back.
      window.requestAnimationFrame = () => 0;
      words = []; onDrawn = () => {};
      const from = performance.now();
      const hidden = await n.load(xml, z, f, null, null, null, 4);
      const drawing = Math.round(performance.now() - from);
      await wait(2200);
      out.hidden = { ms: hidden.shownMs, answers: answers(), drawing };
      words = []; second = null;
      onDrawn = gen => { if (gen === 5) setTimeout(() => { second = n.load(xml, z, f, null, null, null, 6); }, 100); };
      await n.load(xml, z, f, null, null, null, 5);
      await second;
      await wait(2200);
      out.hiddenReplaced = answers();
      words = [];
      await n.load('<not music', z, f, null, null, null, 7);
      out.error = { answers: answers(), message: document.getElementById('message').style.display };
      await wait(2200);
      out.error.later = answers();
      window.requestAnimationFrame = frame;
      delete window.webkit;
      return out;
    }, [xml, ZOOM, FIT]);
    const checks = [
      ['"loaded" comes once, after the drawing has been shown', res.shown.frames >= 2 && res.shown.ms >= 0 && res.shown.ms !== null && res.shown.answers === 'loaded 1', res.shown],
      ['a drawing replaced before it was shown: only the newer one answers', res.replaced.first === 'superseded' && res.replaced.second === 'loaded' && res.replaced.answers === 'loaded 3' && res.replaced.svgs === 1, res.replaced],
      ['no animation frames: "loaded" still comes, once, after a wait', res.hidden.ms === null && res.hidden.answers === 'loaded 4' && res.hidden.drawing >= 1500, res.hidden],
      ['no animation frames and replaced: only the newer one answers', res.hiddenReplaced === 'loaded 6', res.hiddenReplaced],
      ['an error is reported at once, and only once', res.error.answers === 'error 7' && res.error.later === 'error 7' && res.error.message === 'block', res.error],
    ];
    for (const [name, ok, got] of checks) {
      if (!ok) failed++;
      console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}: ${JSON.stringify(got)}`);
    }
  }

  // Drawn again in a window of the same size, with the zoom it was fitted to before (the app remembers it while it
  // runs): one drawing, at that zoom.
  {
    const { xml } = read(files.find(f => f.startsWith('the-entertainer')) || files[0]);
    const again = await p.evaluate(async ([xml, z, f]) => {
      const first = await window.notation.load(xml, z, f);
      const known = [{ width: window.innerWidth + 10, height: window.innerHeight, zoom: 0.9 },
                     { width: first.width, height: first.view, zoom: first.zoom }];
      const second = await window.notation.load(xml, z, f, null, known);
      return { first, second };
    }, [xml, ZOOM, FIT]);
    const ok = again.first.zoom < ZOOM && again.second.zoom === again.first.zoom && again.second.drawings === 1;
    if (!ok) failed++;
    console.log(`${ok ? 'ok  ' : 'FAIL'} drawn again at a remembered fit: zoom ${again.first.zoom} in ${again.first.drawings} drawings, then ${again.second.zoom} in ${again.second.drawings}`);
  }

  // The hints (audit finding 4): made with --write-hints, otherwise read from the file the app ships.
  let hints = fs.existsSync(HINTS_FILE) ? JSON.parse(fs.readFileSync(HINTS_FILE, 'utf8')) : {};
  if (writeHints) {
    if (!hintSongs) hints = {};
    for (const f of files) {
      const { id, xml } = read(f);
      if (hintSongs && !hintSongs.includes(id.replace(/-chords$/, ''))) continue;
      hints[id] = [];
      for (const z of HINT_ZOOMS) {
        const info = await p.evaluate(([xml, z]) => window.notation.load(xml, z), [xml, z]);
        if (info.type === 'loaded') hints[id].push([info.width, z, info.tallestLine]);
      }
    }
    // One line per song, so a change to one song changes one line.
    const lines = Object.keys(hints).sort().map(id => ` ${JSON.stringify(id)}: ${JSON.stringify(hints[id])}`);
    fs.writeFileSync(HINTS_FILE, '{\n' + lines.join(',\n') + '\n}\n');
    console.log(`wrote hints for ${Object.keys(hints).length} songs to ${path.relative(process.cwd(), HINTS_FILE)}`);
  }
  // Hints are trusted only as far as they go: hints from another window width are not used, and a wrong hint (from a
  // changed song, say) still ends with the music fitting, drawn again as before.
  {
    const { xml } = read(files.find(f => f.startsWith('the-entertainer')) || files[0]);
    const res = await p.evaluate(async ([xml, z, f]) => {
      const w = window.innerWidth, h = window.innerHeight;
      const other = await window.notation.load(xml, z, f, null, null, [{ width: w - 100, zoom: z, tallest: 9999 }, { width: w - 100, zoom: 1, tallest: 10 }]);
      const wrong = await window.notation.load(xml, z, f, null, null, [{ width: w, zoom: z, tallest: 9999 }, { width: w, zoom: z - 0.05, tallest: 10 }]);
      return { other, wrong, h };
    }, [xml, ZOOM, FIT]);
    const okOther = !res.other.predicted && res.other.tallestLine <= res.h;
    const okWrong = res.wrong.predicted && (res.wrong.tallestLine <= res.h || res.wrong.zoom === FIT);
    if (!okOther) failed++;
    if (!okWrong) failed++;
    console.log(`${okOther ? 'ok  ' : 'FAIL'} hints from another width are not used (zoom ${res.other.zoom}, ${res.other.drawings} drawings)`);
    console.log(`${okWrong ? 'ok  ' : 'FAIL'} a wrong hint still ends with the music fitting (zoom ${res.wrong.zoom}, ${res.wrong.drawings} drawings, tallest line ${res.wrong.tallestLine} in ${res.h})`);
  }
  // Each song opened sideways with the hints is drawn once, and that drawing passes the usual checks, at two heights.
  for (const height of ONCE_HEIGHTS) {
    const win = { name: `11-inch sideways, ${height} high`, width: WINDOWS[0].width, height };
    await p.setViewportSize({ width: win.width, height: win.height });
    for (const f of files) {
      const { id, xml, keys } = read(f);
      const once = await p.evaluate(([xml, z, f, h]) => window.notation.load(xml, z, f, null, null, h), [xml, ZOOM, FIT, hintObjects(hints[id])]);
      const first = await p.evaluate(firstLine, [keys]);
      const ok = once.type === 'loaded' && once.drawings === 1 && once.tallestLine <= win.height && filled(once, win) && first;
      if (!ok) failed++;
      console.log(`${ok ? 'ok  ' : 'FAIL'} ${id}: drawn once with the hints (${win.name}, zoom ${once.zoom}, ${once.drawings} drawings, tallest line ${once.tallestLine})${ok ? '' : '; if a song or the drawing changed, run this test with --write-hints'}`);
    }
  }
  await p.setViewportSize({ width: WINDOWS[0].width, height: WINDOWS[0].height });

  for (const f of files) {
    const { id, xml, keys, byMeasure } = read(f);
    const info = await p.evaluate(([xml, z, f]) => window.notation.load(xml, z, f), [xml, ZOOM, FIT]);
    const missing = await p.evaluate(([keys]) => window.notation.hasKeys(keys), [keys]);
    const ok = info.type === 'loaded' && missing.length === 0;
    if (!ok) failed++;
    console.log(`${ok ? 'ok  ' : 'FAIL'} ${id}: ${info.measures} measures, ${keys.length} expected notes, ${missing.length} not found ${missing.slice(0, 5).join(' ')} ${info.message || ''}`);
    const fingers = await p.evaluate(fingerStacks);
    stacksChecked += fingers.stacks;
    if (fingers.wrong.length) { failed++; console.log(`FAIL ${id}: finger numbers not in the order of the notes in measures ${fingers.wrong.slice(0, 5).join(', ')}`); }
    const marks = await p.evaluate(signs, keySignatures(xml));
    signsChecked += marks.needed;
    if (marks.wrong.length) { failed++; console.log(`FAIL ${id}: ${marks.wrong.length} sharps, flats or naturals not as a reader needs them, in measures ${marks.wrong.slice(0, 4).join('; ')}`); }
    const speeds = await p.evaluate(speedMarks);
    speedsChecked += Math.max(0, speeds.marks - 1);
    if (speeds.touched.length) { failed++; console.log(`FAIL ${id}: speed marks drawn over notes or finger numbers: ${speeds.touched.join(', ')}`); }
    const first = await p.evaluate(firstLine, [keys]);
    if (!first) { failed++; console.log(`FAIL ${id}: first line not whole after drawing (${WINDOWS[0].name})`); }
    if (!filled(info, WINDOWS[0])) { failed++; console.log(`FAIL ${id}: shrunk more than needed, tallest line ${info.tallestLine} in ${WINDOWS[0].height} at zoom ${info.zoom} (${WINDOWS[0].name})`); }
    const view = await p.evaluate(follow, [keys, byMeasure]);
    if (view.bad.length) failed++;
    console.log(`${view.bad.length ? 'FAIL' : 'ok  '} ${id}: whole line and its notes in view (${WINDOWS[0].name}, zoom ${info.zoom}, ${info.drawings} drawings) after following ${view.checked} measures${view.bad.length ? ', not for measures ' + view.bad.slice(0, 8).join(' ') : ''}`);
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
      await p.evaluate(([keys]) => { window.notation.scrollToMeasure(0); window.notation.setRange(0, 3); window.notation.mark(keys.slice(0, 6), 'correct'); window.notation.mark(keys.slice(6, 8), 'wrong'); window.notation.setCurrent(keys.slice(8, 11), false); }, [keys]);
      await p.screenshot({ path: path.join(shots, id + '.png') });
    }
  }

  // The other windows: the fit, the first line after drawing, following the music, and reading ahead.
  for (const win of WINDOWS.slice(1)) {
    await p.setViewportSize({ width: win.width, height: win.height });
    for (const f of files) {
      const { id, xml, keys, byMeasure } = read(f);
      const info = await p.evaluate(([xml, z, f]) => window.notation.load(xml, z, f), [xml, ZOOM, FIT]);
      const first = await p.evaluate(firstLine, [keys]);
      const view = await p.evaluate(follow, [keys, byMeasure]);
      const ahead = await p.evaluate(readAhead, [keys, byMeasure]);
      const fill = filled(info, win);
      const limit = (TOO_TALL_AT_FIT[win.name] || {})[id];
      if (limit) {
        // Still drawn at the floor and still too tall, by no more than written; one that fits now fails, so the list
        // cannot go stale.
        const fits = info.tallestLine <= win.height;
        const known = info.type === 'loaded' && info.zoom === FIT && !fits && info.tallestLine <= limit;
        if (!known) failed++;
        console.log(`${known ? 'ok  ' : 'FAIL'} ${id}: known: too tall at the smallest size, tallest line ${info.tallestLine} in ${win.height} (${win.name}, zoom ${info.zoom}, ${info.drawings} drawings)${known ? '' : fits ? '; it fits now: take it off TOO_TALL_AT_FIT' : `; more than the ${limit} written in TOO_TALL_AT_FIT`}`);
        continue;
      }
      const ok = info.type === 'loaded' && info.tallestLine <= win.height && fill && first && view.bad.length === 0 && ahead.length === 0;
      if (ahead.length) console.log(`     ${id}: next line not in view from the last bar of measures ${ahead.slice(0, 8).join(' ')}`);
      if (view.bad.length) console.log(`     ${id}: line or notes not in view for measures ${view.bad.slice(0, 8).join(' ')}`);
      if (!ok) failed++;
      console.log(`${ok ? 'ok  ' : 'FAIL'} ${id}: tallest line ${info.tallestLine} in ${win.height} (${win.name}, zoom ${info.zoom}, ${info.drawings} drawings)${first ? '' : ', first line not whole after drawing'}${fill ? '' : ', shrunk more than needed'}`);
    }
  }
  console.log(`${stacksChecked} stacks of finger numbers checked against the notes under them`);
  console.log(`${signsChecked} sharps, flats and naturals checked against what a reader needs`);
  console.log(`${speedsChecked} changes of speed checked for a mark drawn over the music`);
  if (errors.length) { console.log('page errors:', errors.slice(0, 3)); failed++; }
  console.log(failed ? `${failed} failed` : 'all passed');
  await browser.close();
  process.exit(failed ? 1 : 0);
})();
