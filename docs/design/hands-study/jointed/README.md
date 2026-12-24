# Piano hands with fixed proportions

[Open the ten-page comparison](Piano-hands.pdf) or scroll through the pictures below. These are the original mockups. The [practice implementation](../../../FINGERING.md#the-drawn-hands) uses poses from this study.

The previous drawing joined each fingertip to the palm with a curve. It could silently make a finger longer. For this study I used one jointed 3D hand, mirrored for the other side. The thumb can swing out, the knuckles can turn and the fingers can bend. Every bone keeps the same length. Plum and teal identify the left and right hands on the cuffs, pressed keys and numbers. Only notes due now get numbers.

![The same left hand at the same scale playing an opening chord and a black-key octave](pose-01.jpg)
![Ode to Joy, bar 1. Today's hands, the previous drawing and the new pose](pose-02.jpg)
![Maple Leaf Rag, bar 2. Black-key octaves and a crop at the sideways keyboard height](pose-03.jpg)
![Clair de lune, bar 5. The left fingers take adjacent black keys](pose-04.jpg)
![Rondo alla Turca, bar 127. Eight notes at once and a crop at the upright keyboard height](pose-05.jpg)
![Minuet in G, bar 6. The right thumb plays G4](pose-06.jpg)
![Minuet in G, bar 7. The index finger crosses over to F sharp](pose-07.jpg)

## When two hands would cover one another

In these three moments the proposal keeps both parts on one keyboard during play. It shows two views of that keyboard while paused. The separate poses illustrate each hand's assigned notes. They cannot tell us how the two hands would pass or share a key in real life.

![Träumerei with the thumbs reaching past each other](pose-08.jpg)
![Clair de lune with one left index finger among three right-hand fingers](pose-09.jpg)
![Ode to Joy with two thumbs assigned to G3](pose-10.jpg)

## What I verified offline

- I used the [same whole-piece moments](../README.md#moments-to-reproduce) from main at `99e083c`, average hand size and both parts. The existing Swift drawing code supplied today's hand outlines. The keyboards and labels are reconstructed. All proposed views are mockups.
- All 34 note assignments in these nine moments match the existing finger numbers, counting both parts on the shared G3. On the model, every active finger pad was fitted to its assigned key. Horizontal errors were below 0.1 mm at a white key width of 23.5 mm. The labels use the key centers directly. The final smoothing slightly rounds the tips, so the fitted points are an approximation of contact with a physical key.
- All 18 poses used the same bone lengths. I checked each smoothed hand surface for self-intersections and sampled the vertices for penetration into neighboring black keys. The six pairs shown together have separate silhouettes in this view. The other three pairs use the paused views above.
- These trials used a [MakeHuman base mesh](https://github.com/makehumancommunity/makehuman/blob/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/makehuman/data/3dobjs/base.obj) and its [default skeleton and weights](https://github.com/makehumancommunity/makehuman/tree/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/makehuman/data/rigs), released under CC0. I posed and shaded the hands offline, rendered the scenes in Blender and placed the numbers separately.

## What still needs work

The right middle finger in Rondo alla Turca is very bent. The G3 unison in Ode to Joy has no clear choice of thumb. A pianist should check these. Finger numbers no longer conflict; [four notes have none](../fingering-review.md). The [idle-hand hints](../README.md#what-still-needs-checking) remain unresolved elsewhere.

Some of the palm falls outside the current practice strip. In the sideways Maple Leaf Rag crop, the raised fingertips also run off the top. All four active numbers are visible. Pages 3 and 5 show a crop using the available keyboard height and key spacing, scaled along with the rest of the page. The moving view, readability on the stand, all-song coverage, written hints, simulator layout and performance are untested. The offline renderer does not establish what can run at practice speed on an iPad.

These observations were made before implementation. The owner approved the study for implementation and will review simulator results separately before any merge.
