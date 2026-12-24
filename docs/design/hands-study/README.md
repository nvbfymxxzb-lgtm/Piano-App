# A finger guide on the keys

**[See the latest hand poses at fixed proportions](jointed/)** for nine song moments. The [earlier drawing](anatomy/) is retained for comparison.

[Open the eight-page comparison](Finger-guide.pdf) or scroll through the pictures below. This is a design proposal. The app is unchanged.

![Ode to Joy and Clair de Lune, from an opening chord to adjacent black keys](compare-1.png)
![Minuet in G just before and after the right index finger crosses the thumb](compare-2.png)
![The hands interlock in Träumerei and Clair de Lune](compare-3.png)
![Both thumbs on G in Ode to Joy and a continuing F sharp in Gymnopédie](compare-4.png)
![Octaves in Maple Leaf Rag and eight notes at once in Rondo alla Turca](compare-5.png)
![One hand holds a note while the other moves in Ember Hymn](compare-6.png)
![An existing discrepancy and missing numbers in Träumerei and Morning Prayer](compare-7.png)
![Keyboard layouts at sideways and upright widths](compare-8.png)

## How I made the comparison

I started with the existing simulator pictures and song drawings, before reading the design rationale. In the Minuet, the key, thumb and upcoming move compete for attention. The Entertainer stretches the drawing into a fan. In Clair de Lune, a finger can reach a black key while the number sits over a white one. Putting the numbers on the keys separates the instruction from the pose.

Both columns use the same note starts and keyboard range from main at `99e083c`, both hands, average hand size, whole piece. The left uses the current Swift hand outlines, finger positions and numbers from HandPicture and the project's SVG exporter. Keyboard marks, text and backgrounds were reconstructed for comparison, with the active fingers taken from the notes due at that instant. These are offline illustrations. The original simulator references include [Clair de Lune](https://github.com/nvbfymxxzb-lgtm/Piano-App/blob/5ce79de81988de2df2f726dbac1cdac7d9764238/45-hands-clair-landscape.jpg) and [the Minuet](https://github.com/nvbfymxxzb-lgtm/Piano-App/blob/5ce79de81988de2df2f726dbac1cdac7d9764238/57-one-band-sideways-11in-drawn-hands.jpg).

The proposed guide keeps the current hand's finger for each active note, using the score's number when the drawing supplies none. Only solid marks mean play now. Small numbers show unambiguous positions. A resting finger without a clear key can be omitted. Any physical key has just one target area. Two parts beginning on the same key share that area. When a note continues, avoid asking the other hand to strike it again just because the first hand is still drawn there. The current exercise and MIDI grading stay in charge of what is due. Keep the next move in the written hints.

## What still needs checking

- The offline sweep grouped whole-song attacks by time across 61 bundled songs. At 820 and 1,180 points, 12,054 groups gave 24,108 layouts and 47,404 active key rectangles. The rectangles stayed within the keyboard with zero intersections. This covers target boxes only. It does not check text, idle marks, other hand sizes, passages, warm-ups, playback, device performance or the actual app.
- [Finger numbers to review](fingering-review.md) lists 82 notes in 38 groups with no number from either source and 75 in 65 groups where the notation input and current drawing differ. These are existing data issues. Do not silently replace a finger, invent one, or treat a question mark as coverage.
- At 190 instants, an idle hand's current position sentence named a different thumb key from its pose. The existing agreement test checks the hand starting a note. Check the other hand too. Use one source for words and picture, distinguish continuing notes from new ones and keep future moves separate.
- No tests or design rules were changed. If approved, keep fingering locks, spacing, cue, coverage, grade and speed checks. Supplement the old hand outline checks with tests for visible targets on the actual key, including shared keys, and the hint shown at that instant. Preserve the current geometry tests for any remaining use of that renderer.
- Before merging, test all songs and warm-ups in the app, inspect the following moments upright and sideways on the simulator, compare performance against main and return for separate approval. Reading from a real music stand still needs a person.

## Moments to reproduce

The group counts successive note starts in each bar, starting at 1. Times are in microseconds at original speed from the whole piece timeline. Use the notes due, before key presses. Recheck times if content changes.

| Page | Song ID | Bar | Group | Time (µs) |
|---|---|---:|---:|---:|
| 1 | ode-to-joy | 1 | 1 | 0 |
| 1 | clair-de-lune | 5 | 1 | 18000000 |
| 2 | minuet-in-g | 6 | 5 | 9722222 |
| 2 | minuet-in-g | 7 | 1 | 10000000 |
| 3 | traumerei | 2 | 2 | 2142857 |
| 3 | clair-de-lune | 64 | 5 | 286500000 |
| 4 | ode-to-joy | 12 | 3 | 27600000 |
| 4 | gymnopedie-1 | 9 | 2 | 20833333 |
| 5 | maple-leaf-rag | 2 | 3 | 1250000 |
| 5 | rondo-alla-turca | 127 | 2 | 151800000 |
| 6 | ember-hymn | 14 | 2 | 43750000 |
| 6 | ember-hymn | 14 | 3 | 44166667 |
| 7 | traumerei | 11 | 3 | 40714286 |
| 7 | morning-prayer | 12 | 1 | 31935484 |
