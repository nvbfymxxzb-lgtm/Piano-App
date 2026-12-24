# Play a song from its chords: the pictures

**These are drawings, not the app.** One design, drawn before any app code. The song "Kettle and Rain", its chords and the progress shown are made up. The music in the pictures is drawn by the app's own music display from notes written by hand for the drawing.

| Picture | What it shows |
|---|---|
| `1-empty.jpg` | The making page when you open it. The key's usual chords are buttons along the bottom, so most songs need no typing. |
| `2-half-filled.jpg` | After pasting a page of chords. The app says how many lines of words it left out, asks about a capo, and marks a chord name it does not know. The box being changed is blue, and its choices are at the bottom. |
| `3-finished-whole-page.jpg` | The whole page, top to bottom: the parts, their order, how it goes, how to play it, the first bars. |
| `4-sideways-keyboard.jpg` | Sideways with the iPad's keyboard up. The boxes being filled stay in sight, and what you type shows in them as you type. |
| `5-sideways.jpg` | Sideways without the keyboard: chords on the left, music and ways of playing on the right. |
| `6-song-page.jpg` | The song's page once it is saved: play along, the ways of playing, change the chords. |
| `7-add.jpg` | The Songs page: Import has become Add, with a way back to a song you have not finished. |

How it is meant to feel:

- **It looks like a page of chords.** Four bars to a line, one box to a bar, two small boxes when two chords share a bar.
- **One page, no questions to get through.** Only the name and the first part show at first; the rest appears once there are chords.
- **Each way of playing has a small picture** of one bar (teal right hand, plum left hand, higher notes higher up), its level and a play button. The one chosen is drawn as real music just below or beside.
- **Undo is always at the top**, also after deleting a part or pasting over something.

Redraw: `node docs/design/play-from-chords/make.js [part of a name]`.
