// A keyboard drawn as SVG, with marked keys and their finger numbers (as the hand guide numbers them).
function keyboardSVG({ low, high, marks = {}, color = '#C76B14', whiteW = 22, whiteH = 78, fingerSize = 13, label = '' }) {
  const black = (m) => [1, 3, 6, 8, 10].includes(((m % 12) + 12) % 12);
  while (black(low)) low--;
  while (black(high)) high++;
  const whites = [];
  for (let m = low; m <= high; m++) if (!black(m)) whites.push(m);
  const w = whites.length * whiteW, h = whiteH + fingerSize + 10;
  let s = `<svg xmlns="http://www.w3.org/2000/svg" width="${w + 2}" height="${h}" viewBox="-1 0 ${w + 2} ${h}">`;
  const x = {};
  whites.forEach((m, i) => { x[m] = i * whiteW; });
  for (const m of whites) {
    const on = m in marks;
    s += `<rect x="${x[m]}" y="0" width="${whiteW}" height="${whiteH}" rx="3" fill="${on ? color : '#fff'}" stroke="#8A8A90" stroke-width="1"/>`;
    if (m % 12 === 0) s += `<text x="${x[m] + whiteW / 2}" y="${whiteH - 6}" font-size="9" text-anchor="middle" fill="${on ? '#fff' : '#9A9AA0'}" font-family="Inter">C${Math.floor(m / 12) - 1}</text>`;
  }
  for (let m = low; m <= high; m++) {
    if (!black(m)) continue;
    const left = x[m - 1] + whiteW - whiteW * 0.3;
    const on = m in marks;
    s += `<rect x="${left}" y="0" width="${whiteW * 0.6}" height="${whiteH * 0.6}" rx="2" fill="${on ? color : '#1B2233'}" stroke="${on ? '#1B2233' : 'none'}" stroke-width="${on ? 1.5 : 0}"/>`;
  }
  for (const [m, f] of Object.entries(marks)) {
    const mm = +m;
    const cx = black(mm) ? x[mm - 1] + whiteW : x[mm] + whiteW / 2;
    s += `<text x="${cx}" y="${whiteH + fingerSize + 4}" font-size="${fingerSize}" font-weight="700" text-anchor="middle" fill="${color}" font-family="Inter">${f}</text>`;
  }
  return s + '</svg>';
}
