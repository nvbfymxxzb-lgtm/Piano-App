// Draws a score with OpenSheetMusicDisplay and lets the app colour notes by "measure:midi:onset" keys.
(function () {
  "use strict";
  var COLORS = { current: "#1565c0", correct: "#2e7d32", wrong: "#c62828", missed: "#c62828", late: "#ef6c00", early: "#ef6c00", slip: "#c62828", plain: "#000000", dropped: "#a8a8a8" };
  var osmd = null;
  var noteMap = {};      // key -> [svg elements]
  var measureBoxes = []; // per measure: [{x, y, w, h}] one per staff line it appears on
  var marked = {};       // key -> state
  var current = [];
  var dimmed = [];
  var outlined = []; // the outline around the measure to work on, after a run
  var dropped = {};  // key -> true: notes an easier version leaves out. Set once after a load, never during a run.

  function post(message) {
    try {
      if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.notation) {
        window.webkit.messageHandlers.notation.postMessage(message);
      }
    } catch (e) { /* not inside the app */ }
    window.lastNotationMessage = message;
  }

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

  function clearBadge(el) {
    if (el._ptMark && el._ptMark.parentNode) { el._ptMark.parentNode.removeChild(el._ptMark); }
    el._ptMark = null;
  }

  function placeBadge(el, state) {
    clearBadge(el);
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
    badge.className = "pt-mark";
    badge.textContent = mark;
    badge.style.left = Math.max(0, rect.left - origin.left + rect.width - 8) + "px";
    badge.style.top = Math.max(0, rect.top - origin.top - 10) + "px";
    score.appendChild(badge);
    el._ptMark = badge;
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

  // The whole line of music a measure is on (every staff: right hand and left hand), in page coordinates,
  // with room for finger numbers above and below. #score has TOP px of padding at the top.
  function lineExtent(m) {
    var boxes = measureBoxes[m];
    if (!boxes || !boxes.length) { return null; }
    var y0 = Infinity, y1 = -Infinity;
    for (var b = 0; b < boxes.length; b++) { y0 = Math.min(y0, boxes[b].y); y1 = Math.max(y1, boxes[b].y + boxes[b].h); }
    return { top: y0 + TOP - 34, bottom: y1 + TOP + 30 };
  }

  // Where to scroll to show a line from its top. The first line of the piece shows as much of the page above it as
  // fits with its bass staff, so the tempo mark over it is not cut off (audit C9).
  function lineTarget(e) {
    var first = lineExtent(0);
    if (first && Math.abs(e.top - first.top) < 1) { return Math.max(0, Math.min(e.top, e.bottom - window.innerHeight)); }
    return Math.max(0, e.top);
  }

  // The tallest line of music, as lineExtent measures it.
  function tallestLine() {
    var most = 0;
    for (var m = 0; m < measureBoxes.length; m++) {
      var e = lineExtent(m);
      if (e) { most = Math.max(most, e.bottom - e.top); }
    }
    return most;
  }

  // Keeps the line being played whole on screen, both staves, not only the top one. When it is not fully visible,
  // the line moves to the top of the screen (like turning a page). A line taller than the screen shows from its top,
  // moved down only as far as needed to keep the current note visible.
  function keepLineInView(m, el, smooth) {
    var view = window.innerHeight;
    var e = lineExtent(m);
    if (!e) { return; }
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
    var target = lineTarget(e);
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

  var api = {
    load: function (xml, zoom, fitFloor) {
      var container = document.getElementById("score");
      var message = document.getElementById("message");
      container.innerHTML = ""; message.style.display = "none";
      marked = {}; current = []; dimmed = []; outlined = []; dropped = {};
      osmd = new opensheetmusicdisplay.OpenSheetMusicDisplay(container, {
        backend: "svg", autoResize: false, drawTitle: false, drawSubtitle: false, drawComposer: false, drawLyricist: false,
        // Measure numbers only at the start of each line (EngravingRules.RenderMeasureNumbersOnlyAtSystemStart),
        // so they no longer sit on top of finger numbers in the middle of a line.
        drawPartNames: false, drawPartAbbreviations: false, drawMeasureNumbers: true, drawMeasureNumbersOnlyAtSystemStart: true,
        autoBeam: true, followCursor: false,
        drawFingerings: true, newSystemFromXML: false, pageFormat: "Endless"
      });
      return osmd.load(xml).then(function () {
        osmd.zoom = zoom || 1.0;
        osmd.render();
        buildMaps();
        // A line taller than the window would lose its bass staff below the screen (an iPad held sideways, mostly).
        // With a fit floor, draw again, smaller, so the tallest line fits whole. Height grows about in step with the
        // zoom, but a smaller drawing can fit more bars on a line, so a second try may be needed; at most three, and
        // never below the floor. Only when needed: a screen where the music fits draws once.
        var tallest = tallestLine(), view = window.innerHeight;
        for (var tries = 0; fitFloor && view > 0 && tallest > view && osmd.zoom > fitFloor && tries < 3; tries++) {
          var fitted = Math.max(fitFloor, Math.floor(osmd.zoom * (view - 6) / tallest * (tries ? 0.96 : 0.98) * 100) / 100);
          if (fitted >= osmd.zoom) { break; }
          osmd.zoom = fitted;
          osmd.render();
          buildMaps();
          tallest = tallestLine();
        }
        var info = { type: "loaded", measures: measureBoxes.length, notes: Object.keys(noteMap).length,
                     zoom: osmd.zoom, tallestLine: Math.round(tallest), view: view };
        post(info);
        return info;
      }).catch(function (error) {
        message.textContent = "This score could not be drawn: " + (error && error.message ? error.message : error);
        message.style.display = "block";
        var info = { type: "error", message: String(error && error.message ? error.message : error) };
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
    // Fades every measure outside first...last so the practice passage stands out.
    setRange: function (first, last) {
      var container = document.getElementById("score");
      for (var i = 0; i < dimmed.length; i++) { dimmed[i].remove(); }
      dimmed = [];
      if (first === null || first === undefined) { return; }
      for (var m = 0; m < measureBoxes.length; m++) {
        if (m >= first && m <= last) { continue; }
        for (var b = 0; b < measureBoxes[m].length; b++) {
          var box = measureBoxes[m][b];
          var d = document.createElement("div");
          d.className = "dim";
          d.style.left = (box.x + 8) + "px"; d.style.top = (box.y + TOP - 14) + "px";
          d.style.width = box.w + "px"; d.style.height = (box.h + 28) + "px";
          container.appendChild(d); dimmed.push(d);
        }
      }
    },
    // After a run: one outline around the measure to work on (every staff of it on its line), or none for -1/null.
    // Drawn from the boxes measured at load, like setRange's dim boxes: no redraw, and it takes no taps.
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
    scrollToMeasure: function (m) {
      var e = lineExtent(m);
      if (e) { window.scrollTo({ top: lineTarget(e), behavior: "auto" }); }
    },
    // For the browser test: the line a measure is on, in page coordinates.
    lineExtent: function (m) { return lineExtent(m); },
    tallestLine: function () { return tallestLine(); },
    keys: function () { return Object.keys(noteMap); },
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
    var m = measureAt(event.pageX - 8, event.pageY - TOP, measureBoxes, 28);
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
