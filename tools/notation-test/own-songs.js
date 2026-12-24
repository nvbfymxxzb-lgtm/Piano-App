// Songs made from their chords, drawn in a real browser as the practice screen draws them: every note the app expects is
// found, every line of music is whole on screen, and every chord name is printed as chord sheets write it.
// Run: node tools/notation-test/own-songs.js <folder>, after, for each file in tools/chord-songs/,
//   pianotool from-chords ../tools/chord-songs/heavy.txt <folder> [--beats 6/8]
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const ZOOM = 1.5, FIT = 0.75;   // As in test.js.
const WINDOWS = [{ name: '11-inch sideways', width: 1180, height: 333 }, { name: '11-inch upright', width: 834, height: 560 }];
const plain = s => s.replace(/♯/g, '#').replace(/♭/g, 'b').replace(/\s/g, '');

(async () => {
  const dir = process.argv[2];
  const ids = dir && fs.existsSync(dir) ? fs.readdirSync(dir).filter(f => f.endsWith('.musicxml')).map(f => f.replace('.musicxml', '')).sort() : [];
  if (!ids.length) { console.log('usage: node own-songs.js <folder of songs written by pianotool from-chords>'); process.exit(2); }
  const page = path.resolve(__dirname, '../../App/PianoTutor/Resources/notation/notation.html');
  const browser = await chromium.launch();
  let failed = 0;
  for (const win of WINDOWS) {
    const p = await browser.newPage({ viewport: { width: win.width, height: win.height }, deviceScaleFactor: 1 });
    const errors = [];
    p.on('pageerror', e => errors.push(String(e)));
    await p.goto('file://' + page);
    for (const id of ids) {
      const read = end => fs.readFileSync(path.join(dir, id + end), 'utf8');
      const keys = JSON.parse(read('.keys.json')), names = JSON.parse(read('.names.json'));
      const got = await p.evaluate(async ([xml, z, f, keys]) => {
        const info = await window.notation.load(xml, z, f);
        const missing = keys.filter(k => window.notation.keyElements(k).length === 0);
        return { info, missing, texts: [...document.querySelectorAll('#score svg text')].map(t => t.textContent) };
      }, [read('.musicxml'), ZOOM, FIT, keys]);
      const texts = new Set(got.texts.map(plain));
      const unnamed = names.filter(n => !texts.has(plain(n)));
      const fits = got.info.tallestLine <= win.height;
      const ok = got.info.type === 'loaded' && !got.missing.length && !unnamed.length && fits;
      if (!ok) failed++;
      console.log(`${ok ? 'ok  ' : 'FAIL'} ${win.name} ${id}: ${keys.length} notes, ${names.length} chord names, zoom ${got.info.zoom}`
        + (got.missing.length ? `; ${got.missing.length} notes not found` : '') + (unnamed.length ? `; not printed: ${unnamed.join(' ')}` : '')
        + (fits ? '' : `; a line is ${got.info.tallestLine} tall`));
    }
    if (errors.length) { console.log('page errors:', errors.slice(0, 3)); failed++; }
    await p.close();
  }
  await browser.close();
  console.log(failed ? `${failed} failed` : `all ${ids.length} drawn in ${WINDOWS.length} windows`);
  process.exit(failed ? 1 : 0);
})();
