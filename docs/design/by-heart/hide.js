// The way of hiding a bar, tried on the app's real music page before it goes into notation.js. Runs inside that page.
// OSMD draws each bar of each staff as one group: its staff lines, bar line, clef, key and time stay, and every other shape
// in the group goes. Finger numbers and chord names are drawn outside the groups and go to the bar they stand in.
window.hideBars = (hidden, here) => {
  const svg = document.querySelector('#score svg'), box = el => el.getBoundingClientRect();
  const page = box(document.getElementById('score')), groups = [...svg.querySelectorAll('.vf-measure')];
  const staff = g => { const r = [...g.children].filter(e => e.tagName === 'path' && e.getAttribute('fill') === 'none').slice(0, 5).map(box); return { x0: r[0].left, x1: r[0].right, y0: r[0].top, y1: r[4].bottom }; };
  // Bars in order: the right hand's staff of each, then the left hand's of the same line of music.
  const all = groups.map(g => ({ g, s: staff(g) })), bars = [];
  for (const a of all) { const b = bars.find(b => Math.abs(b[0].s.x0 - a.s.x0) < 3 && b.length < 2 && a.s.y0 > b[0].s.y1 && a.s.y0 - b[0].s.y0 < 200); if (b) b.push(a); else bars.push([a]); }
  bars.sort((a, b) => Math.abs(a[0].s.y0 - b[0].s.y0) > 5 ? a[0].s.y0 - b[0].s.y0 : a[0].s.x0 - b[0].s.x0);
  const gone = e => { e.style.opacity = 0; };
  const texts = [...svg.querySelectorAll('.staffline > .vf-text')].filter(t => !t.querySelector('.pt-bar-number'));
  bars.forEach((b, m) => {
    if (!hidden.includes(m)) return;
    for (const { g } of b) [...g.children].forEach((e, i) => {
      const keep = (e.tagName === 'path' && e.getAttribute('fill') === 'none' && i < 5) || e.tagName === 'rect' || /vf-(clef|keysignature|timesignature)/.test(e.getAttribute('class') || '');
      if (!keep && !(m === 0 && !e.getAttribute('class'))) gone(e);
    });
    for (const t of texts) { const r = box(t), x = (r.left + r.right) / 2, y = (r.top + r.bottom) / 2; if (x >= b[0].s.x0 && x < b[0].s.x1 && y > b[0].s.y0 - 90 && y < b[b.length - 1].s.y1 + 90 && !/=/.test(t.textContent)) gone(t); }
  });
  if (here !== null && here !== undefined) {
    const b = bars[here], d = document.createElement('div'), x0 = b[0].s.x0, x1 = b[0].s.x1, low = b[b.length - 1].s.y1,
      // As tall as everything written on this line of music, so that the edge says nothing about the bar itself.
      near = texts.map(box).filter(r => r.bottom > b[0].s.y0 - 70 && r.top < low + 80), y0 = Math.max(page.top + 4, Math.min(b[0].s.y0 - 30, ...near.map(r => r.top - 5))), y1 = Math.max(low + 30, ...near.map(r => r.bottom + 5));
    d.style.cssText = `position:absolute;left:${x0 - page.left + 2}px;top:${y0 - page.top}px;width:${x1 - x0 - 4}px;height:${y1 - y0}px;border-radius:12px;box-shadow:0 0 0 2.5px rgba(40,88,143,.55),0 0 0 7px rgba(40,88,143,.10);background:rgba(40,88,143,.035);pointer-events:none`;
    document.getElementById('score').appendChild(d);
  }
  return bars.length;
};
