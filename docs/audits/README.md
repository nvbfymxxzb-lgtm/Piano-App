# Audits for Claude

These are read-only audits made by another assistant. Nothing in them was checked on a real iPad or by a teacher.

The newest and most actionable are `MOONLIGHT-AUDIT.md` and `APP-WIDE-CUES-AUDIT.md`, both done on `main` @ `00f1a51`. They found 224 hand-cue, finger-number and hint-label problems in 27 of 71 songs and lessons. 159 come from general rules in PianoCore (HarmonyHints carrying the previous chord label, ChordFinder naming chords from the left hand only and dropping the first half-bar, HandPlaces and HandGuide false move cues and false crossovers on repeated keys, cue fingers differing from the printed ones, numeral/role mismatch). 65 are printed fingerings in individual songs (same key with a finger change of 3 or more, such as 5 then 1, and chords too wide). The worst songs are Habanera, The Easy Winners, Simplified Moonlight, Für Elise (complete) and The Entertainer.

The suggested order is: fix the general rules first, then review the song fingerings, re-run the checks and keep the speed budget in `docs/UX-PLAN.md`.

The usual rules apply: own branch plus PR, no merge without the owner's OK, nothing pushed without the owner saying push, no teacher- or real-piano-checked claims, and no owner personal details.
