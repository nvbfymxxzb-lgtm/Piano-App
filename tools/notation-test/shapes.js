// Reads a drawing for the browser tests (by-heart.js, faded-bars.js): every shape, and the bar it stands in, from the
// drawing itself and not from the page's own lists.

// Run inside the page, once per drawing: every shape as drawn, and whether it may stay on a hidden bar.
function readShapes() {
  const n = window.notation, svg = document.querySelector('#score svg'), { lines, lineOfMeasure } = n.lines();
  const bars = lineOfMeasure.map((line, m) => {
    // Each bar's place, from its own staff lines: the widest flat strokes in its groups.
    return { m, line, x0: Infinity, x1: -Infinity };
  });
  const flat = r => r.height < 2.5 && r.width > 12;
  // A staff's groups come in the order of the bars on its line, so the page's own way of finding a bar is not trusted here.
  const lineOf = new Map(), barOf = new Map(), spare = new Set();
  for (const staffline of new Set([...svg.querySelectorAll('.vf-measure')].map(g => g.parentNode))) {
    const groups = [...staffline.children].filter(g => g.classList.contains('vf-measure'))
      .map(g => ({ g, staff: [...g.children].filter(e => e.tagName === 'path' && e.getAttribute('fill') === 'none').slice(0, 5).map(e => e.getBoundingClientRect()) }));
    if (!groups.every(g => g.staff.length === 5 && g.staff.every(flat))) throw new Error('a bar without its five staff lines first');
    const y = groups[0].staff[2].top + window.scrollY;
    const line = lines.findIndex(L => y > L.staffTop - 60 && y < L.staffBottom + 60), here = bars.filter(b => b.line === line);
    lineOf.set(staffline, line);
    // One group more at the end of a line before a change of key: a few points of staff with the new signature, no bar.
    if (groups.length !== here.length && !(groups.length === here.length + 1 && !groups[here.length].g.querySelector('.vf-stavenote'))) throw new Error(`line ${line}: ${groups.length} groups, ${here.length} bars`);
    groups.slice(here.length).forEach(g => [...g.g.children].slice(0, 5).forEach(e => spare.add(e)));
    here.forEach((b, i) => {
      const staff = groups[i].staff;
      barOf.set(groups[i].g, b.m);
      b.group = (b.group || []).concat(groups[i].g);
      b.x0 = Math.min(b.x0, staff[0].left); b.x1 = Math.max(b.x1, staff[0].right);
      b.staffs = (b.staffs || []).concat(staff.map(r => [r.top, r.left, r.right]));
    });
  }
  const signs = '.vf-clef, .vf-keysignature, .vf-timesignature, .vf-brace, .vf-connector';
  const tempo = new Set();
  for (const t of svg.querySelectorAll('text')) {
    if (!/^\s*=\s*\d+/.test(t.textContent)) continue;
    tempo.add(t);
    for (let e = t.previousElementSibling; e && /^(path|rect)$/.test(e.tagName) && e.getAttribute('fill') !== 'none'; e = e.previousElementSibling) tempo.add(e);
  }
  const shapes = [];
  for (const el of svg.querySelectorAll('path, text, rect, line, circle, ellipse, polygon, polyline, use, image')) {
    if (el.closest('defs')) continue;
    const r = el.getBoundingClientRect();
    if (!r.width && !r.height) continue;
    // The line of music it was drawn for; a tie or slur stands in no line's group, so the nearest.
    const mid = (r.top + r.bottom) / 2 + window.scrollY;
    let line = lineOf.get(el.closest('.staffline')), near = Infinity;
    if (line === undefined) lines.forEach((L, i) => { const d = mid < L.staffTop ? L.staffTop - mid : mid > L.staffBottom ? mid - L.staffBottom : 0; if (d < near) { near = d; line = i; } });
    const staffLine = flat(r) && bars.some(b => b.line === line && (b.staffs || []).some(s => Math.abs(s[0] - r.top) < 0.5 && Math.abs(s[1] - r.left) < 0.5 && Math.abs(s[2] - r.right) < 0.5));
    const barLine = el.tagName === 'rect' && r.width < 8 && r.height > 20;
    const kept = spare.has(el) || staffLine || barLine || !!el.closest(signs) || el.classList.contains('pt-bar-number') || tempo.has(el);
    // The bar it was drawn for: a last note can hang over the bar line. A tie, a slur, a finger number: where it stands.
    const bar = el.closest('.vf-stavetie, .vf-curve') ? undefined : barOf.get(el.closest('.vf-measure'));
    // A tie that carries on to the next line can start past the last bar line: it is the last bar's.
    const end = Math.max(...bars.filter(b => b.line === line).map(b => b.x1));
    shapes.push({ el, line, bar, x0: Math.min(r.left, end - 3), x1: Math.min(r.right, Math.max(end, r.left)), kept, barLine: barLine && !tempo.has(el), what: Math.round(r.left) + ',' + Math.round(r.top + window.scrollY) + ' ' + Math.round(r.width) + 'x' + Math.round(r.height) + ' ' + el.tagName + ' ' + ((el.closest('[class]') || el).getAttribute('class') || '') + ' ' + (el.textContent || '').slice(0, 12) });
  }
  window.byHeart = { bars, shapes, heads: n.keys().flatMap(k => n.keyElements(k)) };
  return shapes.length;
}

module.exports = { readShapes };
