// Checks the bars a lesson asks about ("Which would you do here?"), in a real browser: every note is there, no finger number
// before the answer and one for every note after it, nothing cut off at the sides, upright, in a narrow window and with
// the largest text. Run: .build/debug/pianotool export-questions <folder> && node tools/notation-test/questions.js <folder> [screenshot folder]
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

// As QuestionMusicView asks for them: the widths of a question's card, and the zooms at the text sizes' factors.
const size = (name, width, factor) => {
  const widest = width / 330, floor = Math.min(0.9 * factor, 1.7, widest);
  return { name, width, floor, zoom: Math.max(floor, Math.min(1.4 * factor, 2.4, widest)) };
};
const WINDOWS = [size('wide', 740, 1), size('narrow', 290, 1), size('narrowest', 240, 1),
  size('wide-large-text', 740, 1.48), size('narrow-large-text', 290, 1.48)];

async function check([xml, keys, zoom, floor]) {
  const n = window.notation, info = await n.load(xml, zoom, null, floor);
  if (info.type !== 'loaded') return { bad: ['not drawn: ' + JSON.stringify(info)] };
  const bad = [], missing = keys.filter(k => !n.keyElements(k).length);
  if (missing.length) bad.push('notes not found: ' + missing.join(' '));
  for (const k of keys) for (const el of n.keyElements(k)) {
    const r = el.getBoundingClientRect();
    if (r.height && (r.left < 0 || r.right > window.innerWidth + 1)) { bad.push('cut off: ' + k); break; }
  }
  // The heads of one line stand apart: a bar pushed into too little room is a heap of notes.
  const heads = keys.map(k => n.keyElements(k)[0].querySelector('.vf-notehead') || n.keyElements(k)[0]).map(e => e.getBoundingClientRect());
  for (let i = 1; i < heads.length; i++) {
    const step = heads[i].left - heads[i - 1].left;
    if (Math.abs(heads[i].top - heads[i - 1].top) < 60 * info.zoom && step > 0 && step < heads[i].width * 1.15) { bad.push('too close: ' + keys[i]); break; }
  }
  const numbers = [...document.querySelectorAll('#score svg text')].filter(t => /^[1-5]$/.test(t.textContent.trim())).length;
  return { bad, numbers, height: info.exampleHeight, zoom: info.zoom };
}

(async () => {
  const [dir, shots] = process.argv.slice(2);
  const ids = fs.readdirSync(dir).filter(f => f.endsWith('.keys.json')).map(f => f.replace('.keys.json', '')).sort();
  if (!ids.length) { console.log('FAIL no questions in ' + dir); process.exit(1); }
  const page = path.resolve(__dirname, '../../App/PianoTutor/Resources/notation/notation.html');
  const browser = await chromium.launch();
  let failed = 0;
  await Promise.all(WINDOWS.map(async win => {
    const p = await (await browser.newContext({ viewport: { width: win.width, height: 200 }, deviceScaleFactor: shots ? 2 : 1 })).newPage();
    await p.goto('file://' + page);
    for (const id of ids) {
      const keys = JSON.parse(fs.readFileSync(path.join(dir, id + '.keys.json'), 'utf8')), got = {};
      for (const when of ['before', 'after']) {
        const xml = fs.readFileSync(path.join(dir, `${id}.${when}.musicxml`), 'utf8');
        got[when] = await p.evaluate(check, [xml, keys, win.zoom, win.floor]);
        if (shots && got[when].height) {
          await p.setViewportSize({ width: win.width, height: Math.max(150, got[when].height) });
          await p.screenshot({ path: path.join(shots, `${id}.${win.name}.${when}.png`) });
          await p.setViewportSize({ width: win.width, height: 200 });
        }
      }
      const bad = [...got.before.bad, ...got.after.bad];
      // A bar number at the start of a line can look like a finger number: it is there both times.
      if (got.after.numbers - got.before.numbers !== keys.length) bad.push(`${got.after.numbers - got.before.numbers} finger numbers for ${keys.length} notes`);
      if (bad.length) failed++;
      console.log(`${bad.length ? 'FAIL' : 'ok  '} ${id} ${win.name}: ${got.after.height} high at zoom ${(got.after.zoom || 0).toFixed(2)} ${bad.join('; ')}`);
    }
  }));
  await browser.close();
  console.log(failed ? `${failed} failed` : `all ${ids.length} questions drawn in ${WINDOWS.length} windows`);
  process.exit(failed ? 1 : 0);
})();
