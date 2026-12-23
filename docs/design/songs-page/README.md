# Songs page: three designs to choose from (23 December 2026)

**The owner picked A, Shelves (23 December 2026).** What was built is in `docs/UX-PLAN.md`, 8.3.

**These are drawings, not the app.** The songs, titles, composers, levels, lengths, step counts and covers are the app's own. The progress shown (four songs finished, three under way) is made up, and the same in every picture.

Start with **`0-side-by-side.jpg`**.

## What is the same in all three

- **Today's lesson** stays on top in blue and says what to play once ("Bars 9–10, both hands"). A second button, "Just carry on", goes straight to the next step of the same song.
- **Reviews and sight-reading** are two slim lines under it. The half-empty "Review Ode to Joy" box is gone.
- **Songs you are in the middle of** are white cards with a play button. Finished songs are one tap away ("4 finished").
- **"Not started" is gone.** A song shows a mark only once you have started or finished it.
- **Search, Filter and Import** are always at the top. Search looks the same in all three (`A7-search.jpg`).

## A. Shelves: find your way by the kind of music

Four "good next pieces" at your level, one of each kind. Then one shelf each for classical, rock and blues, ragtime and jazz, and folk and hymns. Swipe a shelf sideways, or tap "See all" for the full list of that kind.

- **Easier:** finding something new that suits your level and taste, without scrolling through 61 songs. The page has a clear shape, and it is about a third shorter than B.
- **Given up:** you can't see every song at once; the harder songs on a shelf are a swipe or a "See all" away. Levels come second to the kind of music.
- **Build:** the largest of the three. The new parts are the shelves, the "See all" page, wider covers and the rule that picks the four next pieces.

## B. Songbook: find your way by looking it up

Every song in one list, like the contents page of a printed songbook. Sort it by level, title, composer or kind. The tabs on the right edge jump to a level, or to a letter.

- **Easier:** finding a piece you already have in mind. Held sideways, today's lesson stays on the left and the book is on the right.
- **Given up:** it is still a long list, and the plainest of the three. It doesn't suggest anything new, and some long titles are cut short.
- **Build:** medium. The new parts are the list, the four ways to sort it and the edge tabs.

## C. One level at a time: find your way by how hard it is

Six level buttons, with a dot for each song that fills in as you learn it. The page shows only the level you choose, with a sentence about each song.

- **Easier:** choosing the next piece at the right difficulty, and seeing how far you have come. It is the shortest page, and the clearest on a first day.
- **Given up:** you see one level at a time, so to find a piece you know you must search or guess its level. Level 3 has 21 songs, so it is still a long page.
- **Build:** the smallest. The new parts are the level buttons and the song rows.

## Recommendation: A

A is the only one that helps with all three reasons for opening the page. What you are learning is at the top, pieces that suit you come next, and a piece you know is a search or a "See all" away. It also changes the "long list of boxes" the most. If looking up known pieces matters most, choose B. If moving up through the levels matters most, choose C.

## The pictures

| Picture | A | B | C |
|---|---|---|---|
| Upright | `A1-upright.jpg` | `B1-upright.jpg` | `C1-upright.jpg` |
| Upright, the whole page | `A2-upright-whole-page.jpg` | `B2-upright-whole-page.jpg` | `C2-upright-whole-page.jpg` |
| Sideways | `A3-sideways.jpg` | `B3-sideways.jpg` (sorted by title) | `C3-sideways.jpg` |
| Narrow window | `A4-narrow.jpg` | `B4-narrow.jpg` | `C4-narrow.jpg` |
| First day | `A5-first-day.jpg` | `B5-first-day.jpg` | `C5-first-day.jpg` |

Only for A: `A6-see-all.jpg` (after tapping "See all"), `A7-search.jpg` (searching for "moon") and `A8-large-text.jpg` (large text, the whole page). Large text was drawn only for A.

## For whoever builds it

- **Nothing becomes unreachable.** The practice plan (5, 10 or 20 minutes, another song) stays inside "Open lesson". The skill filter stays in Filter; a filter or a search replaces the page with a plain list of matches. The "Start here" lesson takes a slim line under today's card when there is one; not drawn.
- **Imported songs** (not drawn): a shelf of their own in A, listed under Kind in B, shown at their estimated level in C. Delete stays on touch and hold, with the VoiceOver action.
- **Good next pieces (A):** the easiest unstarted song of each kind at the learner's level, topped up from the nearest level when a kind has none. "Your level" needs one tested rule in `Curriculum`: the saved starting point, else the highest level with a song started. In the pictures the four were picked by hand.
- **Shelves (A)** run easiest to hardest and should open at the learner's level, so a level 5 player does not swipe past 20 songs. At the largest text sizes, use plain rows instead of shelves.
- **A review is said once.** The pictures show Ode to Joy's review both on today's card and in the line under it. When built, the line shows only a review that today's lesson does not already include.
- **More than two songs under way:** show the most recent, with a link to the rest.
- **VoiceOver:** each section title is a heading; every song still says its level and "not started" in words; the play button is an action of its own; C's dots are read as a count.
- **Narrow window (B):** the edge tabs are only 16 points wide as drawn, so they need a wider touch area than they show.
- **Type:** Inter and Source Serif 4 stand in for the iPad's own fonts, so line breaks will differ a little. The four page tabs are drawn at the top, as recent iPadOS shows them; on older versions they sit at the bottom.
- **Redraw:** `node docs/design/songs-page/make.js`. `songs.json` was exported from the app's song library. The font's licence is in `source-serif-4-LICENSE.txt`.
