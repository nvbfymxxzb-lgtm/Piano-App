// Draws a score with OpenSheetMusicDisplay and lets the app colour notes by "measure:midi:onset" keys.
(function () {
  "use strict";
  // The app's named colours (App/PianoTutor/Services/Theme.swift, UX plan 8.2): Now for the note to play, Correct,
  // Wrong, Timing for early and late (4.8 : 1 on white; the old orange was 3.1 : 1). Set once; nothing changes per note.
  var COLORS = { current: "#1f64b5", correct: "#2e7d32", wrong: "#c62828", missed: "#c62828", late: "#b35a00", early: "#b35a00", slip: "#c62828", plain: "#000000", dropped: "#a8a8a8",
                 left: "#692854", right: "#005f5b" };   // the hands' own colours
  var BAR_NUMBER = "#767676";
  var osmd = null;
  var noteMap = {};      // key -> [svg elements]
  var measureBoxes = []; // per measure: [{x, y, w, h}] one per staff line it appears on
  var marked = {};       // key -> state
  var current = [];
  var dimmed = [];     // the shapes faded now, outside the passage
  var outlined = []; // the outline around the measure to work on, after a run
  var dropped = {};  // key -> true: notes an easier version leaves out. Set once after a load, never during a run.
  var lines = [];       // per line of music (system): {top, bottom} of everything drawn on it, in page coordinates
  var lineOfMeasure = []; // measure index -> index into lines
  var loadSeq = 0;      // a newer load makes an older one stop before drawing again
  var drawings = 0;     // drawings made by the latest load, reported with it
  var shapes = null;    // every drawn shape and the bars it belongs to (`findShapes`); found when first needed
  var ink = null;       // measure index -> the drawn shapes that are its music; found only when a bar is first hidden
  var covered = {};     // measure index -> true: bars learned by heart, their notes off the page
  var hereBox = null;   // the soft edge around the bar being played, by heart only
  var moves = [];       // each hand's next move, as the app last said: {key, right (the hand), way}
  var moveBoxes = [];   // their arrows
  var taken = {};       // measure index -> what is drawn in it and beside it, for finding an arrow a free place
  var drawGen = null;   // the app's number for the drawing being made, sent back with every word about it

  function post(message) {
    try {
      if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.notation) {
        window.webkit.messageHandlers.notation.postMessage(message);
      }
    } catch (e) { /* not inside the app */ }
    window.lastNotationMessage = message;
  }

  // The app waits for the music before it lets Start work, so it must never wait for an answer that is not coming. The
  // page says it has a request at once, again after every drawing, and with the result, each time with the request's
  // number (`gen`); a request or an answer lost on the way is then told apart from a long drawing, and asked for again
  // (16 December 2026, after main's build of e260dda waited 30 s and more). Not kept as the last message.
  function stillDrawing(gen) {
    try {
      if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.notation) {
        window.webkit.messageHandlers.notation.postMessage({ type: "drawing", gen: gen });
      }
    } catch (e) { /* not inside the app */ }
  }

  // Calls back once the drawing just made has been shown: the browser paints it after the first animation frame, so when
  // the second one begins. "Loaded" takes away the app's "Drawing the music…" and lets Start work; sent straight after
  // drawing, it came before the paint, and a cold start could show an empty page (cloud pictures of a332dac and bd346db,
  // 24 December 2026). A page that is not on screen gets no frames: after SHOWN_WAIT ms it calls back all the same.
  // Two seconds, not half of one: in the cloud build of 6313ea8, 7 of 142 drawings on screen had no second frame within
  // 500 ms. `ms`: from drawn to shown, or null when no frame came.
  var SHOWN_WAIT = 2000;
  function whenShown() {
    return new Promise(function (resolve) {
      var from = performance.now();
      var timer = setTimeout(function () { resolve(null); }, SHOWN_WAIT);
      requestAnimationFrame(function () {
        requestAnimationFrame(function () { clearTimeout(timer); resolve(Math.round(performance.now() - from)); });
      });
    });
  }

  // The shapes of a faded bar (`setRange`): each colour the page draws with, at 38% on the white page. Written as rules
  // for the class, so a note coloured while its bar is faded turns pale too, with nothing more to do per note.
  function paleRules() {
    function pale(hex) {
      return "#" + [1, 3, 5].map(function (i) { return Math.round(parseInt(hex.substr(i, 2), 16) * 0.38 + 255 * 0.62).toString(16); }).join("");
    }
    function rule(which, value, colour) { return ["fill", "stroke"].map(function (a) {
      var match = "[" + a + "]" + which.replace("ATTR", a).replace("VALUE", value);
      return ".pt-dim" + match + ", .pt-dim " + match + " { " + a + ": " + colour + "; }";
    }).join("\n"); }
    var rules = [rule(':not([ATTR="VALUE"])', "none", pale(COLORS.plain))], seen = {};
    Object.keys(COLORS).map(function (k) { return COLORS[k]; }).concat(BAR_NUMBER).forEach(function (c) {
      if (!seen[c] && c !== COLORS.plain) { rules.push(rule('[ATTR="VALUE"]', c, pale(c))); }
      seen[c] = true;
    });
    var style = document.createElement("style");
    style.textContent = rules.join("\n");
    document.head.appendChild(style);
  }
  paleRules();

  function gcd(a, b) { a = Math.abs(a); b = Math.abs(b); while (b) { var t = b; b = a % b; a = t; } return a || 1; }

  function fractionKey(f) {
    var den = f.Denominator || f.denominator || 1;
    var num = (f.Numerator || f.numerator || 0) + (f.WholeValue || f.wholeValue || 0) * den;
    if (num === 0) { return "0/1"; }
    var g = gcd(num, den);
    return (num / g) + "/" + (den / g);
  }

  function midiOf(note) {
    var p = note.Pitch || note.pitch;
    if (!p) { return null; }
    var fundamental = (p.FundamentalNote !== undefined) ? p.FundamentalNote : p.fundamentalNote;
    var octave = (p.Octave !== undefined) ? p.Octave : p.octave;
    var alter = (p.AccidentalHalfTones !== undefined) ? p.AccidentalHalfTones : 0;
    return fundamental + alter + (octave + 4) * 12;
  }

  function elementsFor(graphicalNote) {
    var out = [];
    try {
      if (typeof graphicalNote.getNoteheadSVGs === "function") {
        var heads = graphicalNote.getNoteheadSVGs();
        if (heads && heads.length) { for (var i = 0; i < heads.length; i++) { out.push(heads[i]); } }
      }
      if (!out.length && typeof graphicalNote.getSVGGElement === "function") {
        var g = graphicalNote.getSVGGElement();
        if (g) { out.push(g); }
      }
    } catch (e) { /* leave empty */ }
    return out;
  }

  function buildMaps() {
    noteMap = {}; measureBoxes = [];
    var zoom = osmd.zoom || 1;
    var unit = 10 * zoom;
    var list = osmd.GraphicSheet.MeasureList;
    for (var m = 0; m < list.length; m++) {
      var boxes = [];
      for (var s = 0; s < list[m].length; s++) {
        var gm = list[m][s];
        if (!gm) { continue; }
        var ps = gm.PositionAndShape;
        if (ps && ps.AbsolutePosition) {
          boxes.push({ x: ps.AbsolutePosition.x * unit, y: (ps.AbsolutePosition.y + ps.BorderTop) * unit,
                       w: ps.Size.width * unit, h: (ps.BorderBottom - ps.BorderTop) * unit });
        }
        var entries = gm.staffEntries || [];
        for (var e = 0; e < entries.length; e++) {
          var voices = entries[e].graphicalVoiceEntries || [];
          for (var v = 0; v < voices.length; v++) {
            var notes = voices[v].notes || [];
            for (var n = 0; n < notes.length; n++) {
              var gn = notes[n];
              var src = gn.sourceNote;
              if (!src || (src.isRest && src.isRest())) { continue; }
              var midi = midiOf(src);
              if (midi === null) { continue; }
              var ts = src.voiceEntry ? (src.voiceEntry.Timestamp || src.voiceEntry.timestamp) : null;
              if (!ts) { continue; }
              var key = m + ":" + midi + ":" + fractionKey(ts);
              var els = elementsFor(gn);
              // For a chord the group covers every notehead; pick this note's own head when we can.
              if (els.length > 1 && notes.length === els.length) { els = [els[n]]; }
              (noteMap[key] = noteMap[key] || []).push.apply(noteMap[key], els);
              // Which keys each element draws: a chord drawn as one group carries several.
              for (var q = 0; q < els.length; q++) {
                if (!els[q]._ptKeys) { els[q]._ptKeys = []; }
                if (els[q]._ptKeys.indexOf(key) < 0) { els[q]._ptKeys.push(key); }
              }
            }
          }
        }
      }
      measureBoxes.push(boxes);
    }
    measureLines(list, unit);
  }

  // Each line of music measured from what is actually drawn on it: notes far above or below the staff, their ledger
  // lines, beams, finger numbers stacked under chords, tempo marks. OSMD's measure boxes cover only the five staff
  // lines, and its sky and bottom lines leave out stacked finger numbers (up to 100 px at Music stand), so a line
  // fitted from those was cut off. Every drawn shape goes to the line whose staves are nearest to its middle.
  // Once per drawing (about 13 ms for The Entertainer in a desktop browser), never during a run.
  function measureLines(list, unit) {
    lines = []; lineOfMeasure = [];
    var systems = [];
    for (var m = 0; m < list.length; m++) {
      var sys = null;
      for (var s = 0; s < list[m].length && !sys; s++) {
        var gm = list[m][s];
        var sl = gm && (gm.ParentStaffLine || gm.parentStaffLine);
        sys = sl ? (sl.ParentMusicSystem || sl.parentMusicSystem) : null;
      }
      var index = sys ? systems.indexOf(sys) : -1;
      if (sys && index < 0) { systems.push(sys); index = systems.length - 1; lines.push({ staffTop: Infinity, staffBottom: -Infinity }); }
      lineOfMeasure.push(index);
      if (index < 0) { continue; }
      var boxes = measureBoxes[m];
      for (var b = 0; b < boxes.length; b++) {
        lines[index].staffTop = Math.min(lines[index].staffTop, boxes[b].y + TOP);
        lines[index].staffBottom = Math.max(lines[index].staffBottom, boxes[b].y + boxes[b].h + TOP);
      }
    }
    for (var i = 0; i < lines.length; i++) { lines[i].top = lines[i].staffTop; lines[i].bottom = lines[i].staffBottom; }
    if (!lines.length) { return; }
    var score = document.getElementById("score");
    var origin = score.getBoundingClientRect();
    var shapes = score.querySelectorAll("svg path, svg text, svg rect");
    liftTempoMarks(shapes, origin);
    for (var k = 0; k < shapes.length; k++) {
      var r = shapes[k].getBoundingClientRect();
      if (r.width === 0 && r.height === 0) { continue; }
      var top = r.top - origin.top, bottom = r.bottom - origin.top, mid = (top + bottom) / 2;
      var best = nearestLine(mid);
      if (best >= 0) {
        lines[best].top = Math.min(lines[best].top, top);
        lines[best].bottom = Math.max(lines[best].bottom, bottom);
      }
    }
    // Page coordinates: #score starts at the top of the page.
    var shift = origin.top + window.scrollY;
    for (var q = 0; q < lines.length; q++) { lines[q].top += shift; lines[q].bottom += shift; lines[q].staffTop += shift; lines[q].staffBottom += shift; }
  }

  // The line whose staves are nearest to a height, measured from the top of #score (while measureLines runs).
  function nearestLine(y) {
    var best = -1, bestDistance = Infinity;
    for (var j = 0; j < lines.length; j++) {
      var L = lines[j];
      var d = y < L.staffTop ? L.staffTop - y : (y > L.staffBottom ? y - L.staffBottom : 0);
      if (d < bestDistance) { bestDistance = d; best = j; }
    }
    return best;
  }

  // A speed that changes on the way: OSMD draws "♩ = 144" at one height over the staff, on top of a high note or its
  // finger number. Each mark after the first moves up clear of what is drawn below it. A song with one speed is left
  // exactly as it was. `lines` holds the staves (not yet the shapes), measured from the top of #score.
  function liftTempoMarks(shapes, origin) {
    var marks = [];
    for (var i = 0; i < shapes.length; i++) {
      if (shapes[i].tagName.toLowerCase() === "text" && /=\s*\d/.test(shapes[i].textContent) && tempoMark(shapes[i])) { marks.push(shapes[i]); }
    }
    if (marks.length < 2) { return; }
    var boxes = Array.prototype.map.call(shapes, function (el) { return el.getBoundingClientRect(); });
    for (var m = 1; m < marks.length; m++) {
      var parts = [marks[m]], before = marks[m].previousElementSibling;
      while (before && /^(path|rect)$/i.test(before.tagName) && tempoMark(before) && parts.length < 3) { parts.push(before); before = before.previousElementSibling; }
      var left = Infinity, right = -Infinity, top = Infinity, bottom = -Infinity;
      parts.forEach(function (el) {
        var b = el.getBoundingClientRect();
        left = Math.min(left, b.left); right = Math.max(right, b.right || b.left); top = Math.min(top, b.top); bottom = Math.max(bottom, b.bottom);
      });
      // The line the mark stands over, and half way up to the staves above it: what is higher belongs to that line.
      var l = nearestLine((top + bottom) / 2 - origin.top);
      var ceiling = l > 0 ? (lines[l - 1].staffBottom + lines[l].staffTop) / 2 + origin.top : -Infinity;
      // Finger numbers over a chord stand in a pile, so clearing one can meet the next: again until nothing is in the way.
      var up = 0, moved = true;
      while (moved) {
        moved = false;
        for (var k = 0; k < shapes.length; k++) {
          var b = boxes[k];
          if (parts.indexOf(shapes[k]) >= 0 || (b.width === 0 && b.height === 0)) { continue; }
          if (b.right < left - 2 || b.left > right + 2 || b.bottom < top - up || b.top >= bottom - up) { continue; }
          if ((b.top + b.bottom) / 2 > ceiling && bottom - b.top + 3 > up) { up = bottom - b.top + 3; moved = true; }
        }
      }
      if (!up) { continue; }
      var matrix = marks[m].getScreenCTM(), distance = up / ((matrix && matrix.d) || 1);
      parts.forEach(function (el) { el.setAttribute("transform", "translate(0 " + (-distance) + ")"); });
    }
  }

  function paint(el, color, faded) {
    if (!el) { return; }
    // Left-out notes are lighter as well as grey, so they do not rely on colour alone. A plain attribute: no filter.
    if (faded) { el.setAttribute("opacity", "0.55"); el._ptFaded = true; }
    else if (el._ptFaded) { el.removeAttribute("opacity"); el._ptFaded = false; }
    el.setAttribute("fill", color);
    el.setAttribute("stroke", color);
    var parts = el.querySelectorAll ? el.querySelectorAll("path, rect, text") : [];
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].getAttribute("fill") !== "none") { parts[i].setAttribute("fill", color); }
      parts[i].setAttribute("stroke", color);
    }
  }

  function colorOf(key) {
    if (current.indexOf(key) >= 0) { return COLORS.current; }
    if (marked[key]) { return COLORS[marked[key]] || COLORS.plain; }
    return dropped[key] ? COLORS.dropped : COLORS.plain;
  }

  function shownState(key) {
    if (current.indexOf(key) >= 0) { return "current"; }
    return marked[key] || "plain";
  }

  // A shape next to the notehead, so a mark is not colour alone. Left out of the tap target.
  function glyph(state) {
    if (state === "correct") { return "✓"; }
    if (state === "wrong" || state === "slip") { return "×"; }
    if (state === "missed") { return "–"; }
    if (state === "late") { return "›"; }
    if (state === "early") { return "‹"; }
    if (state === "current") { return "•"; }
    return "";
  }

  // Bar numbers grey and italic: once per drawing, a handful of labels (one per line), never during a run.
  function styleBarNumbers(o) {
    var pages = (o.GraphicSheet && o.GraphicSheet.MusicPages) || [];
    for (var p = 0; p < pages.length; p++) {
      var systems = pages[p].MusicSystems || [];
      for (var s = 0; s < systems.length; s++) {
        var labels = systems[s].MeasureNumberLabels || [];
        for (var l = 0; l < labels.length; l++) {
          var node = labels[l].SVGNode;
          if (!node) { continue; }
          var texts = node.tagName && node.tagName.toLowerCase() === "text" ? [node] : node.querySelectorAll("text");
          for (var t = 0; t < texts.length; t++) {
            texts[t].setAttribute("fill", BAR_NUMBER);
            texts[t].setAttribute("font-style", "italic");
            texts[t].classList.add("pt-bar-number");
          }
        }
      }
    }
  }

  // Lesson examples only (the page's body has the class pt-centered): a short example was drawn at the top left of a
  // wide box. Trim the drawing to the music itself, with a small margin, so the page can put it in the middle of the
  // box (UX plan 5.7). Once per drawing, after the note maps are built: an example has no taps, marks or outlines, which
  // would need the maps to match the trimmed drawing. The practice screen never has the class.
  function centerMusic() {
    if (!document.body.classList.contains("pt-centered")) { return; }
    var svg = document.querySelector("#score svg");
    if (!svg || !svg.getBBox || !svg.viewBox || !svg.viewBox.baseVal) { return; }
    var vb = svg.viewBox.baseVal, shown = svg.getBoundingClientRect().width;
    if (!vb.width || !shown) { return; }
    var box = svg.getBBox();
    if (!box.width || !box.height) { return; }
    var pad = 6, scale = shown / vb.width;
    // Never wider than the drawing was: music that fills the box keeps its width.
    var w = Math.min(box.width + 2 * pad, Math.max(vb.width, box.width));
    var h = box.height + 2 * pad;
    svg.setAttribute("viewBox", (box.x - (w - box.width) / 2) + " " + (box.y - pad) + " " + w + " " + h);
    svg.setAttribute("width", String(Math.ceil(w * scale)));
    svg.setAttribute("height", String(Math.ceil(h * scale)));
    svg.style.display = "block";
    svg.style.margin = "0 auto";
  }

  function clearBadge(el) {
    if (el._ptMark && el._ptMark.parentNode) { el._ptMark.parentNode.removeChild(el._ptMark); }
    el._ptMark = null;
  }

  // --- Learn it by heart: bars whose notes are off the page (docs/BY-HEART.md) ---

  // The shapes themselves disappear; nothing is laid over them. So a hidden bar keeps its staff and bar lines, clef, key
  // and time signatures exactly, and the bars beside it keep every shape of their own, whatever reaches over the bar line.
  // Everything drawn that is not known to be one of those counts as music and is hidden with its bar: a mark this code
  // has never met disappears rather than gives a bar away. Once per drawing, and only when a bar is hidden for the first
  // time, so an ordinary run never does this work.
  function findInk() {
    ink = [];
    for (var m = 0; m < measureBoxes.length; m++) { ink.push([]); }
    if (!shapes) { findShapes(); }
    for (var i = 0; i < shapes.length; i++) {
      if (!shapes[i].music) { continue; }
      shapes[i].el._ptBars = shapes[i].bars;
      for (var b = 0; b < shapes[i].bars.length; b++) { ink[shapes[i].bars[b]].push(shapes[i].el); }
    }
  }

  // Every shape of the drawing, the bars it belongs to, and whether it is their music (notes, numbers, chord names,
  // slurs) or what a bar hidden by heart keeps (staff, bar lines, clef, signatures, brace, speed). A bar line belongs to
  // the bars on both sides of it, a slur to every bar it reaches. Once per drawing, only when bars are first faded or
  // hidden; it reads the drawing and changes nothing.
  function findShapes() {
    shapes = [];
    var score = document.getElementById("score"), svg = score.querySelector("svg");
    if (!svg) { return; }
    var origin = score.getBoundingClientRect();
    var owned = labelBars(), staves = [], unit = 10 * (osmd.zoom || 1), list = osmd.GraphicSheet.MeasureList;
    // Where OSMD put the top left corner of each bar on each staff. (measureBoxes hold a bar's notes, not its staff lines:
    // a bar whose notes all hang low has a box that starts below the staff's first line.)
    for (var a = 0; a < list.length; a++) {
      for (var s = 0; s < list[a].length; s++) {
        var ps = list[a][s] && list[a][s].PositionAndShape;
        if (ps && ps.AbsolutePosition) { staves.push({ m: a, x: ps.AbsolutePosition.x * unit, y: ps.AbsolutePosition.y * unit }); }
      }
    }
    // Null for the few points of staff that show a new key at the end of a line: a group of its own, but no bar.
    function barAtCorner(x, y) {
      for (var i = 0; i < staves.length; i++) { if (Math.abs(staves[i].x - x) < 4 && Math.abs(staves[i].y - y) < 4) { return staves[i].m; } }
      return null;
    }
    function place(el) {
      var r = el.getBoundingClientRect();
      return { x0: r.left - origin.left - 8, x1: r.right - origin.left - 8, y: (r.top + r.bottom) / 2 - origin.top - TOP };
    }
    // The bars of one line of music that a shape reaches into: a tie or a slur belongs to each of them.
    function barsUnder(p) {
      var line = -1, near = Infinity, out = [], i, b;
      for (i = 0; i < lines.length; i++) {
        var y = p.y + TOP;
        var d = y < lines[i].staffTop ? lines[i].staffTop - y : (y > lines[i].staffBottom ? y - lines[i].staffBottom : 0);
        if (d < near) { near = d; line = i; }
      }
      var nearest = -1, away = Infinity, mid = (p.x0 + p.x1) / 2;
      for (i = 0; i < measureBoxes.length; i++) {
        if (lineOfMeasure[i] !== line || !measureBoxes[i].length) { continue; }
        b = measureBoxes[i][0];
        if (Math.min(p.x1, b.x + b.w) - Math.max(p.x0, b.x) > 2) { out.push(i); }
        var off = mid < b.x ? b.x - mid : (mid > b.x + b.w ? mid - b.x - b.w : 0);
        if (off < away) { away = off; nearest = i; }
      }
      return out.length ? out : (nearest < 0 ? [] : [nearest]);
    }
    // The bars that end or begin at a bar line, or at the piece of one between the staves.
    function barsBeside(p) {
      var near = barsUnder(p), line = near.length ? lineOfMeasure[near[0]] : -1, mid = (p.x0 + p.x1) / 2, out = [];
      for (var i = 0; i < measureBoxes.length; i++) {
        var b = lineOfMeasure[i] === line && measureBoxes[i][0];
        if (b && (Math.abs(mid - b.x) < unit || Math.abs(mid - b.x - b.w) < unit)) { out.push(i); }
      }
      return out.length ? out : near;
    }
    function add(el, bars, music) { shapes.push({ el: el, bars: bars, music: music }); }
    function withOwn(own, bars) { if (own !== null && bars.indexOf(own) < 0) { bars.push(own); } return bars; }
    function named(el, names) { return names.test(el.getAttribute("class") || ""); }
    var STAYS = /vf-(clef|keysignature|timesignature|connector|brace)|pt-bar-number/;

    var groups = svg.querySelectorAll(".vf-measure");
    for (var g = 0; g < groups.length; g++) {
      var staff = 0, own = null, parts = groups[g].children;
      for (var c = 0; c < parts.length; c++) {
        var el = parts[c], tag = el.tagName.toLowerCase();
        if (tag === "path" && el.getAttribute("fill") === "none" && staff < 5) {   // the staff lines come first
          if (staff === 0) { var at = place(el); own = barAtCorner(at.x0, at.y); }
          staff++;
          add(el, own === null ? barsUnder(place(el)) : [own], false);
          continue;
        }
        if (tag === "rect") {     // a bar line, as tall as the staff, or the stem of a tempo mark's note
          var tall = el.getBoundingClientRect().height > 3 * unit;
          add(el, tall ? withOwn(own, barsBeside(place(el))) : own === null ? barsUnder(place(el)) : [own], false);
          continue;
        }
        if (named(el, STAYS) || tempoMark(el)) { add(el, own === null ? barsUnder(place(el)) : [own], false); continue; }
        add(el, withOwn(own, named(el, /vf-(stavetie|curve)/) ? barsUnder(place(el)) : []), true);
      }
    }
    // Finger numbers, chord names and anything else drawn beside the bars.
    function beside(parent) {
      for (var i = 0; i < parent.children.length; i++) {
        var child = parent.children[i], kind = child.tagName.toLowerCase();
        if (named(child, /vf-measure/) || kind === "defs" || kind === "style" || kind === "title") { continue; }
        if (kind === "g" && child.querySelector(".vf-measure, .staffline")) { beside(child); continue; }
        if (kind === "g" && !child.children.length) { continue; }
        if (named(child, /vf-connector/)) { add(child, barsBeside(place(child)), false); continue; }
        // The brace and the bar number stand before the first bar of their line, and are its.
        if (named(child, STAYS) || child.querySelector(".pt-bar-number")) { add(child, barsUnder(place(child)).slice(0, 1), false); continue; }
        add(child, owned.has(child) ? [owned.get(child)] : barsUnder(place(child)), true);
      }
    }
    beside(svg);
  }

  // Learn it by heart: a tap anywhere on a bar's part of the line, not only near its notes, which may be hidden.
  function wholeBarAt(x, y) {
    for (var m = 0; m < measureBoxes.length; m++) {
      var line = lines[lineOfMeasure[m]], box = measureBoxes[m][0];
      if (line && box && x >= box.x && x < box.x + box.w && y + TOP >= line.staffTop - 28 && y + TOP <= line.staffBottom + 28) { return m; }
    }
    return null;
  }

  // "♩ = 100": a note and the text after it, straight in the bar's group. It says nothing about the notes.
  function tempoMark(el) {
    var text = el.tagName.toLowerCase() === "text" ? el : el.nextElementSibling;
    while (text && text !== el && /^(path|rect)$/i.test(text.tagName) && text.getAttribute("fill") !== "none") { text = text.nextElementSibling; }
    return !el.getAttribute("class") && !!text && text.tagName.toLowerCase() === "text" && /=\s*\d/.test(text.textContent);
  }

  // The bar each finger number and chord name was made for: a wide name can stand partly over the next bar.
  function labelBars() {
    var out = new Map(), list = osmd.GraphicSheet.MeasureList;
    function keep(label, m) { var node = label && label.SVGNode; if (node) { out.set(node, m); } }
    for (var m = 0; m < list.length; m++) {
      for (var s = 0; s < list[m].length; s++) {
        var entries = (list[m][s] && list[m][s].staffEntries) || [];
        for (var e = 0; e < entries.length; e++) {
          (entries[e].FingeringEntries || []).forEach(function (f) { keep(f, m); });
          (entries[e].graphicalChordContainers || []).forEach(function (f) { keep(f.GraphicalLabel || f.graphicalLabel, m); });
        }
      }
    }
    return out;
  }

  function isCovered(el) {
    var bars = el._ptBars;
    for (var i = 0; bars && i < bars.length; i++) { if (covered[bars[i]]) { return true; } }
    return false;
  }

  function placeBadge(el, state) {
    clearBadge(el);
    // A tick over an empty bar would show where its notes are.
    if (el._ptKeys && covered[parseInt(el._ptKeys[0], 10)]) { return; }
    var mark = glyph(state);
    if (!mark || !el.getBoundingClientRect) { return; }
    var rect = el.getBoundingClientRect();
    if (rect.width < 1 || rect.height < 1) {
      if (!el._ptRetry) {
        el._ptRetry = true;
        requestAnimationFrame(function () { el._ptRetry = false; if (el.isConnected) { placeBadge(el, state); } });
      }
      return;
    }
    var score = document.getElementById("score");
    var origin = score.getBoundingClientRect();
    var badge = document.createElement("div");
    // A correct note's tick is small and light, with no disc, so a finger number under it stays readable (UX plan
    // 5.4). Every other mark keeps its disc. Still one element per note, as before.
    var light = state === "correct";
    badge.className = light ? "pt-mark pt-ok" : "pt-mark";
    badge.textContent = mark;
    badge.style.left = Math.max(0, rect.left - origin.left + rect.width - (light ? 3 : 8)) + "px";
    badge.style.top = Math.max(0, rect.top - origin.top - (light ? 8 : 10)) + "px";
    score.appendChild(badge);
    el._ptMark = badge;
  }

  // --- A hand's next move: an arrow beside its note, well before it is time ---

  // Every drawn piece of bar m and its neighbours, in #score's coordinates, with how bad it is to draw over it: words,
  // numbers and heads worst, stems and beams less, the empty inside of a slur's box little, staff lines hardly. Worked out
  // once for a bar, when a move first goes there: the drawing does not change.
  function takenIn(m) {
    if (taken[m]) { return taken[m]; }
    if (!shapes) { findShapes(); }
    var out = [], origin = document.getElementById("score").getBoundingClientRect();
    for (var i = 0; i < shapes.length; i++) {
      var bars = shapes[i].bars, near = false;
      for (var b = 0; b < bars.length && !near; b++) { near = Math.abs(bars[b] - m) <= 1 && lineOfMeasure[bars[b]] === lineOfMeasure[m]; }
      if (!near) { continue; }
      var el = shapes[i].el, tag = el.tagName.toLowerCase(), slur = /vf-(stavetie|curve)/.test(el.getAttribute("class") || "");
      var parts = tag === "g" ? el.querySelectorAll("path, text, rect") : [el];
      for (var p = 0; p < parts.length; p++) {
        var r = parts[p].getBoundingClientRect();
        if (r.width === 0 && r.height === 0) { continue; }
        if (slur && parts[p].getPointAtLength) { curvePieces(parts[p], origin, out); continue; }
        var text = parts[p].tagName.toLowerCase() === "text";
        var bad = !shapes[i].music && r.height < 3 ? 0.1 : text || parts[p].closest(".vf-notehead, .vf-modifiers") ? 12 : 6;
        out.push({ x0: r.left - origin.left, x1: r.right - origin.left, y0: r.top - origin.top, y1: r.bottom - origin.top, bad: bad,
                   digit: text && /^[1-5]$/.test(parts[p].textContent.trim()), head: !text && !!parts[p].closest(".vf-notehead") });
      }
    }
    return (taken[m] = out);
  }

  // A slur or tie as small pieces along its line: the box round a whole one holds the music under it too.
  function curvePieces(path, origin, out) {
    var long = path.getTotalLength(), to = path.getScreenCTM(), n = Math.max(4, Math.ceil(long / 4));
    for (var i = 0; i <= n; i++) {
      var q = path.getPointAtLength(long * i / n).matrixTransform(to), x = q.x - origin.left, y = q.y - origin.top;
      out.push({ x0: x - 2, x1: x + 2, y0: y - 2, y1: y + 2, bad: 12, digit: false });
    }
  }

  // Where an arrow of this size goes for the note `el` of bar m: as near as it can to the note's finger number, or to the
  // note, over nothing that is drawn but the lines of the staff, and never outside what is drawn on its line, which is all the
  // window may show. Nothing where there is no such place: no arrow is better than one over a number or a slur, or by the wrong note.
  function freePlace(el, m, right, w, h, unit, other) {
    var origin = document.getElementById("score").getBoundingClientRect(), r = el.getBoundingClientRect();
    var all = takenIn(m).concat(other || []), line = lines[lineOfMeasure[m]], top = line ? line.top - origin.top - window.scrollY : 0;
    var bottom = line ? line.bottom - origin.top - window.scrollY : Infinity;
    var head = { x0: r.left - origin.left, x1: r.right - origin.left, y0: r.top - origin.top, y1: r.bottom - origin.top };
    function inHead(o) { return o.x1 > head.x0 + 1 && o.x0 < head.x1 - 1 && o.y1 > head.y0 && o.y0 < head.y1; }
    // Whether a note beside this one, on the same staff, is more in line with the number.
    function isNeighbours(a, aside) {
      for (var k = 0; k < all.length; k++) {
        var o = all[k];
        if (o.head && !inHead(o) && Math.abs(o.y0 - head.y0) < 8 * unit && Math.abs((a.x0 + a.x1 - o.x0 - o.x1) / 2) < aside - 1) { return true; }
      }
      return false;
    }
    var x = (head.x0 + head.x1) / 2, number = null, far = Infinity, i;
    for (i = 0; i < all.length; i++) {
      // The number most in line with the note: in a squeezed bar a neighbour's stands at the same height.
      var a = all[i], up = Math.abs((a.y0 + a.y1) / 2 - (head.y0 + head.y1) / 2), aside = Math.abs((a.x0 + a.x1) / 2 - x);
      if (a.digit && aside < 1.3 * unit && up < 6 * unit && up + 8 * aside < far && !isNeighbours(a, aside)) { far = up + 8 * aside; number = a; }
    }
    var by = number || head, best = null, gap = 3, wide = window.innerWidth - origin.left - 2;
    // The numbers and notes of its own, and every other: an arrow nearer to another one would point out the wrong note, as
    // in a bar squeezed into a narrow window. Its notes with their sharps and flats, but without the stem.
    var others = [], own = number ? [number] : [], keys = { x0: head.x0, x1: head.x1, y0: Infinity, y1: -Infinity };
    for (i = 0; i < all.length; i++) {
      var mark = all[i];
      if (!mark.digit && !mark.head) { continue; }
      var mine = mark.digit ? number && Math.abs((mark.x0 + mark.x1 - by.x0 - by.x1) / 2) < 0.6 * unit
        : inHead(mark);
      if (!mine) { others.push(mark); } else if (mark.digit) { own.push(mark); }
      else { keys.y0 = Math.min(keys.y0, mark.y0); keys.y1 = Math.max(keys.y1, mark.y1); }
    }
    own.push(keys.y1 > keys.y0 ? keys : head);
    function nearest(list, x0, y0) {
      var least = Infinity;
      for (var k = 0; k < list.length; k++) {
        var o = list[k], dx = Math.max(0, o.x0 - x0 - w, x0 - o.x1), dy = Math.max(0, o.y0 - y0 - h, y0 - o.y1);
        least = Math.min(least, Math.hypot(dx, dy));
      }
      return least;
    }
    function tryAt(x0, y0, cost) {
      var clear = true;
      if (x0 < 2 || x0 + w > wide || y0 < Math.max(2, top) || y0 + h > bottom) { return; }
      for (var k = 0; k < all.length; k++) {
        var o = all[k], ox = Math.min(o.x1, x0 + w + 1) - Math.max(o.x0, x0 - 1), oy = Math.min(o.y1, y0 + h + 1) - Math.max(o.y0, y0 - 1);
        if (ox > 0 && oy > 0) { cost += o.bad * Math.max(ox * oy / unit, 1); clear = clear && o.bad < 1; }
      }
      if (clear && (!best || cost < best.cost) && nearest(own, x0, y0) + 0.15 * unit < nearest(others, x0, y0)) { best = { x: x0, y: y0, cost: cost }; }
    }
    // Left of the number first, where the eye comes from; then above it for the right hand, below for the left; then the right.
    var mid = (by.y0 + by.y1 - h) / 2, over = by.y0 - h - gap, under = by.y1 + gap, centre = (by.x0 + by.x1 - w) / 2;
    tryAt(by.x0 - w - gap, mid, 0);
    tryAt(centre, right ? over : under, 0.5);
    tryAt(by.x1 + gap, mid, 1);
    tryAt(centre, right ? under : over, 1.5);
    for (i = 1; i <= 12; i++) {
      var s = i * unit / 3;
      tryAt(by.x0 - w - gap, mid - s, 1 + i / 3); tryAt(by.x0 - w - gap, mid + s, 1 + i / 3);
      tryAt(centre, over - s, 1.5 + i / 3); tryAt(centre, under + s, 1.5 + i / 3);
      tryAt(by.x0 - w - gap - s, mid, 1.5 + i / 3); tryAt(by.x0 - w - s, over, 1.5 + i / 3);
    }
    // A crowded bar: anywhere round the note itself, the nearer the better.
    if (best && best.cost < 6) { return best; }
    for (var dx = -5; dx <= 5; dx++) {
      for (var dy = -14; dy <= 14; dy++) {
        var cx = dx * unit / 2, cy = dy * unit / 2;
        tryAt((head.x0 + head.x1 - w) / 2 + cx, (head.y0 + head.y1 - h) / 2 + cy, 2 + Math.hypot(cx, cy) / unit);
      }
    }
    return best;
  }

  function placeMoves() {
    for (var i = 0; i < moveBoxes.length; i++) { moveBoxes[i].remove(); }
    moveBoxes = [];
    var others = [];   // the arrows already placed
    for (var j = 0; j < moves.length; j++) {
      var m = parseInt(moves[j].key, 10), el = (noteMap[moves[j].key] || [])[0];
      // An arrow in a bar hidden by heart would show where its notes are.
      if (!el || covered[m]) { continue; }
      var unit = 10 * (osmd.zoom || 1), h = Math.round(Math.max(14, 1.5 * unit)), w = Math.round(1.45 * h);
      var at = freePlace(el, m, moves[j].right, w, h, unit, others);
      if (!at) { continue; }
      others.push({ x0: at.x - 2, x1: at.x + w + 2, y0: at.y - 2, y1: at.y + h + 2, bad: 12 });
      var ink = moves[j].right ? COLORS.right : COLORS.left, mid = h / 2, tip = w - 5, tail = 5, wing = h * 0.24;
      var box = document.createElement("div");
      box.className = "pt-move";
      box.style.left = at.x + "px"; box.style.top = at.y + "px";
      box.innerHTML = '<svg width="' + w + '" height="' + h + '"><rect x="0.75" y="0.75" width="' + (w - 1.5) + '" height="' + (h - 1.5) + '" rx="' + (h / 2 - 0.75) +
        '" fill="#fff" stroke="' + ink + '" stroke-width="1.5" stroke-dasharray="4 2.5"/><path d="M' + tail + " " + mid + "H" + tip + "M" + (tip - wing) + " " + (mid - wing) +
        "L" + tip + " " + mid + "L" + (tip - wing) + " " + (mid + wing) + '" fill="none" stroke="' + ink + '" stroke-width="' + Math.max(1.8, h * 0.13).toFixed(1) +
        '" stroke-linecap="round" stroke-linejoin="round"' + (moves[j].way < 0 ? ' transform="rotate(180 ' + w / 2 + " " + mid + ')"' : "") + "/></svg>";
      document.getElementById("score").appendChild(box);
      moveBoxes.push(box);
    }
  }

  function onlyDropped(el) {
    var keys = el._ptKeys || [];
    for (var i = 0; i < keys.length; i++) { if (!dropped[keys[i]]) { return false; } }
    return true;
  }

  function repaint(key) {
    var els = noteMap[key];
    if (!els) { return; }
    var state = shownState(key);
    var greyed = state === "plain" && dropped[key] === true;
    for (var i = 0; i < els.length; i++) {
      // A left-out note drawn in one group with a kept note stays black: a kept note is never shown grey.
      var alone = greyed && onlyDropped(els[i]);
      paint(els[i], greyed && !alone ? COLORS.plain : colorOf(key), alone);
      placeBadge(els[i], state);
    }
  }

  // #score's padding at the top (notation.html): room for a tempo mark above the first line, which was cut off.
  var TOP = 16;

  // The whole line of music a measure is on (every staff: right hand and left hand, and everything drawn above and
  // below them), in page coordinates, with a few pixels to spare. #score has TOP px of padding at the top.
  var SPARE = 6;
  function lineExtent(m) {
    var i = lineOfMeasure[m];
    if (i === undefined || i < 0 || !lines[i]) { return null; }
    return { top: Math.max(0, lines[i].top - SPARE), bottom: lines[i].bottom + SPARE };
  }

  // Where to scroll to show a line from its top. The first line of the piece shows as much of the page above it as
  // fits with its bass staff, so the tempo mark over it is not cut off (audit C9).
  // The height of the music the reader can see clearly: the window less the fade the app draws over its bottom edge
  // (`window.notationBottomFade`, upright only, UX plan 7.7), so the line being played is never under the fade.
  function clearHeight() {
    return Math.max(1, window.innerHeight - (window.notationBottomFade || 0));
  }

  function lineTarget(e) {
    var first = lineExtent(0);
    if (first && Math.abs(e.top - first.top) < 1) { return Math.max(0, Math.min(e.top, e.bottom - clearHeight())); }
    return Math.max(0, e.top);
  }

  // The tallest line of music, as lineExtent measures it.
  function tallestLine() {
    var most = 0;
    for (var i = 0; i < lines.length; i++) { most = Math.max(most, lines[i].bottom - lines[i].top + 2 * SPARE); }
    return most;
  }

  // The finger numbers struck at one moment stand in a stack, in the order of the keys: the lowest key's at the bottom.
  // OSMD orders one voice's numbers that way, but adds a second voice's after them, so an A, E and C with 1, 2 and 5 in two
  // voices read 5 1 2 from the top (The Easy Winners, bar 51). Before it places them, the voices' numbers are put in one
  // list, nearest the staff first, and the voices are put back when it is done.
  function stackFingersByKey(library) {
    var calculator = library.MusicSheetCalculator && library.MusicSheetCalculator.prototype;
    if (!calculator || !calculator.calculateFingerings || calculator.stacksByKey) { return; }
    var ABOVE = 0;   // OSMD's PlacementEnum.Above, which its file does not export
    var place = calculator.calculateFingerings;
    calculator.stacksByKey = true;
    calculator.calculateFingerings = function () {
      var changed = [];
      try { reorder(this, changed); } catch (e) { /* the library's own order, rather than no music */ }
      try { place.call(this); } finally { changed.forEach(function (c) { c[0].graphicalVoiceEntries = c[1]; }); }
    };

    function reorder(sheet, changed) {
      sheet.musicSystems.forEach(function (system) { system.StaffLines.forEach(function (line) { line.Measures.forEach(function (measure) {
        var up = sheet.getFingeringPlacement(measure) === ABOVE ? 1 : -1;
        measure.staffEntries.forEach(function (entry) {
          var numbers = [], voices = 0;
          entry.graphicalVoiceEntries.forEach(function (voice) {
            var own = voice.parentVoiceEntry.IsGrace ? [] : voice.parentVoiceEntry.TechnicalInstructions.filter(function (t) {
              return t.type === library.TechnicalInstructionType.Fingering;
            });
            if (own.length) { voices++; numbers = numbers.concat(own); }
          });
          if (voices < 2) { return; }
          numbers.sort(function (a, b) { return up * (a.sourceNote.Pitch.getHalfTone() - b.sourceNote.Pitch.getHalfTone()); });
          changed.push([entry, entry.graphicalVoiceEntries]);
          // No notes: OSMD looks through them for the highest, to guess whether to turn the list around.
          entry.graphicalVoiceEntries = [{ parentVoiceEntry: { IsGrace: false, TechnicalInstructions: numbers }, notes: [] }];
        });
      }); }); });
    }
  }

  // A sharp, flat or natural holds to the end of the bar on its own line or space, and a changed note there needs a new
  // one. OSMD 1.9.0 forgets a natural: it goes on believing the flat before it still holds. So in a bar that goes flat,
  // natural, flat, the last flat was not drawn (35 signs in four songs: Solace, Rondo alla Turca, March of the Wooden
  // Soldiers, Für Elise), and a natural played twice was drawn twice. After each note it is told what now holds there. A
  // note tied over from the bar before sets nothing.
  function rememberSigns(library) {
    var signs = library.AccidentalCalculator && library.AccidentalCalculator.prototype;
    if (!signs || !signs.checkAccidental || signs.remembers) { return; }
    var check = signs.checkAccidental;
    signs.remembers = true;
    signs.checkAccidental = function (graphicalNote, pitch) {
      check.call(this, graphicalNote, pitch);
      var note = graphicalNote.sourceNote, tie = note.NoteTie;
      if (!pitch || !this.currentInMeasureNoteAlterationsDict || (tie && note !== tie.StartNote)) { return; }
      this.currentInMeasureNoteAlterationsDict.setValue(pitch.FundamentalNote + 12 * pitch.Octave, pitch.AccidentalHalfTones);
    };
  }

  // Draws the score again at zoom `z`, laid out afresh. OSMD keeps the places it moved labels to (finger numbers,
  // chord names) when it lays a drawing out again, and the new layout starts from there: drawn again smaller, the
  // Arabesque's tallest line measured 323 px where a fresh drawing at the same zoom measures 266, so the fit shrank it
  // to zoom 0.85 where 1.04 fits (UX plan 6.5). A fresh layout costs little next to the drawing itself.
  function drawAt(o, z) {
    o.zoom = z;
    if (typeof o.updateGraphic === "function") { o.updateGraphic(); }
    o.render();
    drawings++;
    stillDrawing(drawGen);
    styleBarNumbers(o);
    buildMaps();
    measured(z, tallestLine());
  }

  // The tallest line is taller than the window: draw again, smaller, until it fits. Height grows about in step with
  // the zoom, but a smaller drawing can fit more bars on a line, so another try may be needed; at most four, never
  // below the floor. Each try is a fresh layout (`drawAt`). Returns the tallest line as drawn.
  function fitToView(o, view, floor, tallest) {
    for (var tries = 0; tallest > view && o.zoom > floor && tries < 4; tries++) {
      var fitted = Math.max(floor, Math.floor(o.zoom * (view - 4) / tallest * (tries ? 0.95 : 0.99) * 100) / 100);
      if (fitted >= o.zoom) { break; }
      drawAt(o, fitted);
      tallest = tallestLine();
    }
    return tallest;
  }

  // The zoom this score was fitted to before in a window of this size, if smaller than the zoom asked for and not
  // below the floor; 0 when there is none.
  function fittedAt(list, zoom, floor) {
    for (var i = 0; list && i < list.length; i++) {
      var k = list[i];
      if (k && k.width === window.innerWidth && k.height === window.innerHeight && k.zoom < zoom && k.zoom >= floor) { return k.zoom; }
    }
    return 0;
  }

  // Audit finding 4 (16 December 2026): sideways, most pieces were drawn two or three times before the music showed,
  // full size first, then smaller until the tallest line fitted. Hints are this piece's tallest line as drawn at some
  // zooms in a window of this width ([{width, zoom, tallest}]: measured on this iPad, or shipped with the app from the
  // browser test). A line's height depends on the window's width and the zoom, not on its height. When the largest
  // zoom measured, up to the one asked for, was too tall for this window, the first drawing is at the largest zoom
  // measured whose tallest line fits. Otherwise it is at the zoom asked for, as before. `fitToView` still checks the
  // drawing, and draws again if it does not fit. Returns the zoom to draw at, or 0 to keep the one asked for.
  // A line fits as the fit itself decides (`tallest > view` draws again), less 2 points for a browser that measures a
  // little differently from the one that made the shipped hints.
  var HINT_WIDTH = 8, HINT_SPARE = 2;
  function predictedZoom(hints, zoom, floor) {
    var room = window.innerHeight - HINT_SPARE, width = null, i, h;
    for (i = 0; hints && i < hints.length; i++) {
      h = hints[i];
      if (!h || !(h.zoom > 0) || !(h.tallest > 0) || Math.abs(h.width - window.innerWidth) > HINT_WIDTH) { continue; }
      if (width === null || Math.abs(h.width - window.innerWidth) < Math.abs(width - window.innerWidth)) { width = h.width; }
    }
    if (width === null || !(room > 0)) { return 0; }
    // One measurement per zoom, the first given (the app puts this iPad's own before the shipped ones).
    var seen = {}, near = null, fits = 0, smallest = null;
    for (i = 0; i < hints.length; i++) {
      h = hints[i];
      if (!h || h.width !== width || !(h.zoom > 0) || !(h.tallest > 0) || seen[h.zoom]) { continue; }
      seen[h.zoom] = true;
      if (h.zoom > zoom) { continue; }
      if (!near || h.zoom > near.zoom) { near = h; }
      if (h.tallest <= room && h.zoom > fits) { fits = h.zoom; }
      if (!smallest || h.zoom < smallest.zoom) { smallest = h; }
    }
    // Nothing measured at or below the zoom asked for, or the nearest one fits: draw as asked.
    if (!near || near.tallest <= room) { return 0; }
    if (fits) { return Math.max(floor, fits); }
    // Even the smallest drawing measured was too tall here: scale it down (it may take another drawing).
    return Math.max(floor, Math.min(zoom, Math.floor(smallest.zoom * room / smallest.tallest * 100) / 100));
  }

  // Every drawing of the latest load: its zoom and tallest line, reported so the app can keep them as hints.
  var measuredDrawings = [];
  function measured(z, tallest) { measuredDrawings.push({ zoom: z, tallest: Math.round(tallest) }); }

  // Keeps the line being played whole on screen, both staves, not only the top one. When it is not fully visible,
  // the line moves to the top of the screen (like turning a page). A line taller than the screen shows from its top,
  // moved down only as far as needed to keep the current note visible.
  function keepLineInView(m, el, smooth) {
    var e = lineExtent(m);
    if (!e) { return; }
    var target = lineTarget(e);
    // A line that fits the window but not above the fade (a rag on an iPad mini held upright) keeps the whole window,
    // as before the fade: it is not scrolled through like a line taller than the screen.
    var view = e.bottom - e.top <= clearHeight() ? clearHeight() : window.innerHeight;
    // By heart, some air for the edge around the bar being played, where there is room for it (`here`).
    if (hereBox) { e = { top: Math.max(0, e.top - Math.max(0, Math.min(10, view - (e.bottom - e.top)))), bottom: e.bottom }; target = Math.min(target, e.top); }
    var visible = e.top >= window.scrollY && e.bottom <= window.scrollY + view;
    // Reading ahead (audit C8): in the last bar of a line, when the next line is not in view but fits on the screen
    // together with this one, turn now, putting this line at the top with the next under it. When only one line fits
    // (a short sideways screen), nothing changes: the current line is never pushed off for the next.
    var next = lineExtent(m + 1);
    if (visible && next && next.top > (e.top + e.bottom) / 2 && next.bottom > window.scrollY + view && next.bottom - e.top <= view) {
      window.scrollTo({ top: Math.max(0, e.top), behavior: smooth && !window.notationReducedMotion ? "smooth" : "auto" });
      return;
    }
    if (visible) { return; }
    if (e.bottom - e.top > view && el) {
      var r = el.getBoundingClientRect();
      var noteBottom = r.bottom + window.scrollY + 30;
      if (noteBottom > target + view) { target = noteBottom - view; }
    }
    window.scrollTo({ top: Math.max(0, target), behavior: smooth && !window.notationReducedMotion ? "smooth" : "auto" });
  }

  function scrollTo(key) {
    var els = noteMap[key];
    if (!els || !els.length) { return; }
    keepLineInView(parseInt(key, 10), els[0], true);
  }

  // Chord names as chord sheets write them, for songs made from their chords: the drawing's own are "Cmaj6" and "C(9)".
  function nameChords(rules) {
    if (!rules || !rules.addChordName) { return; }
    rules.setChordSymbolLabelText(opensheetmusicdisplay.ChordSymbolEnum.majorsixth, "6");
    rules.addChordName("add9", "major", ["9"], [], []);
    rules.addChordName("madd9", "minor", ["9"], [], []);
  }

  var api = {
    // `exampleFloor`, for a lesson example only: draw it in the middle of its box, and smaller, down to this zoom,
    // when the zoom asked for would put it on more lines than at the floor.
    // `fittedBefore`, from the app: [{width, height, zoom}], the zoom this score was fitted to before in windows of
    // those sizes. In a window of the same size the first drawing is at that zoom, and when it fits, the only one.
    // `hints`, from the app: [{width, zoom, tallest}], this score's tallest line drawn at some zooms in windows of those
    // widths (`predictedZoom`); used when no window of this exact size has fitted it before.
    // `gen`, from the app: this request's number, sent back at once, after every drawing, and with the result.
    load: function (xml, zoom, fitFloor, exampleFloor, fittedBefore, hints, gen) {
      var myGen = (gen === undefined) ? null : gen;
      stillDrawing(myGen);
      var container = document.getElementById("score");
      var message = document.getElementById("message");
      container.innerHTML = ""; message.style.display = "none";
      document.body.classList.toggle("pt-centered", !!exampleFloor);
      marked = {}; current = []; dimmed = []; outlined = []; dropped = {};
      lines = []; lineOfMeasure = []; measureBoxes = []; noteMap = {};
      shapes = null; ink = null; covered = {}; hereBox = null; moves = []; moveBoxes = []; taken = {};
      // The practice screen can ask again before a long piece has finished drawing (it opens, then measures its
      // size). The older load then stops: it draws nothing more and reports nothing, so only the newest drawing counts.
      var seq = ++loadSeq;
      var superseded = { type: "superseded" };
      stackFingersByKey(opensheetmusicdisplay);
      rememberSigns(opensheetmusicdisplay);
      var mine = osmd = new opensheetmusicdisplay.OpenSheetMusicDisplay(container, {
        backend: "svg", autoResize: false, drawTitle: false, drawSubtitle: false, drawComposer: false, drawLyricist: false,
        // Measure numbers only at the start of each line (EngravingRules.RenderMeasureNumbersOnlyAtSystemStart),
        // so they no longer sit on top of finger numbers in the middle of a line.
        drawPartNames: false, drawPartAbbreviations: false, drawMeasureNumbers: true, drawMeasureNumbersOnlyAtSystemStart: true,
        autoBeam: true, followCursor: false,
        drawFingerings: true, newSystemFromXML: false, pageFormat: "Endless"
      });
      // Bar numbers smaller than finger numbers (and grey and italic once drawn, in styleBarNumbers), so the number
      // at the start of a line no longer reads as a finger number (UX plan 5.4).
      if (mine.EngravingRules) { mine.EngravingRules.MeasureNumberLabelHeight *= 0.75; }
      nameChords(mine.EngravingRules);
      return mine.load(xml).then(function () {
        if (seq !== loadSeq) { return superseded; }
        mine.zoom = zoom || 1.0;
        var before = fitFloor ? fittedAt(fittedBefore, mine.zoom, fitFloor) : 0;
        var predicted = (fitFloor && !before) ? predictedZoom(hints, mine.zoom, fitFloor) : 0;
        if (before) { mine.zoom = before; } else if (predicted) { mine.zoom = predicted; }
        drawGen = myGen;
        mine.render();
        drawings = 1;
        stillDrawing(myGen);
        styleBarNumbers(mine);
        buildMaps();
        measuredDrawings = [];
        measured(mine.zoom, tallestLine());
        // A line taller than the window would lose its bass staff (or its highest notes) off the screen: an iPad held
        // sideways, mostly, or a piece that reaches far above or below the staves. With a fit floor, draw again,
        // smaller, so the tallest line fits whole, measured from what is drawn (`fitToView`: at most four more
        // drawings, never below the floor). Only when needed: a screen where the music fits draws once.
        var tallest = tallestLine(), view = window.innerHeight;
        if (fitFloor && view > 0 && tallest > view && mine.zoom > fitFloor) {
          tallest = fitToView(mine, view, fitFloor, tallest);
        }
        // A lesson example is drawn larger than it used to be, but never on more lines than at its floor (the size
        // examples had before): a scale that fitted on one line still does. The largest zoom that keeps the floor's
        // line count, in three halvings; an example that fits draws once.
        if (exampleFloor && exampleFloor < mine.zoom && lines.length > 1) {
          var wanted = mine.zoom, many = lines.length;
          drawAt(mine, exampleFloor);
          var few = lines.length, lo = exampleFloor, hi = wanted;
          if (few < many) {
            for (var halving = 0; halving < 3; halving++) {
              var mid = (lo + hi) / 2;
              drawAt(mine, mid);
              if (lines.length <= few) { lo = mid; } else { hi = mid; }
            }
          } else {
            lo = wanted;
          }
          if (mine.zoom !== lo) { drawAt(mine, lo); }
          tallest = tallestLine();
        }
        centerMusic();
        // `measured`: each drawing's zoom and tallest line, hints for the next first drawing at this width.
        var info = { type: "loaded", gen: myGen, measures: measureBoxes.length, notes: Object.keys(noteMap).length,
                     zoom: mine.zoom, tallestLine: Math.round(tallest), view: view, width: window.innerWidth,
                     drawings: drawings, measured: measuredDrawings.slice(), predicted: !!predicted };
        // How tall an example's box must be to show all of it (the page's own padding, 10 above and below, included).
        var example = exampleFloor ? document.querySelector("#score svg") : null;
        if (example) { info.exampleHeight = Math.ceil(example.getBoundingClientRect().height) + 20; }
        return whenShown().then(function (ms) {
          // A newer load came meanwhile and cleared this drawing: it reports its own.
          if (seq !== loadSeq) { return superseded; }
          info.shownMs = ms;
          post(info);
          return info;
        });
      }).catch(function (error) {
        if (seq !== loadSeq) { return superseded; }
        message.textContent = "This score could not be drawn: " + (error && error.message ? error.message : error);
        message.style.display = "block";
        var info = { type: "error", gen: myGen, message: String(error && error.message ? error.message : error) };
        post(info);
        return info;
      });
    },
    hasKeys: function (keys) {
      var missing = [];
      for (var i = 0; i < keys.length; i++) { if (!noteMap[keys[i]]) { missing.push(keys[i]); } }
      return missing;
    },
    setCurrent: function (keys, scroll) {
      var old = current;
      current = keys || [];
      for (var i = 0; i < old.length; i++) { repaint(old[i]); }
      for (var j = 0; j < current.length; j++) { repaint(current[j]); }
      if (scroll !== false && current.length) { scrollTo(current[0]); }
    },
    mark: function (keys, state) {
      for (var i = 0; i < keys.length; i++) {
        if (state === "clear") { delete marked[keys[i]]; } else { marked[keys[i]] = state; }
        repaint(keys[i]);
      }
    },
    // Each hand's next move: an arrow beside its note, the way the hand goes on the keys (`way` +1: to the right). `keys`,
    // `rights` (the right hand's) and `ways` go together. The music does not move, and nothing is redrawn.
    setMoves: function (keys, rights, ways) {
      moves = (keys || []).map(function (k, i) { return { key: k, right: !!rights[i], way: ways[i] }; });
      placeMoves();
    },
    // For the browser test.
    moveBoxes: function () { return moveBoxes; },
    // Notes an easier version leaves out: grey and lighter, with no badge (they are not graded). The app calls this
    // once after each load. clearMarks leaves them grey.
    setDropped: function (keys) {
      var old = Object.keys(dropped);
      dropped = {};
      for (var i = 0; i < (keys || []).length; i++) { dropped[keys[i]] = true; }
      for (var j = 0; j < old.length; j++) { if (!dropped[old[j]]) { repaint(old[j]); } }
      for (var k = 0; k < (keys || []).length; k++) { repaint(keys[k]); }
      return (keys || []).length;
    },
    clearMarks: function () {
      var keys = Object.keys(marked);
      marked = {};
      for (var i = 0; i < keys.length; i++) { repaint(keys[i]); }
    },
    // Fades every bar outside first...last so the practice passage stands out: everything drawn for those bars, the
    // finger numbers, chord names and pieces of bar line included, in a pale shade of its own colour (`paleRules`). A
    // shape that also belongs to a bar inside the passage (the bar line between them, a slur across it) is not faded.
    // A class on each shape: no redraw, and nothing is laid over the music.
    setRange: function (first, last) {
      for (var i = 0; i < dimmed.length; i++) { dimmed[i].classList.remove("pt-dim"); }
      dimmed = [];
      if (first === null || first === undefined || (first <= 0 && last >= measureBoxes.length - 1)) { return; }
      if (!shapes) { findShapes(); }
      for (var s = 0; s < shapes.length; s++) {
        var bars = shapes[s].bars, inside = !bars.length;
        for (var b = 0; b < bars.length && !inside; b++) { inside = bars[b] >= first && bars[b] <= last; }
        if (!inside) { shapes[s].el.classList.add("pt-dim"); dimmed.push(shapes[s].el); }
      }
    },
    // After a run: one outline around the measure to work on (every staff of it on its line), or none for -1/null.
    // Drawn from the boxes measured at load, like the edge by heart (`here`): no redraw, and it takes no taps.
    outline: function (m) {
      for (var i = 0; i < outlined.length; i++) { outlined[i].remove(); }
      outlined = [];
      var boxes = (m === null || m === undefined || m < 0) ? null : measureBoxes[m];
      if (!boxes || !boxes.length) { return; }
      var x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
      for (var b = 0; b < boxes.length; b++) {
        x0 = Math.min(x0, boxes[b].x); y0 = Math.min(y0, boxes[b].y);
        x1 = Math.max(x1, boxes[b].x + boxes[b].w); y1 = Math.max(y1, boxes[b].y + boxes[b].h);
      }
      var d = document.createElement("div");
      d.className = "pt-outline";
      d.style.left = (x0 + 8 - 6) + "px"; d.style.top = (y0 + TOP - 16) + "px";
      d.style.width = (x1 - x0 + 12) + "px"; d.style.height = (y1 - y0 + 32) + "px";
      document.getElementById("score").appendChild(d);
      outlined.push(d);
      // Bring its whole line into view only when it is not fully on screen, without animation.
      keepLineInView(m, null, false);
    },
    // Learn it by heart: takes the notes of these bars off the page, and puts back those of every other bar. The bars in
    // `fading` fade out; the rest go at once. The marks of a bar that comes back come with it.
    cover: function (bars, fading) {
      var next = {}, soft = {}, changed = [], i, m;
      for (i = 0; i < (bars || []).length; i++) { next[bars[i]] = true; }
      for (i = 0; i < (fading || []).length; i++) { soft[fading[i]] = true; }
      for (m = 0; m < measureBoxes.length; m++) { if (!next[m] !== !covered[m]) { changed.push(m); } }
      if (!changed.length) { return; }
      if (!ink) { findInk(); }
      covered = next;
      var isChanged = {};
      for (i = 0; i < changed.length; i++) {
        m = changed[i];
        isChanged[m] = true;
        for (var k = 0; k < ink[m].length; k++) {
          var away = isCovered(ink[m][k]);
          ink[m][k].classList.toggle("pt-fading", away && !!soft[m]);
          ink[m][k].classList.toggle("pt-away", away);
        }
      }
      // Badges leave a hidden bar and come back with it.
      var keys = Object.keys(marked).concat(current);
      for (i = 0; i < keys.length; i++) { if (isChanged[parseInt(keys[i], 10)]) { repaint(keys[i]); } }
      if (moves.length) { placeMoves(); }
    },
    // Learn it by heart: a soft edge around the bar being played, so the learner sees where they are when its notes are
    // hidden, and its line in view. As tall as everything on that line, so its shape says nothing. -1: none.
    here: function (m, scroll) {
      var boxes = (m === null || m === undefined || m < 0) ? null : measureBoxes[m], line = boxes && lines[lineOfMeasure[m]];
      if (!boxes || !boxes.length || !line) { if (hereBox) { hereBox.remove(); hereBox = null; } return; }
      if (!hereBox) {
        hereBox = document.createElement("div");
        hereBox.className = "pt-here";
        document.getElementById("score").appendChild(hereBox);
      }
      var unit = 10 * (osmd.zoom || 1), top = Math.max(2, line.top - 2, line.staffTop - 6 * unit), bottom = Math.min(line.bottom + 2, line.staffBottom + 8 * unit);
      hereBox.style.left = (boxes[0].x + 8 + 2) + "px"; hereBox.style.width = (boxes[0].w - 4) + "px";
      hereBox.style.top = top + "px"; hereBox.style.height = (bottom - top) + "px";
      if (scroll !== false) { keepLineInView(m, null, true); }
    },
    scrollToMeasure: function (m) {
      var e = lineExtent(m);
      if (e) { window.scrollTo({ top: lineTarget(e), behavior: "auto" }); }
    },
    // For the browser test: the line a measure is on, in page coordinates.
    lineExtent: function (m) { return lineExtent(m); },
    tallestLine: function () { return tallestLine(); },
    // For the browser test: every line as measured, and which line each measure is on.
    lines: function () { return { lines: lines, lineOfMeasure: lineOfMeasure }; },
    keys: function () { return Object.keys(noteMap); },
    // For the browser test: the bars hidden now, and what is hidden with each bar.
    covers: function () { return { bars: Object.keys(covered).map(Number), ink: ink }; },
    // The drawn elements of one note, for the browser test.
    keyElements: function (key) { return noteMap[key] || []; },
    // Which measure a point lands on. `slop` (default 28px, about a fingertip) still counts just outside the bar,
    // so a tap on a note sitting above the staff hits. A point inside a bar wins over a neighbour's slop.
    // Returns null when nothing is close, so a tap in empty space does not jump.
    measureAt: function (x, y, boxes, slop) { return measureAt(x, y, boxes || measureBoxes, slop); }
  };

  function boxDistance(x, y, box) {
    var dx = x < box.x ? box.x - x : (x > box.x + box.w ? x - (box.x + box.w) : 0);
    var dy = y < box.y ? box.y - y : (y > box.y + box.h ? y - (box.y + box.h) : 0);
    return Math.sqrt(dx * dx + dy * dy);
  }

  function measureAt(x, y, boxes, slop) {
    if (slop === undefined || slop === null) { slop = 28; }
    var inside = null, insideScore = Infinity, near = null, nearDist = Infinity;
    for (var m = 0; m < boxes.length; m++) {
      var row = boxes[m] || [];
      for (var b = 0; b < row.length; b++) {
        var box = row[b];
        var dist = boxDistance(x, y, box);
        if (dist === 0) {
          var cx = box.x + box.w / 2, cy = box.y + box.h / 2;
          var score = (x - cx) * (x - cx) + (y - cy) * (y - cy);
          if (score < insideScore) { inside = m; insideScore = score; }
        } else if (dist <= slop && dist < nearDist) {
          near = m; nearDist = dist;
        }
      }
    }
    return inside !== null ? inside : near;
  }

  window.notation = api;
  // A tap, not a scroll. Movement past a fingertip, a long press, or a second finger does not move the play position.
  var gesture = null;
  var lastPosted = { measure: -1, at: 0 };
  document.addEventListener("pointerdown", function (event) {
    if (event.pointerType === "mouse" && event.button !== 0) { return; }
    if (gesture && gesture.id !== event.pointerId) { gesture = null; return; }
    gesture = { id: event.pointerId, x: event.pageX, y: event.pageY, t: Date.now(), moved: false };
  }, true);
  document.addEventListener("pointermove", function (event) {
    if (!gesture || event.pointerId !== gesture.id) { return; }
    var dx = event.pageX - gesture.x, dy = event.pageY - gesture.y;
    if (dx * dx + dy * dy > 18 * 18) { gesture.moved = true; }
  }, true);
  document.addEventListener("pointerup", function (event) {
    if (!gesture || event.pointerId !== gesture.id) { return; }
    var g = gesture;
    gesture = null;
    if (g.moved || Date.now() - g.t > 600) { return; }
    var m = hereBox || ink ? wholeBarAt(event.pageX - 8, event.pageY - TOP) : null;
    if (m === null) { m = measureAt(event.pageX - 8, event.pageY - TOP, measureBoxes, 28); }
    if (m === null || m === undefined) { return; }
    var now = Date.now();
    if (m === lastPosted.measure && now - lastPosted.at < 400) { return; }
    lastPosted = { measure: m, at: now };
    post({ type: "measureTapped", measure: m });
  }, true);
  document.addEventListener("pointercancel", function (event) {
    if (gesture && event.pointerId === gesture.id) { gesture = null; }
  }, true);
  post({ type: "ready" });
})();
