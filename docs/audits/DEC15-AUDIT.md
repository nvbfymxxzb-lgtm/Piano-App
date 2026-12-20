# Piano app check, 15 December 2026 (read-only)

**Audited:** `main` at `75dfb17` (merge of PR #87, "UX 8.1b: one band under the music").
**Open pull requests:** #86 "Learn the hard parts first, step 2: the screens" (its iPad build shows as cancelled) and #88 "Hand picture cache test: no race".
**Screenshots:** `ci-screenshots` from build `75dfb17`, including `57` (11-inch, sideways, drawn hands) and `14`. All of these come from the cloud simulator. Nothing here has been tried on the real iPad and Roland; `docs/STATUS.md` says the same.

## Earlier leftovers

| Item | Status | Evidence |
|---|---|---|
| B11, mark the slip on the music | Done | `0f87046`. Screenshot `14` shows a red ✕ on the note and "You played C♯ where G was due, bar 1, marked ✕ on the music." |
| C8, turn the page earlier | Done (per commit) | `0f87046`: the page turns in the last bar of a line when the next line fits beside it. |
| C6, group the steps | Done | `0f87046` folds other phrases into one chip each. Later, 7.1 (PR #65) added "All 29 steps ›" (seen in `14`). UX 8.1c (the step strip) is next for the look-and-feel chat. |
| B10, key change with no new signature | Done (per commit) | `0f87046`: a line whose chords moved to a key one sharp or flat away is read in that key. |
| C9, tempo mark cut off | Done (per commit) | `0f87046`. |
| C12, wording | Partly done | "Easier ways in" is now "Melody first (easier versions)". "later check" is still in the went-back message (`PracticeView.swift:633`) and on Progress (`ProgressAndSettings.swift:209`). |
| C14, rebuilds on every key | Partly done | Less work per key (PR #15); the hint row and key marks redraw only when they change (`ee7082c`); the drawn hands are `Equatable` views. `KeyboardView` itself is still not `Equatable`, and the practice screen still watches the app model. The speed checks pass. |

## The 8 ranked ideas from NEXT-UX.md

| Idea | Status |
|---|---|
| 1. One-tap "Practise bar N", slip marked | Done (PR #11 and `0f87046`). "Help me fix this" (PR #68) adds a slow drill on the slipped note. |
| 2. Hear my run / hear the model | Partly done. "Hear my run" (PR #18) plays the run back with the cursor following and wrong keys red. There is no "hear the model" beside it; Listen is a separate button shown before a run. |
| 3. Session with a warm-up and a drill | Done. Warm-up in the plan (PR #61); "New in this piece" drill (PR #44); the plan runs as one guided lesson (PR #67). |
| 4. Pedal cue while playing | Done for Wait for me (PR #58), in the pieces that have pedal changes (3 songs carry chord changes). |
| 5. "How this piece is built" | Done (PR #19, then 6.4). |
| 6. Style filter, more jazz and ragtime | Done (PR #18 and #17): style chips; three Joplin rags plus ragtime, jazz and funk originals. 53 songs. The owner still owes a check of the three Joplin rags. |
| 7. Daily sight-reading card | Done (PR #20). |
| 8. Left-hand pattern lessons | Done (PR #20, lessons P5.4 and P5.5). |

Also new since: hands-free practice (PR #70), Progress coaching (PR #69), hand-position hints and sentences (PRs #72–#78), and the Phase 8 look (PRs #81, #85, #87).

## 1. Summary

**Strengths**
- Every leftover that mattered from the December 7 audit is fixed.
- All 8 ideas are built, apart from the model comparison in idea 2.
- After a run, the learner can see the slip, hear the run again, drill the slipped note and loop the bar in one tap.
- The hand guide, its hints and the drawn hands now agree and are written in plain sentences.
- The practice screen is calmer: one band under the music, and the tools in the top bar when the iPad is held sideways.
- Speed checks pass.

**Remaining gaps**
- **Nothing has been tried on the real iPad and Roland yet.** `docs/STATUS.md` lists owner checks 1–30 still open. That is now the biggest unknown.
- "Learn the hard parts first" is the owner's own request, but only the analysis is on `main`. Its screens are in open PR #86.
- Minor: "later check" wording; the keyboard view is not `Equatable`.

## 2. Two suggestions

### 1. Hear my run, then hear the model, back to back (S–M)
- **Why:** "Hear my run" plays back what you pressed, but on its own you can't compare it with how the bars should sound. Hearing the two one after the other makes timing drift and wrong notes obvious without a teacher. It uses only the recorded keys, so no microphone is needed.
- **What it involves:**
  - On the result card, next to "Hear my run", add "Compare": your run first, then the same bars as written, through the iPad or the piano, as Listen already does.
  - Optional: a small "yours / model" label while it plays.
  - Files: `Practice/PracticeView.swift` (result card), `PracticeViewModel` (`playMyRun`, `playDemo`), `PracticeEngine/RunReplay`.
  - Keep it after the run only. Nothing is graded or saved.
- **Speed risk:** low. It runs only after a result, never on the key-press path.
- **Don't start it while** the look-and-feel chat is changing the result card or the step strip (UX 8.1c). Check "Who owns what" first.

### 2. Get "Learn the hard parts first" onto the song page, then try it at the piano (S for the merge; the work is already done on the branch)
- **Why:** the owner asked for a way to learn a hard piece's difficult chords and passages before the song. PianoCore already picks them (PR #83), with the owner's answers (PR #84). The screens are in open PR #86, whose iPad build shows as cancelled, so the feature can't be used yet.
- **What it involves:**
  - Re-run the cloud build of PR #86 and look at its screenshots.
  - Merge only with the owner's OK.
  - Then the owner tries it on the iPad with one harder piece, for example Für Elise or The Entertainer.
  - Files are on the branch: `Songs/HardPartsCard.swift`, `HardPartView.swift`, `HardPartsOffer.swift`, `SongsView.swift`.
- **Speed risk:** low if the card is built when the song page opens and nothing is added to the practice run. The speed check should confirm it.

**Also worth doing, but not a code change:** a short session on the real iPad and Roland, working through the open owner checks in `docs/STATUS.md`. Until then, every result above comes from tests and the simulator only.
