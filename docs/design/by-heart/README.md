# Learn it by heart: pictures

Drawings of the screens in `docs/BY-HEART.md`, made before the app code. They are not app code, and nothing here ran on an iPad.
The music in them is drawn by the app's own music page (`App/PianoTutor/Resources/notation/`); the rest is drawn by `mock.js`.

| Picture | What it shows |
|---|---|
| `1-half-hidden-…` | Phrase 1 with bars 3 and 4 hidden. The learner has played bars 1 and 2 and is now at bar 3. |
| `2-stuck-…` | The learner asked for bar 3, or pressed three wrong keys: its notes and the dots on the keys are back. |
| `3-known-…` | A full time through with every bar hidden and no mistakes. |
| `4-song-page-…` | The song's page with the new button; `4b` once it has been begun. |

Each is drawn on an 11-inch iPad sideways, upright, and in a narrow window. To draw them again: `node docs/design/by-heart/make.js`.

`hide.js` tries out the way of hiding a bar: the notes themselves disappear, instead of a box being laid over them. The staff
and bar lines stay whole, and the bars on both sides keep everything that is theirs. Bars elsewhere on the page with the same
music as a hidden bar are hidden too, or the learner could read them there (bar 7 of Ode to Joy is bar 3 again).

`ode-to-joy.musicxml` is the app's own Ode to Joy, written out by `pianotool export-xml`.
