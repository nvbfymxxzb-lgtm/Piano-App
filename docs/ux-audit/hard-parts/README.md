# "Learn the hard parts first" mockups (14 December 2026)

**Mockups, not the app.** The plan they illustrate is "Learn the hard parts first" in `docs/UX-PLAN.md`. Each picture is HTML and CSS rendered with Playwright's Chromium, in the Phase 8 look (paper, ink, one blue; Inter and Charter stand in for the iPad's system font and its serif).

| File | What it shows | Made from |
|---|---|---|
| `hp1-song-page.png` | The Entertainer's song page: "New in this piece" becomes "Learn the hard parts first" | screenshot `34` (build of 14 December, `ci-screenshots`) beside the proposal |
| `hp2-offer-and-part.png` | The offer when pressing Start on a song above your level; one part (a chord) opened with its three steps | screenshot `34` behind the offer; the chord drill's music drawn by the app's own music page |

Every part, sentence, bar number, key and finger in the pictures is the output of `pianotool hard-parts the-entertainer -v` (the PianoCore analysis, automated: a draft, not a teacher's). The music in `hp2` is the drill's MusicXML (`pianotool hard-parts the-entertainer -xml <folder>`) drawn by `App/PianoTutor/Resources/notation/notation.html`. The ticks, "1 of 6 parts done" and the player's level are sample progress.

To draw them again, from `src/`: `node shoot.js mock1.html hp1.png` and `node shoot.js mock2.html hp2.png` (then reduce to 256 colours, as these were). `render-notation.js` draws a drill's MusicXML with the app's music page.
